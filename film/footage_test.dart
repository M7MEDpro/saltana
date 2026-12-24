import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/lyrics.dart';
import 'package:saltana/data/settings.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/main.dart';
import 'package:saltana/player/player.dart';
import 'package:saltana/screens/bring.dart';
import 'package:saltana/screens/lists.dart';
import 'package:saltana/screens/shell.dart';

import '../test/fakes.dart';
import 'rig.dart';
import 'stage.dart';

/// The shots the film is cut from, of songs that don't exist:
/// flutter test --dart-define=MADE=true film/footage_test.dart
/// Add --dart-define=SHOTS=search,play for only some of them.
const _only = String.fromEnvironment('SHOTS');
bool _want(String n) => _only.isEmpty || _only.split(',').contains(n);

/// One beat of the film's music. The words are sung on it.
const beat = 60 / 116;
Duration _b(double n) => Duration(microseconds: (n * beat * 1e6).round());

final sung = Lyrics([
  Line(_b(0), 'The last boat hums, the water’s black'),
  Line(_b(2), 'A string of lamps along your back'),
  Line(_b(4), 'I kept a seat, I kept the time'),
  Line(_b(6), 'The harbour lights are turning gold'),
  Line(_b(8), 'والبحر سامع كل كلامي'),
  Line(_b(10), 'So hold the note a little longer'),
  Line(_b(16), 'واحنا لسه في أول الليل'),
  Line(_b(18), 'Nobody here is going home'),
  Line(_b(20), 'Hold the note a little longer'),
  Line(_b(24), 'The harbour lights are turning gold'),
], synced: true);

/// What the others are singing when they come up.
Lyrics _other(String k) => Lyrics([
  Line(Duration.zero, const {'nesena': 'Four miles an hour and no one minds', 'daft': 'Round again, the painted horses', 'bakht': 'Something green came through the grey', 'tamally': 'على الموج نسينا الوقت', 'ansak': 'يا قمر أغسطس طوّل شوية'}[k] ?? 'Leave the window open, love'),
], synced: true);

const _list = [('Slow Ferry', 'The Low Tides', 'nesena'), ('Harbour Lights', 'Mina Sorrel', 'yunes'), ('Carousel', 'Palm Radio', 'daft'), ('على الموج', 'فرقة المينا', 'tamally'), ('Night Bus', 'Kite Theory', 'weeknd'), ('Paper Suns', 'Ode & Ivory', 'yellow'), ('Concrete Garden', 'Kasr', 'bakht'), ('Telegraph', 'The Low Tides', 'massar')];

/// Answers with a pause, as a net does.
class Band extends Told {
  Band(super.net);
  static Future<T> _soon<T>(int ms, T v) => Future.delayed(Duration(milliseconds: ms), () => v);
  @override
  Future<List<Song>> deezer(String q, {int limit = 40}) => _soon(260, ['yunes', 'hello', 'umm', 'bohemian', 'weeknd'].map((k) => s(k, free: true)).toList());
  @override
  Future<List<Song>> jamendo(String q) async => const [];
  @override
  Future<List<Artist>> artists(String q) => _soon(260, const [Artist('1', 'Mina Sorrel', 'mina', fans: 9)]);
  @override
  Future<List<Album>> albums(String q) async => const [Album('deezer:1', 'Harbour Lights', 'Mina Sorrel', 'yunes', year: '2026'), Album('deezer:2', 'Second Floor', 'Mina Sorrel', 'hello', year: '2024')];
  @override
  Future<Song> fill(Song x) async {
    final i = _list.indexWhere((e) => e.$1 == x.title);
    return _soon(180 + 70 * i, i < 0 ? x : x.copy(art: _list[i].$3));
  }
}

/// Saves on the film's clock.
class Saving extends Downloads {
  @override
  Map<String, Getting> build() => {};
  @override
  int add(Iterable<Song> songs) {
    final lib = ref.read(libraryProvider);
    state = {...state, for (final x in songs) if (!lib.offline(x)) x.id: const Getting(wait: Wait.turn)};
    return state.length;
  }

  void step() {
    var n = 0;
    for (final e in state.entries.toList()) {
      if (n++ > 1) return;
      final d = e.value.done + .055 / n;
      if (d < 1) {
        state = {...state, e.key: Getting(done: d)};
      } else {
        ref.read(libraryProvider.notifier).keep(e.key, Kept('${e.key.split(':').last}.mp3', 4200000));
        state = {...state}..remove(e.key);
      }
    }
  }
}

class Takes {
  Takes(this.t, {this.lang = 'en', this.dark = false});
  final WidgetTester t;
  final String lang;
  final bool dark;
  static const link = 'https://open.spotify.com/playlist/4SundayDrive2026mixes0';
  late final world = World(net: {
    'embed/playlist': '<script id="__NEXT_DATA__" type="application/json">${jsonEncode({
      'props': {
        'pageProps': {
          'state': {
            'data': {
              'entity': {
                'type': 'playlist', 'name': 'Sunday drive', 'title': 'Sunday drive', 'id': '4SundayDrive2026mixes0', //
                'coverArt': {'sources': [{'url': 'massar'}]},
                'trackList': [for (final (i, x) in _list.indexed) {'uri': 'spotify:track:made$i', 'title': x.$1, 'subtitle': x.$2, 'duration': 200000 + i * 9000}],
              },
            },
          },
        },
      },
    })}</script>',
  });
  late final c = ProviderContainer(overrides: [
    ...world.overrides,
    placesProvider.overrideWith((ref) => Band(ref.watch(netProvider))),
    lyricsProvider.overrideWith((ref, id) async => id.endsWith('yunes') ? sung : _other(id.split(':').last)),
    downloadsProvider.overrideWith(Saving.new),
  ]);
  late final r = Rig(t, 'build/footage', dpr: 2.5);

  /// Where the song has got to, in seconds, and whether time passes.
  double at = 0;
  bool runs = true;
  String? _on;

  Future<void> open() async {
    await Studio.fonts();
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (m) async => m.method == 'Clipboard.getData' ? {'text': link} : null);
    c.read(settingsProvider.notifier).set(Settings(lang: lang, look: dark ? Look.dark : Look.light));
    final lib = c.read(libraryProvider.notifier);
    lib.make('Gym', songs: ['weeknd', 'daft', 'bakht', 'hello'].map(s));
    lib.make('Late night', songs: ['nesena', 'umm', 'tamally', 'weeknd', 'yellow', 'yunes', 'ansak', 'massar'].map((k) => s(k, free: true)));
    for (final k in ['yunes', 'tamally', 'hello']) {
      lib.like(s(k));
    }
    for (final k in ['yellow', 'tamally', 'yunes']) {
      lib.played(s(k));
    }
    r.each = () {
      if (c.read(downloadsProvider).isNotEmpty) (c.read(downloadsProvider.notifier) as Saving).step();
      if (c.read(playerProvider).song == null || !runs) return;
      final id = c.read(playerProvider).song!.id;
      if (_on != null && _on != id) at = 0;
      _on = id;
      world.sound.tick(at += 1 / 60, 262);
    };
    await r.mount(UncontrolledProviderScope(container: c, child: const App()));
    // Every cover, at every size it will be wanted, before anything is filmed.
    await warm();
  }

  Future<void> warm() async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 90)));
      await r.hold(.2);
    }
  }

  Future<void> shot(String name, Future<void> Function() f) async {
    final take = _want(name);
    if (take) await r.roll(name);
    await f();
    if (take) await r.cut();
  }

  Future<void> tab(int i) async {
    c.read(tabProvider.notifier).to(i);
    await warm();
  }

  Future<void> strike() async {
    r.each = null;
    r.strike();
    await t.pumpWidget(const SizedBox());
    c.dispose();
    await t.pump(const Duration(seconds: 20));
    world.store.flush();
  }

  Finder tapOn(String l) => find.bySemanticsLabel(RegExp(l)).last;
}

void main() {
  const long = Timeout(Duration(minutes: 9));

  testWidgets('find and play', skip: !made || !['home', 'search', 'play', 'open', 'words'].any(_want), (t) async {
    final a = Takes(t), r = a.r;
    await a.open();
    await a.shot('home', () async {
      await r.hold(.3);
      await r.drag((p) => Offset(250, 640 - 330 * p), .8);
      await r.hold(1.2);
    });
    await a.tab(1);
    // Once through unfilmed, so the covers are there when they're wanted.
    await t.enterText(find.byType(EditableText), 'mina sorrel');
    await r.hold(1.2);
    await a.warm();
    await t.enterText(find.byType(EditableText), '');
    await r.hold(.6);
    await a.shot('search', () async {
      await r.hold(.12);
      await r.type(find.byType(EditableText), 'mina sorrel', each: .062);
      await r.hold(1.15);
      await r.tap(find.text('Harbour Lights').first, after: 1.3);
    });
    await a.warm();
    a.c.read(playerProvider.notifier);
    final l = [for (final k in ['yunes', 'nesena', 'daft', 'bakht', 'ansak']) s(k, free: true)];
    await a.c.read(playerProvider.notifier).play(l, at: 0, name: 'Late night');
    a.at = 37;
    a.c.read(stageProvider.notifier).open();
    for (var i = 1; i < l.length; i++) {
      await r.hold(.6);
      await a.warm();
      await a.c.read(playerProvider.notifier).jump(i);
    }
    await a.warm();
    await a.c.read(playerProvider.notifier).jump(0);
    a.c.read(stageProvider.notifier).close();
    a.at = 37;
    await a.warm();
    await a.shot('play', () async {
      await r.hold(.1);
      await r.tap(find.text('Harbour Lights').hitTestable().last, after: 1.0);
      for (var i = 0; i < 3; i++) {
        await r.drag((p) => Offset(320 - 250 * p, 330), .3, curve: Curves.easeInOut, cutAt: .85);
        await r.hold(.72);
      }
      await r.hold(.6);
    });
    await a.c.read(playerProvider.notifier).jump(0);
    a.at = 6 * beat - .75;
    await a.warm();
    a.runs = false;
    a.at = 6 * beat - 1.5;
    a.world.sound.tick(a.at, 262);
    await r.hold(.5);
    a.runs = true;
    await a.shot('words', () async {
      await r.tap(a.tapOn('Lyrics'), after: 1.4);
      await r.hold(12 * beat);
    });
    await a.strike();
  }, timeout: long);

  testWidgets('bring and keep', skip: !made || !['bring', 'save'].any(_want), (t) async {
    final a = Takes(t), r = a.r;
    await a.open();
    await a.tab(2);
    a.c.read(tabProvider.notifier).open(const BringPage());
    await a.warm();
    await a.shot('bring', () async {
      await r.hold(.15);
      await r.tap(find.text('Paste').last, after: 1.9);
      await r.tap(find.textContaining('8 songs').last, after: 1.3);
    });
    final late_ = a.c.read(libraryProvider).lists.firstWhere((x) => x.name == 'Late night');
    a.c.read(tabProvider.notifier).open(ListPage(late_.id));
    await a.warm();
    await r.hold(3);
    await a.shot('save', () async {
      await r.hold(.2);
      await r.tap(a.tapOn('Save to phone'), after: 3.2);
    });
    await a.strike();
  }, timeout: long);

  testWidgets('in Arabic, at night', skip: !made || !['home_ar', 'now_ar'].any(_want), (t) async {
    final a = Takes(t, lang: 'ar', dark: true), r = a.r;
    await a.open();
    await a.c.read(playerProvider.notifier).play([for (final k in ['tamally', 'ansak', 'fairuz']) s(k, free: true)], name: 'سهرة');
    a.at = 50;
    await a.warm();
    await a.shot('home_ar', () async {
      await r.hold(.2);
      await r.drag((p) => Offset(150, 640 - 330 * p), .8);
      await r.hold(1.2);
    });
    await a.shot('now_ar', () async {
      await r.tap(find.text('على الموج').hitTestable().last, after: 1.3);
      await r.drag((p) => Offset(320 - 250 * p, 330), .3, curve: Curves.easeInOut, cutAt: .85);
      await r.hold(1);
    });
    await a.strike();
  }, timeout: long);
}
