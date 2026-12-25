import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'advice.dart';
import 'downloads.dart';
import 'library.dart';
import 'match.dart';
import 'places.dart';
import 'settings.dart';
import 'song.dart';

final stashProvider = Provider<Stash>(Stash.new);

/// A room on the phone that fills itself: first what the listener plays and
/// loves most, then songs near it, and only ever ones their makers let be
/// saved. What they save themselves isn't counted and is never touched.
class Stash {
  Stash(this.ref);
  final Ref ref;

  /// Days between one look for new songs and the next.
  static const every = 3;
  static const mb = 1048576;

  bool _on = false, _asked = false;

  /// What's written down, as it's written a little later than it's known.
  Map? _was;

  Library get _lib => ref.read(libraryProvider);
  Librarian get _keeper => ref.read(libraryProvider.notifier);
  int get room => ref.read(settingsProvider).room * mb;
  static int used(Library l) => l.kept.values.fold(0, (a, k) => a + (k.auto ? k.bytes : 0));

  /// Songs the listener took out themselves don't come back.
  Set<String> get _out => {...?(_read()['out'] as List?)?.cast<String>()};
  Map _read() => _was ??= switch (ref.read(storeProvider).read('stash')) { final Map m => m, _ => const {} };
  void _write({int? day, List<Song>? plan, Set<String>? out}) {
    final was = _read();
    final now = _was = {
      'day': day ?? was['day'] ?? 0,
      'plan': plan == null ? was['plan'] ?? const [] : [for (final s in plan) s.toJson()],
      'out': out == null ? was['out'] ?? const [] : out.toList(),
    };
    ref.read(storeProvider).write('stash', () => now);
  }

  void drop(String id) {
    if (_lib.kept[id]?.auto ?? false) _write(out: {..._out, id});
    _keeper.unkeep(id);
  }

  void stop(String id) {
    final getting = ref.read(downloadsProvider.notifier);
    if (getting.own == id) _write(out: {..._out, id});
    getting.cancel(id);
  }

  /// Brings the room up to date. Asked for while it's at it, it goes round once
  /// more.
  Future<void> run([DateTime? at]) async {
    if (_on) {
      _asked = true;
      return;
    }
    _on = true;
    try {
      do {
        _asked = false;
        await _round(at ?? DateTime.now());
      } while (_asked && ref.mounted);
    } catch (_) {
      // No net, or a place that's down. There's always the next time.
    } finally {
      _on = false;
    }
  }

  Future<void> _round(DateTime at) async {
    _fit(room, at);
    // Somebody who hasn't played anything has no taste to go by yet.
    if (room == 0 || _lib.liked.length + _lib.counts.length < 3) return;
    if (await ref.read(phoneProvider).metered()) return;
    if (!ref.mounted) return;
    final day = at.millisecondsSinceEpoch ~/ 86400000, was = _read();
    if (day - (was['day'] as int? ?? 0) >= every) {
      final plan = await _look(at);
      if (!ref.mounted) return;
      if (plan.isNotEmpty) {
        // New ones go before the ones that are here already, or were.
        final had = {for (final s in plan) if (_lib.offline(s)) s};
        _write(day: day, plan: [...plan.where((s) => !had.contains(s)), ...had]);
        _air(plan, at, day);
      }
    }
    final out = _out;
    for (final s in [
      ..._loved(at),
      for (final j in _read()['plan'] as List? ?? const []) Song.of(j as Map),
    ]) {
      if (!ref.mounted || _asked) return;
      if (_lib.offline(s) || out.contains(_lib.idOf(s))) continue;
      final love = fondness(_lib, s, at), size = max(3 * mb, s.seconds * 40000);
      if (love < 0) continue;
      // What's loved makes room for itself, if there's enough to be made. The
      // rest takes what's free.
      if (used(_lib) + size > room) {
        if (love <= 0) return;
        final less = _worst(at).where((x) => x.$3 < love).fold(0, (a, x) => a + x.$2.bytes);
        if (used(_lib) - less + size > room) continue;
        _fit(room - size, at);
      }
      if (await ref.read(phoneProvider).metered() || !ref.mounted) return;
      if (!await ref.read(downloadsProvider.notifier).fetch(s)) return;
      if (ref.mounted) _fit(room, at);
    }
  }

  /// What the listener loves of what may be saved, most loved first.
  List<Song> _loved(DateTime at) {
    final all = [
      for (final s in _lib.songs.values)
        if (s.keepable != null)
          if (fondness(_lib, s, at) case final x when x > 0) (s, x),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (s, _) in all) s];
  }

  /// Songs near that: more by the same people, and then what's most played of
  /// what's given away, with the listener's own singers first.
  Future<List<Song>> _look(DateTime at) async {
    final places = ref.read(placesProvider), who = <String>[];
    for (final s in _loved(at)) {
      if (who.length < 4 && !who.any((w) => sameArtist(w, s.artist))) who.add(s.artist);
    }
    final [given, ...more] = await Future.wait([
      places.given().then((l) => l, onError: (_) => const <Song>[]),
      for (final w in who)
        places.audius(w).then((l) => [for (final s in l) if (s.keepable != null && s.seconds < 600 && sameArtist(s.artist, w)) s], onError: (_) => const <Song>[]),
    ]);
    final love = {for (final (n, x) in favourites(_lib, at)) bones(n): x};
    double near(Song s) => love[bones(s.artist)] ?? 0;
    final rest = [for (final (i, s) in given.indexed) (s, near(s) * 100 - i)]..sort((a, b) => b.$2.compareTo(a.$2));
    return spread(gather(const [], [for (final l in more) ...l.take(6), for (final (s, _) in rest) s]), most: 6);
  }

  /// Lets some air in, so it isn't the same songs for ever: what's been passed
  /// over goes, and up to a fifth of the room from what's lain there a week
  /// without being loved.
  void _air(List<Song> plan, DateTime at, int day) {
    if (!plan.any((s) => !_lib.offline(s))) return;
    var left = room ~/ 5;
    for (final (id, k, x) in _worst(at)) {
      if (x > 0) return;
      if (x == 0 && (day - k.day < 7 || (left -= k.bytes) < 0)) continue;
      _keeper.unkeep(id);
    }
  }

  /// Takes the least loved out until it all fits in [size].
  void _fit(int size, DateTime at) {
    var now = used(_lib);
    if (now <= size) return;
    for (final (id, k, _) in _worst(at)) {
      if (now <= size) return;
      _keeper.unkeep(id);
      now -= k.bytes;
    }
  }

  /// The least loved first, and the longest there of those. What was just
  /// played may well be playing.
  List<(String, Kept, double)> _worst(DateTime at) {
    final lib = _lib, last = lib.recent.take(2).toSet();
    return [
      for (final e in lib.kept.entries)
        if (e.value.auto && !last.contains(e.key)) (e.key, e.value, lib.songs[e.key] == null ? -1.0 : fondness(lib, lib.songs[e.key]!, at)),
    ]..sort((a, b) => a.$3 != b.$3 ? a.$3.compareTo(b.$3) : a.$2.day.compareTo(b.$2.day));
  }
}
