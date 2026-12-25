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
  Future<List<String>> ask(World w, List<Song> all, String mood) async {
    final c = ProviderContainer(overrides: [...w.overrides, placesProvider.overrideWith((ref) => Lists(Net(w.net.client), all))]);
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

  test('with next to nothing found, all of it is shown', () async {
    expect(await ask(World(), [song('a', free: true), song('b'), song('c')], 'راب'), ['Song a', 'Song b', 'Song c']);
  });

  test('music for studying is free and full', () async {
    expect(await ask(World(), const [], 'مذاكرة'), hasLength(5));
  });

  test('two by two, with or without a key', () {
    expect((moods.length.isEven, moods.where((m) => !m.keyed).length.isEven), (true, true));
  });
}
