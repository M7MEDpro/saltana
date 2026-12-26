import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/settings.dart';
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

  // What the net says about one singer with a channel of their own.
  Map<String, Object?> known(String id, String title, {String singer = 'Singer x'}) => {
    'search/artist': {'data': [{'id': 7, 'name': singer, 'nb_fan': 9}]},
    'feeds/videos.xml': '<feed><entry><yt:videoId>$id</yt:videoId><title>$title</title><author><name>$singer</name></author></entry></feed>',
  };

  test('a song nobody has whole waits to be shown once, and remembers it', () async {
    expect(await p().play([song('x')]), Stage.pick);
    expect((now().on, w.sound.what), (false, null));
    await p().settle(now().song!, const Source(From.youtube, 'thevideo123'));
    expect((now().stage, w.deck.what), (Stage.ready, 'thevideo123'));
    // The same song from somewhere else is known too.
    await p().stop();
    expect(await p().play([song('x')]), Stage.ready);
  });

  test('finds the whole song on the singer own channel, without asking', () async {
    open(World(net: known('thevideo123', 'Singer x - Song x (Official Video)'), table: '7\tabc\t'));
    expect(await p().play([song('x')]), Stage.ready);
    expect((now().video, w.deck.what), (true, 'thevideo123'));
    expect(c.read(libraryProvider).known(song('x')).at(From.youtube)!.matched, isNotNull);
  });

  test('finds an older song with the label, the record before a concert', () async {
    final old = Song(id: 'o', title: 'وغلاوتك', artist: 'عمرو دياب');
    open(World(net: known('concert1234', 'عمرو دياب - وغلاوتك - حفل القاهرة'), table: '7\tabc\t\nlabels\t\tnobodys1234Somebody Else - Song|therecord12Amr Diab - We Ghalawtak / عمرو دياب - و غلاوتك'));
    expect(await p().play([old]), Stage.ready);
    expect(w.deck.what, 'therecord12');
    expect(await p().has(old), isTrue);
    // Charts often have only the name in Latin letters.
    expect(await p().has(Song(id: 'l', title: 'We Ghalawtak', artist: 'Amr Diab')), isTrue);
    expect(await p().has(Song(id: 'm', title: 'We Ghalawtak', artist: 'Sia')), isFalse);
    expect(await p().has(Song(id: 'q', title: 'قمرين', artist: 'عمرو دياب')), isFalse);
  });

  test('off the net it says so at once, and plays what is on the phone', () async {
    c.read(onlineProvider);
    w.phone.net!(false);
    expect(await p().play([song('a', free: true)]), Stage.stuck);
    expect((now().why, w.sound.what), (Why.offline, null));
    expect(await p().play([song('f', file: true)]), Stage.ready);
    w.phone.net!(true);
    expect(await p().play([song('a', free: true)]), Stage.ready);
  });

  test('one that will not play gives way to the next by itself', () async {
    open(World(net: known('thevideo123', 'Singer x - Song x'), table: '7\tabc\tothervideo1Song x'));
    await p().play([song('x')]);
    expect(w.deck.what, 'thevideo123');
    w.deck.fail(const DeckRefusal(150));
    await settle();
    expect((now().stage, w.deck.what), (Stage.ready, 'othervideo1'));
    w.deck.fail(const DeckRefusal(150));
    await settle();
    expect((now().stage, now().why), (Stage.stuck, Why.refused));
  });

  test('a list played as a whole starts with a song it has all of', () async {
    await p().play([song('x'), song('y'), free[1], free[2]]);
    expect((now().song!.title, now().at), ('Song b', 2));
    // Asked for by itself, it's that one or none.
    expect(await p().play([song('x'), free[1]], at: 0), Stage.pick);
    expect(now().song!.title, 'Song x');
    // Going on and back pass over it too.
    await p().play([free[0], song('x'), free[1]]);
    await p().next();
    expect(now().song!.title, 'Song b');
    await p().back();
    expect(now().song!.title, 'Song a');
  });

  test('left to itself it passes over what it cannot find', () async {
    await p().play([free[0], song('x'), free[1]]);
    w.sound.end();
    await settle();
    expect(now().song!.title, 'Song b');
  });

  Map<String, Object?> like(List<String> names) => {
    'search/artist': {'data': [{'id': 7, 'name': 'Singer a', 'nb_fan': 9}]},
    '/artist/7/radio': {
      'data': [
        for (final (i, n) in names.indexed) {'id': 100 + i, 'title': 'Song $n', 'duration': 200, 'rank': 5, 'artist': {'id': i, 'name': 'Singer $n'}, 'album': {'title': 'A'}},
      ],
    },
  };

  test('goes on with songs like the last, and only ones it has all of', () async {
    open(World(net: like(['quiet', 'river']), table: ''));
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('101', free: true).copy(title: 'Song river', artist: 'Singer river')));
    await p().play([free[0]]);
    for (var i = 0; i < 100 && now().queue.length < 2; i++) {
      await settle();
    }
    expect(now().queue.map((s) => s.title), ['Song a', 'Song river']);
    w.sound.end();
    await settle();
    expect(now().song!.title, 'Song river');
  });

  test('a song put on while others were being looked for gets its own', () async {
    open(World(net: like(['quiet', 'river']), table: ''));
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('101', free: true).copy(title: 'Song river', artist: 'Singer river')));
    unawaited(p().play([free[0]]));
    await p().play([free[1]]);
    for (var i = 0; i < 100 && now().queue.length < 2; i++) {
      await settle();
    }
    expect(now().queue.map((s) => s.title), ['Song b', 'Song river']);
  });

  test('with the phone locked it goes on with what plays that way', () async {
    open(World(net: like(['quiet', 'river']), table: ''));
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('100', video: 'videovideo1').copy(title: 'Song quiet', artist: 'Singer quiet')));
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('mine', file: true)));
    p().away(true);
    await p().play([free[0]]);
    w.sound.end();
    for (var i = 0; i < 100 && now().song!.title == 'Song a'; i++) {
      await settle();
    }
    expect((now().song!.title, now().on, now().how), ('Song mine', true, How.file));
    expect(now().queue.map((s) => s.title), isNot(contains('Song quiet')));
  });

  test('two quick taps at the end never go back to the top', () async {
    open(World(net: like(['river', 'stone', 'cloud']), table: ''));
    for (final (i, n) in ['river', 'stone', 'cloud'].indexed) {
      c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('${100 + i}', free: true).copy(title: 'Song $n', artist: 'Singer $n')));
    }
    await p().play([free[1], free[0]], at: 1);
    await Future.wait([p().next(), p().next()]);
    expect(now().at, 3);
    expect(now().on, isTrue);
  });

  test('with nothing known to go with it, what is on the phone follows', () async {
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('mine', file: true)));
    await p().play([free[0]]);
    await p().next();
    expect((now().song!.title, now().how), ('Song mine', How.file));
  });

  test('when none of what goes with it can be had, it is what is on the phone', () async {
    open(World(net: like(['100', '101', '102'])));
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('mine', file: true)));
    await p().play([free[0]]);
    await p().next();
    expect((now().song!.title, now().stage), ('Song mine', Stage.ready));
  });

  test('next with nothing to go on to leaves the song playing', () async {
    await p().play([free[0]]);
    await p().next();
    expect((now().song!.title, now().on, w.sound.on), (free[0].title, true, true));
  });

  test('a file on the phone comes before a video of the same song', () async {
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(Song(id: 'file:1', title: 'Song v', artist: 'Singer v', seconds: 201, sources: const [Source(From.file, 'content://1', url: 'content://1', full: true)])));
    await p().play([song('v', video: 'videovideo1')], at: 0);
    expect((now().how, w.sound.what), (How.file, 'content://1'));
    // One that's only spelt nearly the same isn't it.
    await p().play([song('y', video: 'videovideo1').copy(title: 'Song vy', artist: 'Singer v')], at: 0);
    expect(now().how, How.video);
    // Nor is another singer's song of that name.
    await p().play([song('w', video: 'videovideo1').copy(title: 'Song v', artist: 'Somebody else')], at: 0);
    expect(now().how, How.video);
  });

  test('stops at the end when told to', () async {
    open(World(net: like(['river'])));
    final set = c.read(settingsProvider);
    c.read(settingsProvider.notifier).set(set.copy(goOn: false));
    c.read(libraryProvider.notifier).put(c.read(libraryProvider.notifier).remember(song('100', free: true)));
    await p().play([free[0]]);
    await settle();
    expect(now().queue.length, 1);
    w.sound.end();
    await settle();
    expect(now().stage, Stage.idle);
  });

  test('keeps count of what was heard and what was passed over', () async {
    await p().play(free);
    w.sound.tick(120);
    await p().next();
    w.sound.tick(5);
    await p().next();
    w.sound.tick(1);
    await p().next();
    final n = c.read(libraryProvider).counts;
    expect((n['deezer:a']?.plays, n['deezer:b']?.skips, n['deezer:c']), (1, 1, null));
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

  test('back in sight, a video goes on by itself, unless it was paused', () async {
    await p().play([song('v', video: 'videovideo1')]);
    p().away(true);
    await settle();
    expect(now().on, isFalse);
    // Not even when asked from the lock screen.
    await p().toggle();
    expect((now().on, w.deck.on), (false, false));
    p().away(false);
    await settle();
    expect((now().on, w.deck.on), (true, true));
    await p().pause();
    p()
      ..away(true)
      ..away(false);
    await settle();
    expect(now().on, isFalse);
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

  test('a video its owner keeps to themselves', () async {
    await p().play([song('v', video: 'videovideo1')]);
    w.deck.fail(const DeckRefusal(150));
    await settle();
    expect((now().stage, now().why), (Stage.stuck, Why.refused));
    // It was the listener's own choice, so it's still theirs.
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
