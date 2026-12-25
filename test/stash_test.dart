import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/settings.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/data/stash.dart';

import 'fakes.dart';

const mb = 1048576;
const words = ['River', 'Lantern', 'Copper', 'Monday', 'Harbour', 'Feather', 'Marble', 'Orchard', 'Signal', 'Velvet', 'Canyon', 'Thunder'];
const makers = ['Olga', 'Bram', 'Teresa', 'Kofi', 'Yuki', 'Pablo', 'Ingrid', 'Rashid', 'Lena', 'Dimitri', 'Farah'];

Future<void> until(bool Function() yes) async {
  for (var i = 0; i < 300 && !yes(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(yes(), isTrue);
}

Map given(String id, String title, String who) => {'id': id, 'title': title, 'duration': 60, 'is_downloadable': true, 'user': {'name': who}};

void main() {
  late World w;
  late ProviderContainer c;
  void open(World x) {
    w = x;
    c = ProviderContainer(overrides: w.overrides);
    addTearDown(c.dispose);
  }

  Library now() => c.read(libraryProvider);
  Librarian lib() => c.read(libraryProvider.notifier);
  Stash stash() => c.read(stashProvider);
  void room(int n) => c.read(settingsProvider.notifier).set(c.read(settingsProvider).copy(room: n));
  Song free(String id) => song(id, free: true, seconds: 60);
  Set<String> auto() => {for (final e in now().kept.entries) if (e.value.auto) e.key};
  Map<String, Object?> files(int size) => {for (final id in 'abcdefgh'.split('')) 'free.example/$id': List.filled(size, 7)};
  void likeAll(String ids) {
    for (final id in ids.split('')) {
      lib().like(free(id));
    }
  }

  test('starts with 250 MB, and remembers another choice', () {
    open(World());
    expect(c.read(settingsProvider).room, 250);
    room(1024);
    w.store.flush();
    open(World(dir: w.dir));
    expect(c.read(settingsProvider).room, 1024);
  });

  test('saves what is loved by itself, and only what may be saved', () async {
    open(World(net: files(1000)));
    likeAll('ab');
    lib().like(song('z'));
    await stash().run();
    expect(auto(), {'deezer:a', 'deezer:b'});
    expect(c.read(downloadsProvider), isEmpty);
  });

  test('knows nobody yet, costs money, or is off: saves nothing', () async {
    open(World(net: files(1000)));
    likeAll('a');
    await stash().run();
    expect(auto(), isEmpty);
    likeAll('bc');
    w.phone.costs = true;
    await stash().run();
    expect(auto(), isEmpty);
    w.phone.costs = false;
    room(0);
    await stash().run();
    expect(auto(), isEmpty);
    room(250);
    await stash().run();
    expect(auto().length, 3);
  });

  test('never goes over its room, and a smaller one is made at once', () async {
    open(World(net: files(3 * mb)));
    likeAll('abcdef');
    room(10);
    await stash().run();
    expect(auto().length, 3);
    expect(Stash.used(now()), lessThanOrEqualTo(10 * mb));
    final before = w.net.asked.length;
    await stash().run();
    expect(w.net.asked.where((u) => u.contains('free.example')).length, 3, reason: 'nothing goes round and round: ${w.net.asked.skip(before)}');
    room(4);
    await stash().run();
    expect(auto().length, 1);
    room(0);
    await stash().run();
    expect(auto(), isEmpty);
  });

  test('what the listener saved is theirs: not counted, not touched', () async {
    open(World(net: files(3 * mb)));
    c.read(downloadsProvider.notifier).add([free('a')]);
    await until(() => now().kept.isNotEmpty);
    likeAll('bcd');
    room(4);
    await stash().run();
    expect(auto().length, 1);
    // Asking to save one that's here by itself makes it theirs.
    final id = auto().single;
    expect(c.read(downloadsProvider.notifier).add([now().songs[id]!]), 1);
    room(0);
    await stash().run();
    expect(now().kept.keys, {'deezer:a', id});
  });

  test('one that was taken out does not come back', () async {
    open(World(net: files(1000)));
    likeAll('abc');
    await stash().run();
    stash().drop('deezer:b');
    await stash().run();
    expect(auto(), {'deezer:a', 'deezer:c'});
  });

  test('no net: it stops, says nothing, and tries another time', () async {
    open(World(net: files(1000)));
    likeAll('abc');
    w.net.down = true;
    await stash().run();
    expect(auto(), isEmpty);
    expect(c.read(downloadsProvider), isEmpty);
    w.net.down = false;
    await stash().run();
    expect(auto().length, 3);
  });

  test('one that is gone does not hold up the rest', () async {
    open(World(net: {...files(1000), 'free.example/b': 404}));
    likeAll('abc');
    await stash().run();
    expect(auto(), {'deezer:a', 'deezer:c'});
    expect(c.read(downloadsProvider), isEmpty);
  });

  test('fills up with songs like them, and changes some of those in time', () async {
    Map<String, Object?> net(List<Map> l) => {'tracks/trending': {'data': l}, '/stream': List.filled(3 * mb, 7)};
    open(World(net: net([for (var i = 0; i < 6; i++) given('n$i', words[i], i == 5 ? 'Singer z' : makers[i])])));
    for (final x in 'xyz'.split('')) {
      lib().like(song(x));
    }
    room(10);
    await stash().run();
    // A loved singer's song goes first.
    expect((auto().length, auto().first), (3, 'audius:n5'));
    final first = auto();

    // A week on, there's a new list, and a little of the old makes way.
    w.store.flush();
    open(World(dir: w.dir, net: net([for (var i = 0; i < 6; i++) given('m$i', words[i + 6], makers[i + 5])])));
    room(16);
    await stash().run(DateTime.now().add(const Duration(days: 8)));
    expect(auto().where((x) => x.startsWith('audius:m')), isNotEmpty);
    expect(auto().intersection(first), isNotEmpty);
    expect(Stash.used(now()), lessThanOrEqualTo(16 * mb));
  });

  test('is all there after closing', () async {
    open(World(net: files(1000)));
    likeAll('abc');
    await stash().run();
    w.store.flush();
    open(World(dir: w.dir));
    expect(auto().length, 3);
  });
}
