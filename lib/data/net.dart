import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// What went wrong, in terms a screen can say something useful about.
enum Trouble { offline, busy, gone, odd }

class NetTrouble implements Exception {
  const NetTrouble(this.kind, [this.what = '']);
  final Trouble kind;
  final String what;
  @override
  String toString() => 'NetTrouble(${kind.name}) $what';
}

class Net {
  Net([http.Client? client, this._now = DateTime.now]) : client = client ?? http.Client();
  final http.Client client;
  final DateTime Function() _now;

  static const agent = 'Mozilla/5.0 (Linux; Android 14; Mobile) Saltana/0.1';
  final _kept = <String, (DateTime, Object?)>{};
  final _going = <String, Future<Object?>>{};

  /// Deezer turns everybody away who asks more than fifty times in five
  /// seconds, so past that we wait our turn rather than be told no.
  static const _most = 45, _span = Duration(seconds: 5);
  final _asked = <DateTime>[];
  Future<void> _turn = Future.value();
  Future<void> _wait(Uri u) => u.host != 'api.deezer.com' ? Future.value() : _turn = _turn.then((_) async {
    var now = _now();
    _asked.removeWhere((t) => now.difference(t) > _span);
    if (_asked.length >= _most) {
      await Future<void>.delayed(_span - now.difference(_asked[_asked.length - _most]));
      now = _now();
    }
    _asked.add(now);
  });

  Future<http.Response> get(Uri u, {Map<String, String> headers = const {}, Duration wait = const Duration(seconds: 12)}) async {
    final http.Response r;
    try {
      r = await client.get(u, headers: {'User-Agent': agent, ...headers}).timeout(wait);
    } on TimeoutException {
      throw NetTrouble(Trouble.busy, u.host);
    } catch (e) {
      // No route, no name for the host, a connection cut half way.
      throw NetTrouble(Trouble.offline, '$e');
    }
    if (r.statusCode == 200) return r;
    throw NetTrouble(switch (r.statusCode) {
      404 || 410 || 400 => Trouble.gone,
      429 || >= 500 => Trouble.busy,
      _ => Trouble.odd,
    }, '${u.host} ${r.statusCode}');
  }

  Future<String> text(Uri u, {Map<String, String> headers = const {}, Duration wait = const Duration(seconds: 15)}) async =>
      utf8.decode((await get(u, headers: headers, wait: wait)).bodyBytes, allowMalformed: true);

  /// A page of text, remembered the same way.
  Future<String> kept(String url, {Duration fresh = const Duration(hours: 1)}) {
    final had = _kept[url];
    if (had != null && DateTime.now().difference(had.$1) < fresh) return Future.value(had.$2 as String);
    return (_going[url] ??= () async {
      try {
        final t = await text(Uri.parse(url), wait: const Duration(seconds: 8));
        _kept[url] = (DateTime.now(), t);
        return t;
      } finally {
        unawaited(_going.remove(url));
      }
    }()).then((t) => t! as String);
  }

  /// Asks once for the same thing, however many want it, and remembers it for
  /// [fresh].
  Future<dynamic> json(
    Uri u, {
    Map<String, String> headers = const {},
    Duration wait = const Duration(seconds: 12),
    Duration fresh = const Duration(minutes: 20),
  }) {
    final key = '$u ${headers['Accept-Language'] ?? ''}';
    final had = _kept[key];
    if (had != null && DateTime.now().difference(had.$1) < fresh) return Future.value(had.$2);
    return _going[key] ??= () async {
      try {
        Object? j;
        for (var again = false; ; again = true) {
          await _wait(u);
          final t = await text(u, headers: headers, wait: wait);
          try {
            j = jsonDecode(t);
          } on FormatException {
            throw NetTrouble(Trouble.odd, u.host);
          }
          // Deezer says 200 and puts the refusal inside.
          if (j is! Map || j['error'] is! Map || (j['error'] as Map).isEmpty) break;
          // Others behind the same address count too.
          if ((j['error'] as Map)['code'] == 4 && !again) {
            await Future<void>.delayed(const Duration(milliseconds: 1500));
            continue;
          }
          throw NetTrouble((j['error'] as Map)['code'] == 4 ? Trouble.busy : Trouble.gone, '${u.host} ${j['error']}');
        }
        _kept[key] = (DateTime.now(), j);
        if (_kept.length > 120) _kept.remove(_kept.keys.first);
        return j;
      } finally {
        unawaited(_going.remove(key));
      }
    }();
  }
}
