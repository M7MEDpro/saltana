import 'dart:async';

import 'match.dart';
import 'net.dart';
import 'places.dart';
import 'song.dart';

/// One answer to one question. It grows as places reply, and nobody has to
/// know there was more than one.
class Found {
  const Found(this.typed, {this.songs = const [], this.artists = const [], this.albums = const [], this.done = false, this.trouble});
  final String typed;
  final List<Song> songs;
  final List<Artist> artists;
  final List<Album> albums;
  final bool done;

  /// Only when nobody at all could answer.
  final Trouble? trouble;

  bool get empty => songs.isEmpty && artists.isEmpty && albums.isEmpty;
}

/// Asks everywhere at once. The first answer waits a moment for a second one,
/// so the list doesn't jump about under a finger.
Stream<Found> search(Places p, String typed, {bool given = false}) {
  final out = StreamController<Found>();
  final from = <int, List<Song>>{};
  final free = <Album>[], albums = <Album>[];
  var artists = <Artist>[], failed = 0, left = 0;
  Trouble? trouble;
  Timer? soon;

  void say({bool done = false}) {
    soon?.cancel();
    soon = null;
    if (out.isClosed) return;
    var all = <Song>[];
    // Always in the same order, whoever was quickest.
    for (final i in from.keys.toList()..sort()) {
      all = gather(all, from[i]!);
    }
    all = [for (final s in all) if (!lifted(s, all)) s];
    final f = bones(typed);
    out.add(
      Found(
        typed,
        songs: rank(typed, all),
        artists: [
          for (final (i, a) in artists.indexed)
            if (i < 8 &&
                !artists.take(i).any((b) => bones(b.name) == bones(a.name)) &&
                (alike(bones(a.name), f) > .55 || bones(a.name).contains(f) || named(typed, [a.name]).isNotEmpty))
              a,
        ],
        albums: given ? free : [...albums, ...free],
        done: done,
        trouble: done && from.isEmpty && artists.isEmpty && albums.isEmpty && free.isEmpty && failed > 0 ? trouble : null,
      ),
    );
    if (done) out.close();
  }

  void ask<T>(Future<T> what, void Function(T) got) {
    left++;
    what
        .then(got, onError: (Object e) {
          failed++;
          final k = e is NetTrouble ? e.kind : Trouble.odd;
          // Being offline explains the rest.
          trouble = trouble == Trouble.offline ? trouble : k;
        })
        .whenComplete(() {
          left--;
          if (left == 0) return say(done: true);
          soon ??= Timer(const Duration(milliseconds: 220), say);
        });
  }

  if (!given) {
    ask(p.deezer(typed), (l) => from[0] = l);
    ask(p.itunes(typed), (l) => from[1] = l);
    ask(p.artists(typed), (l) => artists = l);
    ask(p.albums(typed), albums.addAll);
  } else {
    ask(p.jamendo(typed), (l) => from[3] = l);
    ask(p.archive(typed), free.addAll);
  }
  ask(p.audius(typed), (l) => from[2] = given ? [for (final s in l) if (s.keepable != null) s] : l);
  out.onCancel = () => soon?.cancel();
  return out.stream;
}
