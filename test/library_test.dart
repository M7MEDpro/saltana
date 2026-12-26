import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/phone.dart';
import 'package:saltana/data/song.dart';

import 'fakes.dart';

void main() {
  late World w;
  late ProviderContainer c;
  void open([World? world]) {
    w = world ?? World();
    c = ProviderContainer(overrides: w.overrides);
    final store = w.store;
    addTearDown(() {
      c.dispose();
      store.flush();
    });
  }

  setUp(open);
  Librarian lib() => c.read(libraryProvider.notifier);
  Library now() => c.read(libraryProvider);
  Future<void> until(bool Function() f) async {
    for (var i = 0; i < 200 && !f(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(f(), isTrue);
  }

  test('the same song from two places is one song', () {
    lib().like(song('a'));
    final other = song('a', free: true).copy(id: 'itunes:9');
    expect(now().likes(other), isTrue);
    expect(lib().like(other), isFalse);
    expect(now().songs.length, 1);
    expect(now().liked, isEmpty);
    expect(now().songs.values.first.keepable, isNotNull);
  });

  test('is all there after closing', () {
    final l = lib().make('سهرة', songs: [song('a'), song('b'), song('a')], link: 'https://x');
    lib().like(song('c'));
    lib().nudge('deezer:c', -200);
    w.store.flush();
    open(World(dir: w.dir));
    expect((now().lists.single.name, now().lists.single.id, now().shift['deezer:c']), ('سهرة', l.id, -200));
    expect(now().lists.single.songs, ['deezer:a', 'deezer:b']);
    expect(now().liked, ['deezer:c']);
  });

  test('singers and counts are there after closing too', () {
    lib().star(const Artist('7', 'محمد منير', 'p'));
    lib().played(song('a'));
    lib().heard(song('a'), through: true);
    lib().heard(song('a'), through: true);
    lib().heard(song('a'), through: false);
    w.store.flush();
    open(World(dir: w.dir));
    expect((now().isStar('محمد منير'), now().stars.single.id), (true, '7'));
    expect((now().counts['deezer:a']!.plays, now().counts['deezer:a']!.skips), (2, 1));
    expect(now().most.map((s) => s.id), ['deezer:a']);
    expect(lib().star(const Artist('7', 'محمد منير', 'p')), isFalse);
    expect(now().stars, isEmpty);
  });

  test('a broken file falls back to the one before', () {
    lib().like(song('a'));
    w.store.flush();
    lib().like(song('b'));
    w.store.flush();
    w.store.file('library.json').writeAsStringSync('{"v":1,"songs":[{"id"');
    open(World(dir: w.dir));
    expect(now().liked, ['deezer:a']);
    expect(w.store.file('library.json.bad').existsSync(), isTrue);
  });

  test('one song that cannot be read costs that song, not the library', () {
    lib().like(song('a'));
    lib().make('سهرة', songs: [song('a'), song('b')]);
    lib().star(const Artist('7', 'محمد منير', 'p'));
    lib().heard(song('a'), through: true);
    w.store.flush();
    final f = w.store.file('library.json'), j = jsonDecode(f.readAsStringSync()) as Map;
    (j['songs'] as List)
      ..add({'id': 'x', 'title': 7})
      ..add({'id': 'y', 'title': 't', 'artist': 'a', 'sources': [{'from': 'nowhere', 'id': '1'}]});
    (j['stars'] as List).add('?');
    j['shift'] = 'what';
    (j['counts'] as Map)['deezer:b'] = [1];
    final was = jsonEncode(j);
    f.writeAsStringSync(was);
    open(World(dir: w.dir));
    expect(now().songs.keys, unorderedEquals(['deezer:a', 'deezer:b']));
    expect(now().liked, ['deezer:a']);
    expect((now().stars.single.id, now().lists.single.name), ('7', 'سهرة'));
    expect(now().lists.single.songs, ['deezer:a', 'deezer:b']);
    expect(now().counts.keys, ['deezer:a']);
    // What it was is kept to one side before anything's written over it.
    lib().like(song('c'));
    w.store.flush();
    expect(w.store.file('library.json.bad').readAsStringSync(), was);
  });

  test('back from a backup, songs whose files did not come are not said to be here', () {
    for (final k in ['a', 'b']) {
      lib().like(song(k));
      lib().keep('deezer:$k', Kept('$k.mp3', 9));
    }
    w.store.file('songs/a.mp3').writeAsStringSync('a');
    w.store.flush();
    open(World(dir: w.dir));
    expect((now().offline(song('a')), now().offline(song('b')), now().liked.length), (true, false, 2));
  });

  test('taking a playlist away can be undone', () {
    lib().make('a');
    lib().make('b');
    final undo = lib().drop(now().lists.last.id);
    expect(now().lists.length, 1);
    undo();
    expect(now().lists.map((l) => l.name), ['b', 'a']);
  });

  test('music on the phone finds the songs it belongs to', () {
    lib().make('p', songs: [const Song(id: 'spotify:1', title: 'Yellow', artist: 'Coldplay', seconds: 267, sources: [Source(From.spotify, '1')])]);
    final f = fileSong({'uri': 'content://7', 'title': 'Coldplay - Yellow', 'artist': '<unknown>', 'ms': 266000});
    lib().own([f, fileSong({'uri': 'content://8', 'name': 'rec_01.mp3', 'ms': 4000})]);
    expect(now().offline(now().songs['spotify:1']!), isTrue);
    expect(now().songs.length, 2);
    // The file is deleted from the phone; the song stays in the playlist.
    lib().own([]);
    expect(now().songs.keys, ['spotify:1']);
    expect(now().offline(now().songs['spotify:1']!), isFalse);
  });

  group('downloads', () {
    Downloads d() => c.read(downloadsProvider.notifier);
    test('saves the song, its cover stays optional, and only what may be saved', () async {
      open(World(net: {'free.example/a': List.filled(5000, 7)}));
      expect(d().add([song('a', free: true), song('b')]), 1);
      await until(() => now().kept.isNotEmpty);
      final k = now().kept['deezer:a']!;
      expect((k.bytes, w.store.file('songs/${k.file}').lengthSync()), (5000, 5000));
      expect(c.read(downloadsProvider), isEmpty);
      expect(d().add([song('a', free: true)]), 0);
      lib().unkeep('deezer:a');
      expect(w.store.file('songs/${k.file}').existsSync(), isFalse);
    });
    test('waits for wifi, then goes', () async {
      open(World(net: {'free.example/a': List.filled(10, 7)}));
      w.phone.costs = true;
      d().add([song('a', free: true)]);
      await until(() => c.read(downloadsProvider)['deezer:a']?.wait == Wait.wifi);
      w.phone.costs = false;
      d().go();
      await until(() => now().kept.isNotEmpty);
    });
    test('says so when it has gone, waits when the net is down, and stops when told', () async {
      open(World(net: {'free.example/a': 404}));
      d().add([song('a', free: true)]);
      await until(() => c.read(downloadsProvider)['deezer:a']?.wait == Wait.gone);
      d().cancel('deezer:a');
      w.net.down = true;
      d().add([song('b', free: true)]);
      await until(() => c.read(downloadsProvider)['deezer:b']?.wait == Wait.net);
      w.store.flush();
      open(World(dir: w.dir, net: {'free.example/b': List.filled(10, 7)}));
      expect(c.read(downloadsProvider).keys, ['deezer:b']);
      await until(() => now().kept.containsKey('deezer:b'));
    });
    test('a web page is not a song', () async {
      open(World(net: {'free.example/a': '<html>sign in to the wifi</html>'}));
      d().add([song('a', free: true)]);
      await until(() => c.read(downloadsProvider)['deezer:a']?.wait != Wait.turn);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(now().kept, isEmpty);
    });
  });

  tearDownAll(() {
    for (final d in Directory.systemTemp.listSync().whereType<Directory>().where((d) => d.path.contains('saltana'))) {
      try {
        d.deleteSync(recursive: true);
      } on FileSystemException {
        // Still held by a test that's finishing.
      }
    }
  });
}
