import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/core/words.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/singers.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/data/video.dart';
import 'package:saltana/screens/moods.dart';

/// Fills assets/moods.gz: what each mood holds in a new copy of the app. A few
/// at a time with --name, and what's there already stays.
void main() {
  final file = File('assets/moods.gz'), kept = <String, Object?>{if (file.existsSync()) ...jsonDecode(utf8.decode(gzip.decode(file.readAsBytesSync()))) as Map<String, Object?>};
  HttpOverrides.global = null;
  final net = Net(), places = Places(net), table = Singers(() async => ByteData.sublistView(File('assets/singers.gz').readAsBytesSync()));
  for (final m in moods.where((m) => !m.keyed && m.kind == null)) {
    for (final arabic in [true, if (m.askedEn != null) false]) {
      final name = '${m.en}_${arabic ? 'ar' : 'en'}';
      test(name, () async {
        HttpOverrides.global = null;
        final w = Stopwatch()..start(), found = <String, Song>{};
        final all = await places.mood(m.names(Words(arabic)));
        // Twice, as a slow answer the first time counts as none.
        for (var n = 0; n < 2 && found.length < 40; n++) {
          await for (final l in VideoPlace(net, singers: table).whole([for (final s in all) if (!found.containsKey(s.id)) s], most: 40 - found.length)) {
            found[l.last.id] = l.last;
          }
        }
        final songs = [for (final s in all) ?found[s.id]];
        expect(songs.length, greaterThan(3));
        kept[name] = [for (final s in songs) {...s.toJson(), 'sources': [for (final x in s.sources) {...x.toJson()}..remove('url')]}];
        file.writeAsBytesSync(gzip.encode(utf8.encode(jsonEncode(kept))));
        print('$name: ${songs.length} of ${all.length}, ${w.elapsedMilliseconds}ms: ${songs.take(8).map((s) => '${s.artist}/${s.title}').join(' | ')}');
      }, timeout: const Timeout(Duration(seconds: 70)));
    }
  }
}
