import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/core/bits.dart';
import 'package:saltana/core/art.dart';
import 'package:saltana/core/words.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/mishaps.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/newer.dart';
import 'package:saltana/data/settings.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/main.dart';
import 'package:saltana/version.dart';
import 'package:saltana/player/deck.dart';
import 'package:saltana/player/player.dart';
import 'package:saltana/screens/bring.dart';
import 'package:saltana/screens/home.dart';
import 'package:saltana/screens/lists.dart';
import 'package:saltana/screens/lyrics.dart';
import 'package:saltana/screens/pick.dart';
import 'package:saltana/screens/search.dart';
import 'package:saltana/screens/settings.dart';
import 'package:saltana/screens/shell.dart';

import '../film/stage.dart';

Future<void> back(WidgetTester t, Studio a) async {
  await t.binding.handlePopRoute();
  await a.calm();
}

void main() {
  setUpAll(Studio.fonts);
  Future<Studio> open(WidgetTester t, {bool empty = false, double scale = 1, Size size = const Size(390, 844), bool still = false}) async {
    if (still) {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    final a = Studio(t, empty: empty, scale: scale, size: size);
    await a.open();
    return a;
  }

  testWidgets('search, play, and go back a step at a time', (t) async {
    final a = await open(t);
    await t.tap(find.text('أغنية أو مطرب أو playlist، أو الزق رابط'));
    await a.calm();
    expect(a.c.read(tabProvider), 1);
    await t.enterText(find.byType(EditableText), 'محمد منير');
    await a.calm(1600);
    expect(find.text('مطرب'), findsOneWidget);
    // Free to stream, so it simply plays.
    await t.tap(find.text('أنتيكا').last);
    await a.calm();
    expect(a.c.read(playerProvider).stage, Stage.ready);
    expect(a.world.sound.what, 'https://x/wust.mp3');
    await t.tap(find.bySemanticsLabel(RegExp('شغالة دلوقتي')).first);
    await a.calm();
    expect(a.c.read(stageProvider).full, isTrue);
    a.c.read(stageProvider.notifier).words(true);
    await a.calm();
    expect(find.byType(LyricsPage), findsOneWidget);
    await back(t, a);
    expect(a.c.read(stageProvider), (full: true, words: false));
    await back(t, a);
    expect(a.c.read(stageProvider).full, isFalse);
    await back(t, a);
    expect(a.c.read(tabProvider), 0);
    await a.close();
  });

  testWidgets('a song that is not found is passed over, with a word about it', (t) async {
    final a = await open(t);
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -500));
    await a.calm();
    await t.tap(find.text('بتمنى أنساك').first);
    await a.calm();
    expect(find.byType(PickVideo), findsNothing);
    final now = a.c.read(playerProvider);
    expect((now.stage, now.song!.title == 'بتمنى أنساك'), (Stage.ready, false));
    expect(find.textContaining('فكمّلنا باللي بعدها'), findsOneWidget);
    // It can still be pointed out by hand, and then it's that one.
    await a.c.read(playerProvider.notifier).settle(now.queue.first, const Source(From.youtube, 'abcdefghijk'));
    await a.c.read(playerProvider.notifier).play([now.queue.first]);
    await a.calm();
    expect(a.world.deck.what, 'abcdefghijk');
    await a.close();
  });

  testWidgets('a song that cannot be had looks it, and brings another by the same singer', (t) async {
    final a = await open(t);
    a.c.read(askProvider.notifier).ask();
    await a.calm();
    await t.enterText(find.byType(EditableText), 'محمد منير');
    await a.calm(1600);
    await a.calm(1600);
    double shown(String title) => t.widget<AnimatedOpacity>(find.ancestor(of: find.text(title).last, matching: find.byType(AnimatedOpacity)).first).opacity;
    expect((shown('أنتيكا'), shown('ما بلاش')), (1, .5));
    await t.tap(find.text('ما بلاش').last);
    await a.calm();
    final now = a.c.read(playerProvider);
    expect((now.stage, now.song!.title, now.song!.artist), (Stage.ready, 'نسينا', 'محمد منير'));
    // Never the one that was already on, from the top.
    await t.tap(find.text('ما بلاش').last);
    await a.calm();
    final then = a.c.read(playerProvider);
    expect((then.stage, then.song!.title == 'نسينا', then.song!.title == 'ما بلاش'), (Stage.ready, false, false));
    await a.close();
  });

  testWidgets('a search made with no net is made again by itself once there is one', (t) async {
    final a = await open(t);
    a.world.net.down = true;
    a.world.phone.net!(false);
    a.c.read(askProvider.notifier).ask();
    await a.calm();
    await t.enterText(find.byType(EditableText), 'أنتيكا');
    await a.calm(1600);
    expect((find.text('مفيش نت').evaluate().length, find.byType(SongRow).evaluate().length), (1, 0));
    a.world.net.down = false;
    a.world.phone.net!(true);
    await a.calm(1600);
    expect((find.text('مفيش نت').evaluate().length, find.byType(SongRow).evaluate().isEmpty), (0, false));
    await a.close();
  });

  testWidgets('with a video the cover is the big one, and nothing lies over the video', (t) async {
    final a = await open(t, size: const Size(400, 860));
    await a.c.read(playerProvider.notifier).play([s('ansak', video: 'abcdefghijk'), s('daft')]);
    a.c.read(stageProvider.notifier).open();
    await a.calm();
    // Where the video goes. There's none to be had in a test.
    const small = Rect.fromLTWH(180, 860 - 214, 200, 200);
    final big = t.getRect(find.byWidgetPredicate((x) => x is Cover && x.size == 400));
    expect(big.width, greaterThan(200));
    expect(big.overlaps(small), isFalse);
    for (final label in ['الكلمات', 'الدور']) {
      expect(t.getRect(find.text(label).last).overlaps(small), isFalse);
    }
    await a.close();
  });

  testWidgets('a list made by others is found by name, opened and kept', (t) async {
    final a = await open(t);
    a.c.read(tabProvider.notifier).to(1);
    await a.calm();
    await t.enterText(find.byType(EditableText), 'سهرة الخميس');
    await a.calm(1600);
    // Its very name, so it's above the songs.
    expect(t.getTopLeft(find.text('سهرة الخميس').last).dy, lessThan(t.getTopLeft(find.text('أغاني').last).dy));
    await t.tap(find.text('سهرة الخميس').last);
    await a.calm();
    expect(find.byType(ListingPage), findsOneWidget);
    await t.tap(find.byType(KeepList));
    await a.calm();
    expect(a.c.read(libraryProvider).lists.first.name, 'سهرة الخميس');
    await t.tap(find.byType(KeepList));
    await a.calm();
    expect(a.c.read(libraryProvider).lists.any((l) => l.name == 'سهرة الخميس'), isFalse);
    await a.close();
  });

  testWidgets('a link to one song just plays it', (t) async {
    final a = Studio(t)..world.phone.sent = 'https://music.example/yellow';
    a.world.net.answers = {'music.example': '<meta property="og:title" content="Coldplay – Yellow"><meta property="og:type" content="music.song">', 'api.deezer.com/track': {'preview': 'https://shop.example/y.mp3'}};
    await a.open();
    await a.calm();
    expect(a.c.read(playerProvider).song!.title, 'Yellow');
    expect(find.byType(BringPage), findsNothing);
    await a.close();
  });

  testWidgets('a link to a list opens it ready to play', (t) async {
    final a = Studio(t)..world.phone.sent = 'https://www.deezer.com/playlist/77';
    a.world.net.answers = {'api.deezer.com/playlist/77': {'title': 'By the sea', 'nb_tracks': 12, 'picture_big': 'p'}};
    await a.open();
    await a.calm();
    expect(find.text('By the sea'), findsWidgets);
    await t.tap(find.byType(KeepList));
    await a.calm();
    expect(a.c.read(libraryProvider).lists.first.name, 'By the sea');
    expect(find.byType(BringPage), findsOneWidget);
    await t.tap(find.text('شغّل'));
    await a.calm();
    expect(a.c.read(playerProvider).queue.length, 12);
    await a.close();
  });

  testWidgets('somebody new picks singers and gets songs for it', (t) async {
    final a = await open(t, empty: true);
    expect(find.text('مين بتحب تسمعه؟'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('شيرين').first);
    await a.calm(1600);
    expect(a.c.read(libraryProvider).isStar('شيرين'), isTrue);
    expect(find.text('مختارة ليك'), findsOneWidget);
    // None of them could be found, and they're better than an empty page.
    expect(a.c.read(adviceProvider).value!.forYou.length, greaterThan(3));
    await a.close();
  });

  testWidgets('no screen names the places songs come from', (t) async {
    final a = await open(t);
    final named = RegExp('youtube|spotify|deezer|apple music|jamendo|audius', caseSensitive: false);
    for (var i = 0; i < 3; i++) {
      a.c.read(tabProvider.notifier).to(i);
      await a.calm();
      expect(find.textContaining(named), findsNothing);
    }
    for (final page in [const SettingsPage(), const BringPage(), const ListPage(null)]) {
      a.c.read(tabProvider.notifier).open(page);
      await a.calm();
      expect(find.textContaining(named), findsNothing, reason: '$page');
    }
    await a.close();
  });

  testWidgets('the play button outlives itself, and says why it cannot', (t) async {
    final a = await open(t);
    final p = a.c.read(playerProvider.notifier);
    await p.play([s('ansak', video: 'abcdefghijk'), s('daft')]);
    await a.calm();
    a.world.deck.fail(const DeckRefusal(0));
    await a.calm();
    expect(find.text('محتاجة نت'), findsOneWidget);
    // The strip is swapped for the one with a video while this is on its way.
    await t.tap(find.bySemanticsLabel('شغّل').last);
    await a.calm();
    expect(a.c.read(playerProvider).video, isTrue);
    expect(t.takeException(), isNull);
    await a.close();
  });

  testWidgets('the player follows the finger up and down', (t) async {
    final a = await open(t);
    final p = a.c.read(playerProvider.notifier);
    await p.play([s('wust', free: true), s('daft', free: true)]);
    await a.calm();
    await t.fling(find.text('أنتيكا').last, const Offset(0, -300), 1500);
    await a.calm();
    expect(a.c.read(stageProvider).full, isTrue);
    // The cover pushed aside brings the next song.
    await t.fling(find.byType(FittedBox).last, const Offset(-250, 0), 1200);
    await a.calm();
    expect(a.c.read(playerProvider).song!.title, startsWith('Get Lucky'));
    await t.fling(find.byType(FittedBox).last, const Offset(0, 300), 1500);
    await a.calm();
    expect(a.c.read(stageProvider).full, isFalse);
    // A half-hearted pull goes back where it was.
    await t.timedDrag(find.text('Daft Punk').last, const Offset(0, -80), const Duration(milliseconds: 600));
    await a.calm();
    expect(a.c.read(stageProvider).full, isFalse);
    await a.close();
  });

  testWidgets('a deleted list can be had back', (t) async {
    final a = await open(t);
    final l = a.c.read(libraryProvider).lists.first;
    a.c.read(tabProvider.notifier).to(2);
    await a.calm();
    a.c.read(tabProvider.notifier).open(ListPage(l.id));
    await a.calm();
    await t.tap(find.byWidgetPredicate((w) => w is IconTap && w.label == 'خيارات أكتر').first);
    await a.calm();
    await t.tap(find.text('امسح الـplaylist'));
    await a.calm(600);
    expect(a.c.read(libraryProvider).list(l.id), isNull);
    expect(find.byType(ListPage), findsNothing);
    await t.tap(find.text('رجّعها'));
    await a.calm();
    expect(a.c.read(libraryProvider).lists.first.name, l.name);
    await a.close();
  });

  testWidgets('a new list is made and a song goes in it', (t) async {
    final a = await open(t);
    a.c.read(tabProvider.notifier).to(2);
    await a.calm();
    await t.tap(find.bySemanticsLabel('playlist جديدة'));
    await a.calm();
    await t.tap(find.text('playlist جديدة').last);
    await a.calm();
    await t.enterText(find.byType(EditableText).last, '  رايق  ');
    await a.calm();
    await t.tap(find.text('اعملها'));
    await a.calm();
    expect(a.c.read(libraryProvider).lists.first.name, 'رايق');
    expect(find.text('لسه مفيش أغاني'), findsOneWidget);
    await a.close();
  });

  testWidgets('a new version is told of once, and opens where it can be had', (t) async {
    final a = Studio(t)..world.net.answers = {'/releases/latest': Uri.parse('https://x/releases/tag/v99.1.0')};
    await a.open();
    await t.tap(find.text('نسخة 99.1.0 من سلطنة نزلت'));
    await a.calm();
    expect(a.world.phone.log.single, endsWith('/releases/latest'));
    await t.tap(find.bySemanticsLabel('مش دلوقتي'));
    await a.calm();
    expect(find.textContaining('99.1.0'), findsNothing);
    a.c.invalidate(newerProvider);
    await a.calm();
    expect(find.textContaining('99.1.0'), findsNothing);
    // Asked once a day, however often the app's opened.
    expect(a.world.net.asked.where((u) => u.contains('releases')).length, 1);
    await a.close();
  });

  testWidgets('settings say which version this is, and hand over what went wrong', (t) async {
    final a = await open(t, size: const Size(390, 2400));
    Mishaps.open(a.world.store);
    Mishaps.note(StateError('odd thing at https://x.example/search?q=secret'));
    Mishaps.note(const NetTrouble(Trouble.offline));
    a.c.read(tabProvider.notifier).open(const SettingsPage());
    await a.calm();
    expect(find.text(version), findsOneWidget);
    await t.tap(find.text('في مشكلة؟'));
    final said = a.world.phone.log.single;
    expect((said.contains('Saltana $version'), said.contains('odd thing'), said.contains('secret'), said.contains('NetTrouble')), (true, true, false, false));
    await t.tap(find.text('الخصوصية'));
    await a.calm();
    expect(find.textContaining('مفيش حساب'), findsOneWidget);
    await a.close();
  });

  testWidgets('when it cannot open it says so, and can be tried again', (t) async {
    var n = 0;
    await t.pumpWidget(Shut(again: () => n++));
    await t.tap(find.byType(Btn));
    await t.pump(const Duration(seconds: 1));
    expect(n, 1);
  });

  testWidgets('a shared link opens itself', (t) async {
    final a = Studio(t, empty: true)..world.phone.sent = 'شوف دي https://example.com/nothing';
    await a.open();
    await a.calm();
    expect(find.textContaining('مش لاقيين أغاني في الرابط ده'), findsOneWidget);
    await a.close();
  });

  testWidgets('a line that mixes both languages reads the right way', (t) async {
    Future<TextDirection?> way(String s, TextDirection page) async {
      await t.pumpWidget(Directionality(textDirection: page, child: Named(s, style: null)));
      return t.widget<Text>(find.byType(Text)).textDirection;
    }

    expect(await way('Get Lucky (feat. X)', TextDirection.rtl), TextDirection.ltr);
    expect(await way('Spotify أو Deezer', TextDirection.rtl), TextDirection.rtl);
    expect(await way('تملي معاك', TextDirection.ltr), TextDirection.rtl);
    expect(await way('1999', TextDirection.rtl), TextDirection.rtl);
  });

  testWidgets('the room for offline songs is chosen in the settings', (t) async {
    final a = Studio(t);
    await a.open();
    await t.tap(find.bySemanticsLabel('الإعدادات'));
    await a.calm();
    expect(find.text('أغاني من غير نت'), findsOneWidget);
    expect(a.c.read(settingsProvider).room, 250);
    await t.ensureVisible(find.text('1 جيجا'));
    await t.tap(find.text('1 جيجا'));
    await a.calm();
    expect(a.c.read(settingsProvider).room, 1024);
    await a.close();
  });

  testWidgets('no permission says what to do about it', (t) async {
    final a = Studio(t, empty: true)..world.phone.files = null;
    await a.open();
    await t.tap(find.text('شغّل الأغاني اللي على موبايلك'));
    await a.calm();
    await t.tap(find.text('افتح الإعدادات'));
    expect(a.world.phone.log, ['settings']);
    await a.close();
  });

  for (final (size, scale) in const [(Size(320, 568), 1.0), (Size(320, 568), 2.0), (Size(360, 640), 1.3), (Size(360, 780), 1.3), (Size(844, 390), 1.0), (Size(800, 1280), 1.0)]) {
    testWidgets('nothing spills at $size ×$scale', (t) async {
      final a = await open(t, size: size, scale: scale, still: true);
      final lib = a.c.read(libraryProvider), tabs = a.c.read(tabProvider.notifier), stage = a.c.read(stageProvider.notifier), p = a.c.read(playerProvider.notifier);
      for (final songs in [
        [s('daft', free: true), s('umm', free: true)],
        [s('umm', video: 'abcdefghijk'), s('daft')],
        [s('ansak'), s('daft')],
      ]) {
        await p.play(songs);
        for (var i = 0; i < 3; i++) {
          tabs.to(i);
          await a.calm(200);
        }
        tabs.open(ListPage(lib.lists.first.id));
        await a.calm(200);
        stage.open();
        await a.calm(200);
        stage.words(true);
        await a.calm(200);
        stage.close();
        await a.calm(200);
      }
      await a.close();
    });
  }

  test('counting in Arabic', () {
    const w = Words(true);
    expect([0, 1, 2, 3, 10, 11, 99, 100, 101, 103, 111].map(w.songs), [
      'مفيش أغاني', 'أغنية واحدة', 'أغنيتين', '3 أغاني', '10 أغاني', '11 أغنية', '99 أغنية', '100 أغنية', '101 أغنية', '103 أغاني', '111 أغنية', //
    ]);
  });

  test('the video in an address', () {
    expect(videoIn('https://m.youtube.com/watch?v=abcdefghijk'), 'abcdefghijk');
    expect(videoIn('https://m.youtube.com/watch?app=x&v=abcde-_hijk&pp=1'), 'abcde-_hijk');
    expect(videoIn('https://www.youtube.com/shorts/abcdefghijk?x'), 'abcdefghijk');
    expect(videoIn('https://m.youtube.com/results?search_query=v'), isNull);
    expect(videoIn(null), isNull);
  });
}
