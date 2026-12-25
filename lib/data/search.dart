import 'dart:async';

import 'match.dart';
import 'net.dart';
import 'places.dart';
import 'song.dart';

/// One answer to one question. It grows as places reply, and nobody has to
/// know there was more than one.
class Found {
  const Found(this.typed, {this.songs = const [], this.artists = const [], this.albums = const [], this.lists = const [], this.done = false, this.trouble});
  final String typed;
  final List<Song> songs;
  final List<Artist> artists;
  final List<Album> albums;
  final List<Listing> lists;
  final bool done;

  /// Only when nobody at all could answer.
  final Trouble? trouble;

  bool get empty => songs.isEmpty && artists.isEmpty && albums.isEmpty && lists.isEmpty;
}

/// Arabic in English letters is written with numbers, "ma3ak" and "7abibi",
/// and nobody files songs that way. The same without them, if there were any.
String? spelt(String typed) {
  if (!RegExp(r'[a-z][23578]|[23578][a-z]', caseSensitive: false).hasMatch(typed)) return null;
  const as = {'2': 'a', '3': 'a', '5': 'kh', '7': 'h', '8': 'gh'};
  return [
    for (final w in typed.split(' ')) RegExp('[a-zA-Z]').hasMatch(w) ? w.split('').map((c) => as[c] ?? c).join() : w,
  ].join(' ');
}

/// Asks everywhere at once. The first answer waits a moment for a second one,
/// so the list doesn't jump about under a finger.
Stream<Found> search(Places p, String typed, {bool given = false}) {
  final out = StreamController<Found>();
  final from = <int, List<Song>>{};
  final free = <Album>[], albums = <Album>[];
  var lists = <Listing>[];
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
                (f.length > 2 && (alike(bones(a.name), f) > .55 || bones(a.name).contains(f)) || plain(a.name).contains(plain(typed)) || named(typed, [a.name]).isNotEmpty))
              a,
        ],
        albums: given ? free : [...albums, ...free],
        lists: lists,
        done: done,
        trouble: done && from.isEmpty && artists.isEmpty && albums.isEmpty && free.isEmpty && lists.isEmpty && failed > 0 ? trouble : null,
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
    ask(p.lists(typed), (l) => lists = l);
    // The same words with letters where the numbers were.
    if (spelt(typed) case final other?) ask(p.deezer(other, limit: 20), (l) => from[4] = l);
  } else {
    ask(p.jamendo(typed), (l) => from[3] = l);
    ask(p.archive(typed), free.addAll);
  }
  ask(p.audius(typed), (l) => from[2] = given ? [for (final s in l) if (s.keepable != null) s] : l);
  out.onCancel = () => soon?.cancel();
  return out.stream;
}
