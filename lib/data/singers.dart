import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

typedef Known = ({List<String> channels, List<(String, List<String>)> videos});

/// Which channels are a singer's own, and which video is which of their songs,
/// by the number Deezer has for them. It's Wikidata's, which gives it to
/// everybody, and it's kept in the app so that nobody has to be asked.
class Singers {
  Singers(Future<ByteData> Function() load) : _load = load;
  final Future<ByteData> Function() _load;
  late final Future<String> _all = () async {
    final b = await _load();
    final packed = Uint8List.fromList(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
    return _open(packed);
  }();

  /// Out here on its own, or it would try to take the whole class along.
  static Future<String> _open(Uint8List packed) => Isolate.run(() => utf8.decode(gzip.decode(packed)));

  static const none = (channels: <String>[], videos: <(String, List<String>)>[]);

  Future<Known> of(Object id) async {
    final all = await _all, at = all.indexOf('\n$id\t');
    return at < 0 ? none : read(all.substring(at + 1, all.indexOf('\n', at + 1)));
  }

  static Known read(String line) {
    final p = line.split('\t');
    return (
      channels: [for (final c in p[1].split(',')) if (c.isNotEmpty) 'UC$c'],
      videos: [for (final v in p[2].split('|')) if (v.length > 11) (v.substring(0, 11), v.substring(11).split(';'))],
    );
  }
}
