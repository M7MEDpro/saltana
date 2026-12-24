import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'downloads.dart';
import 'library.dart';
import 'net.dart';
import 'song.dart';

/// Brought songs come as bare names. Their covers and numbers are looked up
/// quietly, a few at a time, once each.
final fillerProvider = Provider<Filler>(Filler.new);

class Filler {
  Filler(this._ref);
  final Ref _ref;
  final _queue = <String>[], _tried = <String>{};
  var _busy = 0;

  void fill(Iterable<Song> songs) {
    final lib = _ref.read(libraryProvider);
    for (final s in songs) {
      final k = lib.known(s);
      if (k.art == null && lib.songs.containsKey(k.id) && _tried.add(k.id)) _queue.add(k.id);
    }
    _go();
  }

  /// The same for songs only being looked at. [on] says whether to go on.
  Future<void> look(List<Song> songs, bool Function(int i, Song s) on) async {
    var next = 0, more = true;
    Future<void> hand() async {
      while (more && next < songs.length) {
        final i = next++, s = _ref.read(libraryProvider).known(songs[i]);
        if (s.art != null) {
          if (s != songs[i] || songs[i].art == null) more = on(i, s) && more;
          continue;
        }
        try {
          final full = await _ref.read(placesProvider).fill(s);
          if (!_ref.mounted) return;
          if (!identical(full, s)) more = on(i, _join(s, full)) && more;
        } on NetTrouble catch (e) {
          if (e.kind == Trouble.offline) more = false;
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) hand()]);
  }

  /// Whatever [now] already knew, like its video, stays.
  Song _join(Song now, Song full) {
    final here = {for (final x in now.sources) x.from};
    return now.copy(
      art: now.art ?? full.art,
      album: now.album ?? full.album,
      isrc: now.isrc ?? full.isrc,
      seconds: now.seconds == 0 ? full.seconds : null,
      also: full.also,
      sources: [...now.sources, for (final x in full.sources) if (!here.contains(x.from)) x],
    );
  }

  void _go() {
    while (_busy < 4 && _queue.isNotEmpty) {
      _busy++;
      unawaited(_one(_queue.removeAt(0)).whenComplete(() {
        _busy--;
        if (_ref.mounted) _go();
      }));
    }
  }

  Future<void> _one(String id) async {
    final s = _ref.read(libraryProvider).songs[id];
    if (s == null) return;
    try {
      final full = await _ref.read(placesProvider).fill(s);
      if (!_ref.mounted || identical(full, s)) return;
      final now = _ref.read(libraryProvider).songs[id];
      if (now == null) return;
      _ref.read(libraryProvider.notifier).put(_join(now, full));
    } on NetTrouble catch (e) {
      // Tried again next time the list is opened.
      _tried.remove(id);
      if (e.kind == Trouble.offline) _queue.clear();
    }
  }
}
