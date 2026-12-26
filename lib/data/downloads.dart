import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'library.dart';
import 'lyrics.dart';
import 'net.dart';
import 'phone.dart';
import 'places.dart';
import 'settings.dart';
import 'song.dart';
import 'store.dart';

final netProvider = Provider<Net>((_) => Net());
final phoneProvider = Provider<Phone>((_) => const Phone());

/// Whether the phone is on a net at all, so that nobody waits for what can't
/// come.
final onlineProvider = NotifierProvider<Online, bool>(Online.new);

class Online extends Notifier<bool> {
  @override
  bool build() {
    ref.read(phoneProvider).onNet((on) => ref.mounted ? state = on : null);
    return true;
  }
}
final countryProvider = Provider<String>((_) => PlatformDispatcher.instance.locale.countryCode ?? 'EG');
final placesProvider = Provider<Places>((ref) => Places(ref.watch(netProvider), country: ref.watch(countryProvider)));

/// Lyrics by song, read from the phone when they were read before.
final lyricsProvider = FutureProvider.autoDispose.family<Lyrics?, String>((ref, id) async {
  final song = ref.read(libraryProvider).songs[id];
  if (song == null) return null;
  return fetchLyrics(ref.read(storeProvider), ref.read(netProvider), song);
}, retry: (_, _) => null);

Future<Lyrics?> fetchLyrics(Store store, Net net, Song s) async {
  final f = store.file('lyrics/${slug(s.id)}.json');
  if (f.existsSync()) {
    try {
      return Lyrics.read(f.readAsStringSync());
    } catch (_) {
      f.deleteSync();
    }
  }
  final l = await LyricsPlace(net).find(s);
  if (l != null) {
    try {
      f.writeAsStringSync(l.write());
    } on FileSystemException {
      // No room to keep them. They can still be read.
    }
  }
  return l;
}

enum Wait { turn, wifi, net, room, gone }

@immutable
class Getting {
  const Getting({this.done = 0, this.wait});

  /// From 0 to 1.
  final double done;

  /// Why it isn't moving, when it isn't.
  final Wait? wait;
}

final downloadsProvider = NotifierProvider<Downloads, Map<String, Getting>>(Downloads.new);

/// Saves songs for when there's no net. Only ones whose makers allow it ever
/// get in here.
class Downloads extends Notifier<Map<String, Getting>> {
  static const _atOnce = 2;
  final _busy = <String, http.Client>{};

  /// The one the app is getting by itself. Nobody asked for it, so nobody's
  /// told when it doesn't come, and it isn't tried again and again.
  String? _own;
  String? get own => _own;
  Completer<bool>? _got;
  Timer? _again;
  int _tries = 0;

  Store get _store => ref.read(storeProvider);

  @override
  Map<String, Getting> build() {
    ref.onDispose(() {
      _again?.cancel();
      for (final c in _busy.values) {
        c.close();
      }
    });
    final j = _store.read('downloads');
    final songs = readable(j, (s) => Song.of(s as Map));
    if (songs.isNotEmpty) {
      Future.microtask(() {
        // Nothing else holds on to a song that's still on its way.
        for (final s in songs) {
          ref.read(libraryProvider.notifier).remember(s);
        }
        go();
      });
    }
    return {for (final s in songs) s.id: const Getting(wait: Wait.turn)};
  }

  void _set(Map<String, Getting> m) {
    final changed = m.length != state.length || !m.keys.every(state.containsKey);
    state = m;
    final songs = ref.read(libraryProvider).of(m.keys);
    if (changed) _store.write('downloads', () => [for (final s in songs) if (s.id != _own) s.toJson()]);
    if (_own != null && !m.containsKey(_own)) _over(_library.kept.containsKey(_own));
  }

  /// How many of [songs] can be saved and now will be.
  int add(Iterable<Song> songs) {
    final lib = ref.read(libraryProvider.notifier), next = {...state};
    var n = 0;
    for (final s in songs) {
      final here = ref.read(libraryProvider), was = here.copyOf(s);
      if (was != null && was.auto) {
        // Here already, and from now on it's the listener's to keep.
        lib.keep(here.idOf(s), Kept(was.file, was.bytes, art: was.art));
        n++;
        continue;
      }
      if (here.offline(s) || here.known(s).keepable == null && s.keepable == null) continue;
      final id = lib.remember(s).id;
      if (id == _own) {
        // Now it's the listener's, and stays.
        _over(true);
        n++;
      }
      if (next.containsKey(id)) continue;
      next[id] = const Getting(wait: Wait.turn);
      n++;
    }
    _set(next);
    go();
    return n;
  }

  Library get _library => ref.read(libraryProvider);

  /// Gets one song for the room that fills itself, and says when it's done with
  /// it. False when there's no use in going on to another.
  Future<bool> fetch(Song s) async {
    final id = ref.read(libraryProvider.notifier).remember(s).id;
    if (_own != null || state.containsKey(id)) return true;
    _own = id;
    final got = _got = Completer();
    _set({...state, id: const Getting(wait: Wait.turn)});
    go();
    return got.future;
  }

  void _over(bool on) {
    _own = null;
    _got?.complete(on);
    _got = null;
  }

  void cancel(String id) {
    _busy.remove(id)?.close();
    _set({...state}..remove(id));
    final part = _part(id);
    if (part.existsSync()) part.deleteSync();
    go();
  }

  File _part(String id) => _store.file('songs/${slug(id)}.part');

  void go() {
    _again?.cancel();
    unawaited(_go());
  }

  Future<void> _go() async {
    if (state.isEmpty) return;
    if (ref.read(settingsProvider).wifiOnly) {
      final costs = await ref.read(phoneProvider).metered().catchError((_) => false);
      if (!ref.mounted) return;
      if (costs) {
        if (_own case final id? when !_busy.containsKey(id)) _mark(id, const Getting(wait: Wait.wifi));
        if (state.isEmpty) return;
        _set({for (final id in state.keys) id: Getting(done: state[id]!.done, wait: _busy.containsKey(id) ? null : Wait.wifi)});
        _later();
        return;
      }
    }
    for (final id in state.keys.toList()) {
      if (_busy.length >= _atOnce) return;
      if (_busy.containsKey(id) || state[id]!.wait == Wait.gone || state[id]!.wait == Wait.room) continue;
      unawaited(_get(id));
    }
  }

  void _later() {
    _again?.cancel();
    _again = Timer(Duration(seconds: (15 << _tries.clamp(0, 4)).clamp(15, 240)), go);
    _tries++;
  }

  void _mark(String id, Getting g) {
    if (!state.containsKey(id)) return;
    if (id != _own || g.wait == null) {
      state = {...state, id: g};
      return;
    }
    // One that's gone says nothing about the rest. No net or no room does.
    final on = g.wait == Wait.gone;
    _own = null;
    cancel(id);
    _got?.complete(on);
    _got = null;
  }

  Future<void> _get(String id) async {
    final song = ref.read(libraryProvider).songs[id], from = song?.keepable;
    if (song == null || from == null) return cancel(id);
    final client = _busy[id] = ref.read(downloadClientProvider)();
    final part = _part(id);
    try {
      var at = part.existsSync() ? part.lengthSync() : 0;
      _mark(id, Getting(done: state[id]?.done ?? 0));
      final r = await client.send(http.Request('GET', Uri.parse(from.url!))..headers.addAll({'User-Agent': Net.agent, if (at > 0) 'Range': 'bytes=$at-'})).timeout(const Duration(seconds: 30));
      if (r.statusCode == 416) {
        part.deleteSync();
        throw const NetTrouble(Trouble.busy);
      }
      if (r.statusCode != 200 && r.statusCode != 206) throw NetTrouble({404, 410, 403, 401}.contains(r.statusCode) ? Trouble.gone : Trouble.busy, '${r.statusCode}');
      // Not every place can carry on from the middle.
      if (r.statusCode == 200) at = 0;
      final whole = r.contentLength == null ? null : at + r.contentLength!;
      final type = r.headers['content-type'] ?? '';
      if (type.startsWith('text/') || type.contains('json')) throw const NetTrouble(Trouble.gone);
      final out = part.openWrite(mode: at > 0 ? FileMode.append : FileMode.write);
      var said = DateTime(2000);
      try {
        await for (final b in r.stream.timeout(const Duration(seconds: 30))) {
          out.add(b);
          at += b.length;
          final now = DateTime.now();
          if (whole != null && now.difference(said).inMilliseconds > 120) {
            said = now;
            _mark(id, Getting(done: (at / whole).clamp(0, 1)));
          }
        }
      } finally {
        await out.close();
      }
      if (!ref.mounted || !state.containsKey(id)) return;
      if (at == 0 || whole != null && at < whole) throw const NetTrouble(Trouble.busy);
      final ext = type.contains('wav') ? 'wav' : type.contains('mp4') || type.contains('m4a') ? 'm4a' : type.contains('ogg') ? 'ogg' : 'mp3';
      final name = '${slug(id)}.$ext';
      part.renameSync(_store.file('songs/$name').path);
      final art = await _art(song, client);
      if (!ref.mounted) return;
      ref.read(libraryProvider.notifier).keep(id, Kept(name, at, art: art, auto: id == _own, day: DateTime.now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay));
      _set({...state}..remove(id));
      _tries = 0;
      // The words come along, but the song doesn't wait for them.
      unawaited(fetchLyrics(_store, ref.read(netProvider), song).then((_) {}, onError: (_) {}));
    } on FileSystemException {
      if (ref.mounted) _mark(id, Getting(done: state[id]?.done ?? 0, wait: Wait.room));
    } on NetTrouble catch (e) {
      if (!ref.mounted) return;
      _mark(id, Getting(done: state[id]?.done ?? 0, wait: e.kind == Trouble.gone ? Wait.gone : Wait.net));
      if (e.kind != Trouble.gone) _later();
    } catch (_) {
      if (!ref.mounted || !state.containsKey(id)) return;
      _mark(id, Getting(done: state[id]?.done ?? 0, wait: Wait.net));
      _later();
    } finally {
      if (identical(_busy[id], client)) _busy.remove(id);
      client.close();
      if (ref.mounted && state.values.any((g) => g.wait == Wait.turn)) unawaited(_go());
    }
  }

  Future<String?> _art(Song s, http.Client client) async {
    if (s.art == null || !s.art!.startsWith('http')) return null;
    try {
      final r = await client.get(Uri.parse(s.art!), headers: {'User-Agent': Net.agent}).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
      final name = '${slug(s.id)}.img';
      _store.file('songs/$name').writeAsBytesSync(r.bodyBytes);
      return name;
    } catch (_) {
      return null;
    }
  }
}

final downloadClientProvider = Provider<http.Client Function()>((_) => http.Client.new);
