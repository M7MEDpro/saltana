import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/advice.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/match.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/search.dart';
import 'package:saltana/data/song.dart';

import 'fakes.dart';

Song by(String n, String who, {int weight = 0}) => Song(id: 'deezer:$n', title: 'Song $n', artist: who, seconds: 200, sources: [Source(From.deezer, n)]);

void main() {
  final now = DateTime(2026, 12, 25), today = now.millisecondsSinceEpoch ~/ 86400000;
  Library lib({List<String> liked = const [], Map<String, Count> counts = const {}, List<Artist> stars = const [], required List<Song> songs}) =>
      Library(songs: {for (final s in songs) s.id: s}, liked: liked, counts: counts, stars: stars);

  test('a heart, plays, skips and time all count', () {
    final a = by('a', 'X'), b = by('b', 'X'), c = by('c', 'X'), d = by('d', 'X');
    final l = lib(songs: [a, b, c, d], liked: [a.id], counts: {b.id: (plays: 4, skips: 0, day: today), c.id: (plays: 4, skips: 0, day: today - 60), d.id: (plays: 0, skips: 3, day: today)});
    expect(fondness(l, a, now), 3);
    expect(fondness(l, b, now), greaterThan(fondness(l, c, now) * 3));
    expect(fondness(l, d, now), lessThan(0));
  });

  test('singers come out in order, chosen ones first', () {
    final l = lib(
      songs: [by('a', 'Low'), by('b', 'High'), by('c', 'High')],
      liked: ['deezer:b', 'deezer:c'],
      counts: {'deezer:a': (plays: 1, skips: 0, day: today)},
      stars: const [Artist('9', 'Chosen', null)],
    );
    expect(favourites(l, now).map((x) => x.$1), ['Chosen', 'High', 'Low']);
  });

  test('suggests nothing already known, nobody tired of, and no singer over and over', () {
    final l = lib(songs: [by('a', 'One'), by('s', 'Tired')], liked: ['deezer:a'], counts: {'deezer:s': (plays: 0, skips: 4, day: today)});
    final out = blend(l, [
      (2, [by('a', 'One'), for (var i = 0; i < 9; i++) by('o$i', 'One'), by('s', 'Tired'), by('t', 'Two')]),
      (1, [by('t', 'Two'), by('u', 'Three')]),
    ], seed: 1, now: now);
    expect(out.map((s) => s.id), isNot(contains('deezer:a')));
    expect(out.map((s) => s.id), isNot(contains('deezer:s')));
    expect(out.where((s) => s.artist == 'One').length, 2);
    expect(out.map((s) => s.artist), containsAll(['Two', 'Three']));
    for (var i = 1; i < 3; i++) {
      expect(out[i].artist, isNot(out[i - 1].artist));
    }
  });

  test('what follows a song goes with it, in the order of taste', () {
    final near = [for (final (i, n) in ['One', 'Two', 'Tired', 'Loved', 'Five', 'Six'].indexed) by('n$i', n)];
    expect(after(lib(songs: const []), [by('x', 'Seed')], [near], now: now), near);
    final l = lib(
      songs: [by('a', 'Loved'), by('b', 'Seed'), by('far', 'Elsewhere'), by('t', 'Tired')],
      liked: ['deezer:a', 'deezer:b', 'deezer:far'],
      counts: {'deezer:t': (plays: 0, skips: 4, day: today)},
      stars: const [Artist('9', 'Loved', null)],
    );
    final out = [for (final s in after(l, [by('x', 'Seed')], [near], now: now)) s.artist];
    expect(out.first, 'Loved');
    expect(out.where((x) => x != 'Seed').last, 'Tired');
    // Their own favourites come back too, though not from another world.
    expect(out, contains('Seed'));
    expect(out, isNot(contains('Elsewhere')));
  });

  test('a whole page of it from a couple of hearts, and it survives being saved', () async {
    Map<String, Object?> artist(int id, String n) => {'id': id, 'name': n, 'nb_fan': 100, 'picture_big': 'p$id'};
    final net = FakeNet({
      'search/artist': {'data': [artist(7, 'Singer a')]},
      '/artist/7/radio': {
        'data': [for (var i = 0; i < 12; i++) {'id': i, 'title': 'Tune $i', 'duration': 200, 'rank': 5, 'artist': artist(i, 'Other ${'bcdfghjklmnp'[i]}'), 'album': {'title': 'A'}}],
      },
      '/artist/7/related': {'data': [artist(8, 'Near by')]},
      '/artist/7/albums': {
        'data': [
          {'id': 1, 'title': 'New one', 'release_date': '2026-12-01', 'record_type': 'album'},
          {'id': 2, 'title': 'Old one', 'release_date': '2020-12-01', 'record_type': 'album'},
        ],
      },
    });
    final l = lib(songs: [song('a')], liked: ['deezer:a']);
    final a = await advise(Places(Net(net.client)), l, now: now);
    // Names a letter apart can sound the same, and count as one singer.
    expect(a.forYou.length, greaterThan(8));
    expect((a.mixes.single.name, a.mixes.single.songs.length > 8), ('Singer a', true));
    expect(a.singers.single.name, 'Near by');
    expect(a.fresh.map((x) => x.title), ['New one']);
    final b = Advice.of(jsonDecode(jsonEncode(a.toJson())) as Map);
    expect((b.forYou.length, b.mixes.single.name, b.fresh.single.title, b.singers.single.id), (a.forYou.length, 'Singer a', 'New one', '8'));
  });

  test('nothing liked, nothing asked', () async {
    final net = FakeNet();
    expect((await advise(Places(Net(net.client)), Library(), now: now)).empty, isTrue);
    expect(net.asked, isEmpty);
  });

  test('lists by name: the full ones, the well named and one of each first', () async {
    Map<String, Object?> list(int id, String t, int n) => {'id': id, 'title': t, 'nb_tracks': n, 'public': true, 'picture_big': 'p', 'user': {'name': 'x'}};
    final p = Places(Net(FakeNet({
      '/search/playlist': {'data': [list(1, 'Rock', 2), list(2, 'My rock and more', 80), list(3, 'Rock', 60), list(4, 'rock', 90)]},
      '/playlist/3/tracks': {'data': [{'id': 5, 'title': 'T', 'duration': 9, 'rank': 1, 'artist': {'name': 'W'}, 'album': {'title': 'A'}}]},
    }).client));
    final l = await p.lists('rock');
    expect(l.map((x) => x.id), ['3', '2', '4']);
    expect((await p.songsIn('3')).single.title, 'T');
  });

  test('Arabic typed in English letters and numbers', () {
    expect(spelt('tamally ma3ak'), 'tamally maaak');
    expect(spelt('7abibi ya nour'), 'habibi ya nour');
    for (final s in ['3 daqat', '1999', 'Maroon 5', 'تملي معاك', 'hello']) {
      expect(spelt(s), isNull, reason: s);
    }
  });

  test('nobody sings twice running while there is somebody else', () {
    final out = spread([by('1', 'A'), by('2', 'A'), by('3', 'A'), by('4', 'B'), by('5', 'A')]);
    expect(out.map((s) => s.artist).join(), 'ABAA');
    expect(sameArtist(out[0].artist, out[1].artist), isFalse);
  });
}
