import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/core/art.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/lyrics.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/settings.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/main.dart';

import '../test/fakes.dart';

/// Pictures of the real app with made-up answers, for looking at.
const covers = 'film/covers';

/// Songs and singers that don't exist, for pictures that get published.
const made = bool.fromEnvironment('MADE');

const _made = {
  'yunes': ('Harbour Lights', 'Mina Sorrel', 262), 'tamally': ('على الموج', 'فرقة المينا', 268), 'nesena': ('Slow Ferry', 'The Low Tides', 231), 'ansak': ('قمر أغسطس', 'سلمى نور', 296), //
  'yellow': ('Paper Suns', 'Ode & Ivory', 267), 'bakht': ('Concrete Garden', 'Kasr', 194), 'umm': ('Long Way Round', 'Mina Sorrel', 283), 'hello': ('Second Floor', 'Mina Sorrel', 295), //
  'hamaki': ('شباك قديم', 'يحيى فؤاد', 241), 'bohemian': ('Blue Hour', 'Mina Sorrel', 354), 'fairuz': ('صباح هادي', 'ليلى منصور', 214), 'massar': ('Telegraph', 'The Low Tides', 270), //
  'wust': ('Marble', 'Ode & Ivory', 252), 'weeknd': ('Night Bus', 'Kite Theory, Mina Sorrel', 200), 'daft': ('Carousel', 'Palm Radio', 369),
};
const _names = made ? _made : _real;
const _real = {
  'yunes': ('يونس', 'محمد منير', 262), 'tamally': ('تملي معاك', 'عمرو دياب', 268), 'nesena': ('نسينا', 'كايروكي', 231), 'ansak': ('بتمنى أنساك', 'شيرين', 296), //
  'yellow': ('Yellow', 'Coldplay', 267), 'bakht': ('البخت', 'ويجز', 194), 'umm': ('ألف ليلة وليلة', 'أم كلثوم', 2483), 'hello': ('Hello', 'Adele', 295), //
  'hamaki': ('ما بلاش', 'محمد حماقي', 241), 'bohemian': ('Bohemian Rhapsody', 'Queen', 354), 'fairuz': ('نسم علينا الهوى', 'فيروز', 214), 'massar': ('إلى الأبد', 'مسار إجباري', 270), //
  'wust': ('أنتيكا', 'وسط البلد', 252), 'weeknd': ('Blinding Lights', 'The Weeknd', 200), 'daft': ('Get Lucky (feat. Pharrell Williams)', 'Daft Punk', 369),
};

Song s(String k, {bool free = false, String? video}) {
  final (t, a, n) = _names[k]!;
  return Song(id: 'deezer:$k', title: t, artist: a, seconds: n, art: k, sources: [
    Source(From.deezer, k),
    if (free) Source(From.audius, k, url: 'https://x/$k.mp3', full: true, keep: true, by: a, license: 'CC BY 4.0', page: 'https://x'),
    if (video != null) Source(From.youtube, video),
  ]);
}

class Told extends Places {
  Told(super.net, [this.down = _up]);
  final bool Function() down;
  static bool _up() => false;
  static const _lost = NetTrouble(Trouble.offline, 'x');
  @override
  Future<List<Song>> deezer(String q, {int limit = 40}) async => down() ? throw _lost : ['yunes', 'fairuz', 'wust', 'bakht', 'hamaki', 'massar', 'nesena'].map((k) => s(k, free: k == 'wust').copy(artist: k == 'fairuz' ? 'فيروز' : 'محمد منير')).toList();
  @override
  Future<List<Song>> itunes(String q) async => down() ? throw _lost : [];
  @override
  Future<List<Song>> audius(String q) async => down() ? throw _lost : [];
  @override
  Future<List<Song>> jamendo(String q) async => down() ? throw _lost : ['daft', 'weeknd', 'hello'].map((k) => s(k, free: true)).toList();
  @override
  Future<List<Album>> archive(String q) async => [];
  @override
  Future<List<Artist>> artists(String q) async => down() ? throw _lost : const [Artist('1', 'محمد منير', 'yunes', fans: 9)];
  @override
  Future<List<Album>> albums(String q) async => down() ? throw _lost : const [Album('deezer:1', 'إمبارح كان عمري عشرين', 'محمد منير', 'wust', year: '2005'), Album('deezer:2', 'طعم البيوت', 'محمد منير', 'massar', year: '2008'), Album('deezer:3', 'يا أهل العرب والطرب', 'محمد منير', 'fairuz', year: '2012')];
  @override
  Future<List<Listing>> lists(String q, {int limit = 50}) async => down() ? throw _lost : [
    for (final (i, k) in ['wust', 'massar', 'fairuz', 'yunes', 'hamaki'].indexed) Listing('$i', i == 0 ? q : (made ? ['', 'Slow evenings', 'Harbour songs', 'صباح', 'Long drive'] : ['', 'روقان بالليل', 'أغاني الصبح', 'مشوار طويل', 'قعدة صحاب'])[i], k, 40 + i * 17),
  ];
  @override
  Future<List<Song>> songsIn(String list, {int most = 500}) => chart();
  @override
  Future<List<Song>> mood(List<String> names) => chart();
  @override
  Future<Artist?> singer(String name) async => Artist(name, name, 'yunes');
  @override
  Future<List<Song>> radio(String artist) async => ['bakht', 'massar', 'wust', 'hamaki', 'ansak', 'nesena', 'weeknd', 'daft', 'bohemian', 'umm'].map(s).toList();
  @override
  Future<List<Artist>> near(String artist) async => [for (final (i, k) in ['massar', 'wust', 'hamaki', 'bakht', 'ansak'].indexed) Artist('n$i', _names[k]!.$2, k, fans: 9)];
  @override
  Future<List<Song>> top(String artist) => deezer('');
  @override
  Future<List<Album>> records(Artist by) => albums('');
  @override
  Future<List<Song>> songsOn(Album a) => deezer('');
  @override
  Future<List<Song>> like(Song x, {bool close = false, List<String> loved = const []}) async => ['massar', 'nesena', 'wust', 'bakht', 'ansak'].map(s).toList();
  @override
  Future<List<Song>> chart() async => ['ansak', 'massar', 'hamaki', 'wust', 'bakht', 'tamally', 'yunes', 'nesena', 'fairuz', 'umm', 'hello', 'daft'].map(s).toList();
  @override
  Future<List<Song>> given() async => ['daft', 'weeknd', 'hello', 'yellow', 'bohemian'].map((k) => s(k, free: true)).toList();
}

const words = made ? _song : _lines;
const _song = Lyrics([
  Line(Duration.zero, 'The last boat hums, the water\u2019s black'),
  Line(Duration(seconds: 8), 'A string of lamps along your back'),
  Line(Duration(seconds: 16), 'I kept a seat, I kept the time'),
  Line(Duration(seconds: 24), 'والبحر سامع كل كلامي'),
  Line(Duration(seconds: 32), 'So hold the note a little longer'),
  Line(Duration(seconds: 42), 'The harbour lights are turning gold'),
  Line(Duration(seconds: 50), 'واحنا لسه في أول الليل'),
  Line(Duration(seconds: 58), 'Nobody here is going home'),
  Line(Duration(seconds: 66), 'Hold the note a little longer'),
], synced: true);
const _lines = Lyrics([
  Line(Duration.zero, 'هنا أول سطر من الأغنية'),
  Line(Duration(seconds: 6), 'وده السطر اللي بعده على طول'),
  Line(Duration(seconds: 12), 'سطر طويل شوية عشان نشوف الكلام بينزل إزاي'),
  Line(Duration(seconds: 18), ''),
  Line(Duration(seconds: 30), 'هنا بيبدأ المقطع التاني'),
  Line(Duration(seconds: 36), 'والكلمات بتمشي مع الصوت'),
  Line(Duration(seconds: 42), 'سطر كمان بعدها'),
  Line(Duration(seconds: 48), 'And one line in English'),
  Line(Duration(seconds: 54), 'وبعده سطر عربي'),
  Line(Duration(seconds: 60), 'وكمان واحد'),
  Line(Duration(seconds: 66), 'وآخر سطر هنا'),
], synced: true);

class Studio {
  Studio(this.t, {this.size = const Size(390, 844), this.scale = 1, this.dark = false, this.empty = false, this.lang = 'ar'});
  final WidgetTester t;
  final Size size;
  final double scale;
  final bool dark, empty;
  final String lang;
  final world = World();
  final _key = GlobalKey();
  late final c = ProviderContainer(overrides: [
    ...world.overrides,
    placesProvider.overrideWith((ref) => Told(ref.watch(netProvider), () => world.net.down)),
    lyricsProvider.overrideWith((ref, id) async => words),
  ]);

  static Future<void> fonts() async {
    final plex = FontLoader('Plex');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      plex.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Plex-$w.ttf').readAsBytesSync())));
    }
    await plex.load();
    await (FontLoader('Marhey')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Marhey.ttf').readAsBytesSync())))).load();
    pictures = (u) => FileImage(File('$covers/$u.jpg'));
  }

  Future<void> open() async {
    t.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2
      ..padding = const FakeViewPadding(top: 88, bottom: 48)
      ..viewPadding = const FakeViewPadding(top: 88, bottom: 48);
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    c.read(settingsProvider.notifier).set(Settings(lang: lang, look: dark ? Look.dark : Look.light, typed: const ['محمد منير', 'Coldplay', 'أغاني فيروز الصباح']));
    if (!empty) {
      final lib = c.read(libraryProvider.notifier);
      lib.make(made ? 'Gym' : 'جيم', songs: ['weeknd', 'daft', 'bohemian', 'hello', 'bakht'].map(s));
      lib.make(made ? 'Late night' : 'سهرة', songs: ['nesena', 'umm', 'tamally', 'weeknd', 'yellow', 'yunes', 'ansak'].map((k) => s(k, free: k == 'nesena' || k == 'umm' || k == 'yellow')));
      for (final k in ['yunes', 'tamally', 'hello', 'fairuz']) {
        lib.like(s(k));
      }
      for (final k in ['nesena', 'umm', 'yellow']) {
        lib.keep('deezer:$k', Kept('$k.mp3', 4200000));
      }
      for (final k in ['hello', 'yellow', 'fairuz', 'tamally', 'yunes']) {
        lib.played(s(k));
      }
    }
    await t.pumpWidget(RepaintBoundary(key: _key, child: UncontrolledProviderScope(container: c, child: const App())));
    await calm();
  }

  /// Pictures load on the real clock, everything else on the made-up one.
  Future<void> calm([int ms = 900]) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(Duration(milliseconds: ms ~/ 4));
    }
  }

  Future<void> shot(String name, {double scale = 1.5}) async {
    await t.runAsync(() async {
      final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: scale);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('film/out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      img.dispose();
    });
  }

  Future<void> close() async {
    await t.pumpWidget(const SizedBox());
    c.dispose();
    await t.pump(const Duration(seconds: 8));
    world.store.flush();
  }
}
