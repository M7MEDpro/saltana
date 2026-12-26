import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saltana/data/downloads.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/phone.dart';
import 'package:saltana/data/singers.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/data/store.dart';
import 'package:saltana/player/player.dart';
import 'package:saltana/player/sound.dart';

class FakeVoice implements Voice {
  final _at = StreamController<Duration>.broadcast(sync: true), _of = StreamController<Duration?>.broadcast(sync: true);
  final _going = StreamController<bool>.broadcast(sync: true), _wait = StreamController<bool>.broadcast(sync: true);
  final _end = StreamController<void>.broadcast(sync: true), _fail = StreamController<Object>.broadcast(sync: true);
  final log = <String>[];
  String? what;
  bool on = false;
  double loud = 1;
  Object? refuse;

  void tick(num s, [int of = 200]) {
    _of.add(Duration(seconds: of));
    _at.add(Duration(microseconds: (s * 1e6).round()));
  }

  void end() => _end.add(null);
  void fail(Object e) => _fail.add(e);
  void going_(bool g) => _going.add(on = g);

  @override
  Stream<Duration> get at => _at.stream;
  @override
  Stream<Duration?> get length => _of.stream;
  @override
  Stream<bool> get going => _going.stream;
  @override
  Stream<bool> get waiting => _wait.stream;
  @override
  Stream<void> get ended => _end.stream;
  @override
  Stream<Object> get failed => _fail.stream;
  @override
  Future<void> load(String what, {Duration from = Duration.zero, bool play = true}) async {
    if (refuse != null) throw refuse!;
    this.what = what;
    log.add('load $what${from > Duration.zero ? ' ${from.inSeconds}' : ''}');
    _wait.add(false);
    on = play;
  }

  @override
  Future<void> play() async => on = true;
  @override
  Future<void> pause() async => on = false;
  @override
  Future<void> seek(Duration to) async => log.add('seek ${to.inSeconds}');
  @override
  Future<void> stop() async => on = false;
  @override
  Future<void> volume(double v) async => loud = v;
}

class FakePhone extends Phone {
  FakePhone({this.files = const [], this.costs = false});
  List<Song>? files;
  bool costs;
  final log = <String>[];
  String? sent;
  @override
  Future<String?> shared() async {
    final s = sent;
    sent = null;
    return s;
  }

  @override
  Future<List<Song>?> songs() async => files;
  @override
  Future<Uint8List?> art(String uri) async => null;
  @override
  Future<bool> metered() async => costs;
  void Function(bool)? net;
  @override
  void onNet(void Function(bool) tell) => net = tell;
  @override
  Future<void> open(String url) async => log.add('open $url');
  @override
  Future<void> share(String text) async => log.add('share $text');
  @override
  Future<void> settings() async => log.add('settings');
}

/// A net that answers what it's told to, and is down for everything else.
class FakeNet {
  FakeNet([this.answers = const {}]);
  Map<String, Object?> answers;
  final asked = <String>[];
  bool down = false;

  late final client = MockClient((r) async {
    asked.add('${r.url}');
    if (down) throw const SocketException('down');
    for (final e in answers.entries) {
      if (!'${r.url}'.contains(e.key)) continue;
      final a = e.value;
      if (a is int) return http.Response('', a, request: r);
      if (a is Uri) return http.Response('', 302, headers: {'location': '$a'}, request: r);
      if (a is List<int>) return http.Response.bytes(a, 200, headers: {'content-type': 'audio/mpeg'}, request: r);
      return http.Response.bytes(utf8.encode(a is String ? a : jsonEncode(a)), 200, headers: {'content-type': a is String ? 'text/html' : 'application/json'}, request: r);
    }
    return http.Response('', 404, request: r);
  });
}

class World {
  World({Map<String, Object?> net = const {}, Directory? dir, List<Song> files = const [], this.table = ''}) : dir = dir ?? Directory.systemTemp.createTempSync('saltana'), net = FakeNet(net), phone = FakePhone(files: files);
  /// Lines of what's known of singers: number, channels, videos.
  final String table;
  final Directory dir;
  final FakeNet net;
  final FakePhone phone;
  final sound = FakeVoice(), deck = FakeVoice();
  late final store = Store(dir);

  late final List<Override> overrides = [
    storeProvider.overrideWithValue(store),
    netProvider.overrideWithValue(Net(net.client)),
    phoneProvider.overrideWithValue(phone),
    singersProvider.overrideWithValue(Singers(() async => ByteData.sublistView(Uint8List.fromList(gzip.encode(utf8.encode('\n$table\n')))))),
    countryProvider.overrideWithValue('EG'),
    soundProvider.overrideWithValue(sound),
    deckProvider.overrideWithValue(deck),
    downloadClientProvider.overrideWithValue(() => net.client),
  ];
}

Song song(String n, {bool free = false, bool file = false, String? video, int seconds = 200}) => Song(
  id: 'deezer:$n',
  title: 'Song $n',
  artist: 'Singer $n',
  seconds: seconds,
  sources: [
    Source(From.deezer, n),
    if (free) Source(From.audius, n, url: 'https://free.example/$n.mp3', full: true, keep: true, by: 'Singer $n', license: 'CC BY'),
    if (file) Source(From.file, 'content://$n', url: 'content://$n', full: true),
    if (video != null) Source(From.youtube, video),
  ],
);
