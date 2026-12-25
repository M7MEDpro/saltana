import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/screens/moods.dart';

import 'fakes.dart';

class Lists extends Places {
  Lists(super.net, this.all);
  final List<Song> all;
  @override
  Future<List<Song>> mood(List<String> names) async => all;
  @override
  Future<List<Song>> kind(String name) async => [for (var i = 0; i < 5; i++) song('$name $i', free: true)];
}

void main() {
  Future<List<String>> ask(World w, List<Song> all, String mood, {Map<String, List<Song>> start = const {}}) async {
    final c = ProviderContainer(overrides: [...w.overrides, startProvider.overrideWithValue(() async => ByteData.sublistView(Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode({for (final e in start.entries) e.key: [for (final s in e.value) s.toJson()]})))))), placesProvider.overrideWith((ref) => Lists(Net(w.net.client), all))]);
    addTearDown(c.dispose);
    var last = const <Song>[];
    c.listen(moodProvider((mood, true)), (_, s) => last = s.value ?? last, fireImmediately: true);
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    w.store.flush();
    return [for (final s in last) s.title];
  }

  final mixed = [for (var i = 0; i < 12; i++) song('$i', free: i.isOdd)];

  test('a mood holds only what plays at a tap, and is there at once next time', () async {
    final w = World();
    final got = await ask(w, mixed, 'حزين');
    expect(got, unorderedEquals([for (var i = 1; i < 12; i += 2) 'Song $i']));
    // Asked again with nothing to be had: it's from last time.
    expect(await ask(World(dir: w.dir), const [], 'حزين'), got);
  });

  test('a new copy of the app has something at once, and newer songs the next time', () async {
    final w = World(), start = {'Sad_ar': [song('old', free: true)]};
    expect(await ask(w, mixed, 'حزين', start: start), ['Song old']);
    expect(await ask(World(dir: w.dir), const [], 'حزين', start: start), hasLength(6));
    // Not reached: what there was stays.
    expect(await ask(World(), const [], 'حزين', start: start), ['Song old']);
  });

  test('with next to nothing found, all of it is shown', () async {
    expect(await ask(World(), [song('a', free: true), song('b'), song('c')], 'راب'), ['Song a', 'Song b', 'Song c']);
  });

  test('music for studying is free and full', () async {
    expect(await ask(World(), const [], 'مذاكرة'), hasLength(5));
  });

  test('what ships has every mood in it', () {
    final all = jsonDecode(utf8.decode(gzip.decode(File('assets/moods.gz').readAsBytesSync()))) as Map;
    for (final m in moods.where((m) => !m.keyed && m.kind == null)) {
      for (final k in ['${m.en}_ar', if (m.askedEn != null) '${m.en}_en']) {
        final songs = [for (final s in all[k] as List) Song.of(s as Map)];
        expect(songs.length, greaterThan(3), reason: k);
        expect(songs.every((s) => s.at(From.youtube) != null), isTrue, reason: k);
      }
    }
  });

  test('two by two, with or without a key', () {
    expect((moods.length.isEven, moods.where((m) => !m.keyed).length.isEven), (true, true));
  });
}
