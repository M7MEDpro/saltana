import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/player/deck.dart';
import 'package:saltana/player/player.dart';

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
    c.listen(playerProvider, (_, _) {});
  }

  setUp(open);
  Player p() => c.read(playerProvider.notifier);
  Playing now() => c.read(playerProvider);
  final free = [for (final n in 'abcde'.split('')) song(n, free: true)];
  Future<void> settle() => Future.delayed(const Duration(milliseconds: 5));

  test('plays, moves on by itself, and rests at the end', () async {
    expect(await p().play(free.take(2).toList()), Stage.ready);
    expect(w.sound.what, 'https://free.example/a.mp3');
    w.sound.tick(12);
    expect(c.read(clockProvider).at.value.inSeconds, 12);
    w.sound.end();
    await settle();
    expect(now().song!.title, 'Song b');
    w.sound.end();
    await settle();
    expect((now().stage, now().on), (Stage.idle, false));
    expect(c.read(libraryProvider).recent, ['deezer:b', 'deezer:a']);
  });

  test('prefers what is on the phone, then the whole song, then its video', () async {
    await p().play([song('a', free: true, file: true, video: 'videovideo1')]);
    expect(w.sound.what, 'content://a');
    await p().play([song('b', free: true, video: 'videovideo1')]);
    expect(w.sound.what, startsWith('https://free'));
    await p().play([song('c', video: 'videovideo1')]);
    expect((w.deck.what, now().video, w.sound.on), ('videovideo1', true, false));
    await p().play([free.first]);
    expect((now().video, w.deck.on), (false, false));
  });

  test('asks once which video, and remembers', () async {
    expect(await p().play([song('x')]), Stage.pick);
    await p().settle(now().song!, const Source(From.youtube, 'thevideo123'));
    expect((now().stage, w.deck.what), (Stage.ready, 'thevideo123'));
    // The same song from somewhere else is known too.
    await p().stop();
    expect(await p().play([song('x')]), Stage.ready);
  });

  test('taps faster than answers only play the last one', () async {
    final all = [p().play([free[0]]), p().play([free[1]]), p().play([free[2]])];
    await Future.wait(all);
    expect((now().song!.title, w.sound.what), ('Song c', 'https://free.example/c.mp3'));
    expect(w.sound.log.last, contains('c.mp3'));
    for (var i = 0; i < 4; i++) {
      p().toggle();
    }
    await settle();
    expect(now().on, isTrue);
  });

  test('pausing while it is still being found stays paused', () async {
    final f = p().play([free[0]]);
    p().toggle();
    await f;
    expect((now().on, w.sound.on, now().stage), (false, false, Stage.ready));
  });

  test('out of sight a video stops and the queue goes on with what can', () async {
    await p().play([song('v', video: 'videovideo1'), song('n'), free[0]]);
    p().away(true);
    await settle();
    expect((now().on, w.deck.on), (false, false));
    p().away(false);
    await p().play([free[1], song('v', video: 'videovideo1'), song('n'), free[0]]);
    p().away(true);
    w.sound.end();
    await settle();
    expect((now().song!.title, w.sound.what), ('Song a', 'https://free.example/a.mp3'));
  });

  test('with no net it goes on with what is on the phone, or says so', () async {
    w.net.down = true;
    expect(await p().play([song('x')]), Stage.stuck);
    expect(now().why, Why.offline);
    await p().play([song('f', file: true), song('x'), song('g', file: true)]);
    w.sound.end();
    await settle();
    expect(now().song!.title, 'Song g');
    // Nothing left to play: it ends rather than going round for ever.
    await p().play([song('f', file: true), song('x'), song('y')]);
    w.sound.end();
    await settle();
    expect((now().stage, now().song!.title), (Stage.stuck, 'Song x'));
  });

  test('a video its owner keeps to YouTube', () async {
    await p().play([song('v', video: 'videovideo1')]);
    w.deck.fail(const DeckRefusal(150));
    await settle();
    expect((now().stage, now().why), (Stage.stuck, Why.refused));
    expect(c.read(libraryProvider).known(now().song!).at(From.youtube), isNotNull);
  });

  test('shuffling keeps the song that is on, and undoes', () async {
    await p().play(free, at: 2);
    p().shuffle();
    expect((now().song!.title, now().at, now().queue.toSet().length), ('Song c', 0, 5));
    p().shuffle();
    expect((now().queue, now().at), (free, 2));
  });

  test('moving and removing songs never loses the one that is on', () async {
    await p().play(free, at: 2);
    p().move(0, 4);
    expect(now().song!.title, 'Song c');
    p().move(4, 0);
    p().move(2, 0);
    expect((now().song!.title, now().at), ('Song c', 0));
    p().remove(0);
    expect(now().queue.length, 5);
    p().remove(3);
    p().playNext(song('z', free: true));
    expect((now().queue[1].title, now().queue.length), ('Song z', 5));
  });

  test('once more, and round again', () async {
    await p().play([free[0], free[1]], at: 1);
    p().again();
    w.sound.end();
    await settle();
    expect(now().song!.title, 'Song a');
    p().again();
    w.sound.end();
    await settle();
    expect((now().song!.title, w.sound.log.last), ('Song a', 'seek 0'));
  });

  test('back starts the song again unless it has only just begun', () async {
    await p().play(free, at: 1);
    w.sound.tick(40);
    await p().back();
    expect((now().at, w.sound.log.last), (1, 'seek 0'));
    await p().back();
    expect(now().at, 0);
  });

  test('comes back where it was left', () async {
    await p().play(free, at: 3);
    w.sound.tick(77);
    p().away(true);
    final dir = w.dir;
    open(World(dir: dir));
    expect((now().song!.title, now().on, c.read(clockProvider).at.value.inSeconds), ('Song d', false, 77));
    await p().toggle();
    expect(w.sound.log, ['load https://free.example/d.mp3 77']);
  });

  test('goes to sleep quietly', () {
    fakeAsync((t) {
      p().play(free);
      t.elapse(const Duration(seconds: 1));
      p().sleepIn(const Duration(minutes: 15));
      t.elapse(const Duration(minutes: 15, seconds: 3));
      expect(w.sound.loud, closeTo(.5, .1));
      expect(now().on, isTrue);
      t.elapse(const Duration(seconds: 5));
      expect((now().on, w.sound.loud, now().sleep), (false, 1.0, null));
    });
  });

  test('a headset pulled out pauses, and that shows', () async {
    await p().play(free);
    w.sound.going_(false);
    expect(now().on, isFalse);
  });
}
