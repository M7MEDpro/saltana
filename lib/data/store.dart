import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Files on the phone. Every write goes to a second file which then takes the
/// first one's place, so a flat battery never leaves half a library behind.
class Store {
  Store(this.dir) {
    for (final d in ['songs', 'lyrics']) {
      Directory('${dir.path}/$d').createSync(recursive: true);
    }
  }
  final Directory dir;
  final _due = <String, Object? Function()>{};
  Timer? _timer;

  File file(String name) => File('${dir.path}/$name');

  Object? read(String name) {
    for (final n in ['$name.json', '$name.old.json']) {
      final f = file(n);
      if (!f.existsSync()) continue;
      try {
        return jsonDecode(f.readAsStringSync());
      } catch (_) {
        // Kept for looking into, and the one before it is tried.
        try {
          f.renameSync('${f.path}.bad');
        } on FileSystemException {
          // Nothing more to be done about it.
        }
      }
    }
    return null;
  }

  /// Puts a copy of what's there to one side, for when not all of it could be
  /// read and what's written next won't have the rest.
  void aside(String name) {
    try {
      file('$name.json').copySync(file('$name.json.bad').path);
    } on FileSystemException {
      // Nothing more to be done about it.
    }
  }

  /// [make] is called when it's time to write, so a run of changes costs one.
  void write(String name, Object? Function() make) {
    _due[name] = make;
    _timer ??= Timer(const Duration(milliseconds: 500), flush);
  }

  void flush() {
    _timer?.cancel();
    _timer = null;
    final due = {..._due};
    _due.clear();
    for (final MapEntry(:key, :value) in due.entries) {
      final now = file('$key.json'), next = file('$key.new.json');
      try {
        next.writeAsStringSync(jsonEncode(value()), flush: true);
        if (now.existsSync()) now.renameSync(file('$key.old.json').path);
        next.renameSync(now.path);
      } on FileSystemException {
        // No room, most likely. It stays due, and goes with the next change.
        _due.putIfAbsent(key, () => value);
      }
    }
  }
}

/// What can be read of a list. One bad line costs that line, not the rest.
List<T> readable<T>(Object? all, T Function(dynamic) make, {void Function(Object)? bad}) {
  final out = <T>[];
  for (final x in all is List ? all : const []) {
    try {
      out.add(make(x));
    } catch (e) {
      bad?.call(e);
    }
  }
  return out;
}

/// A short name for a file that's always the same for the same thing.
String slug(String s) {
  var h = 0xcbf29ce484222325;
  for (final b in utf8.encode(s)) {
    h = (h ^ b) * 0x100000001b3;
  }
  return h.toUnsigned(63).toRadixString(36);
}
