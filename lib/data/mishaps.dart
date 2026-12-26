import 'dart:io';

import '../version.dart';
import 'net.dart';
import 'store.dart';

/// What went wrong, written down on the phone and sent nowhere. The listener
/// can read it and share it themselves.
abstract final class Mishaps {
  static const _most = 15;
  static Store? _store;
  static var _all = <String>[];

  static void open(Store s) {
    _store = s;
    _all = readable(s.read('mishaps'), (x) => x as String);
  }

  static void note(Object e, [StackTrace? at]) {
    // No net is no fault of the app's.
    if (e is NetTrouble || e is SocketException) return;
    final where = '${at ?? ''}'.split('\n').where((l) => l.contains('package:saltana')).take(4).map((l) => l.trim());
    // An address can hold what was searched for, which is nobody's business.
    final what = [e, ...where].join('\n  ').replaceAll(RegExp(r'(https?|content|file)://\S+'), '…');
    final short = what.length > 700 ? what.substring(0, 700) : what;
    if (_all.any((x) => x.endsWith(short))) return;
    _all = [..._all, '${DateTime.now().toIso8601String().substring(0, 16)} $short'];
    if (_all.length > _most) _all = _all.sublist(_all.length - _most);
    _store?.write('mishaps', () => _all);
  }

  static String get report => ['Saltana $version, ${Platform.operatingSystem} ${Platform.operatingSystemVersion}', ..._all].join('\n\n');
}
