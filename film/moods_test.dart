import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/core/words.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/singers.dart';
import 'package:saltana/data/video.dart';
import 'package:saltana/screens/moods.dart';

/// What's in each mood, and how much of it plays, asked for real.
void main() {
  HttpOverrides.global = null;
  final net = Net(), places = Places(net), table = Singers(() async => ByteData.sublistView(File('assets/singers.gz').readAsBytesSync()));
  final v = VideoPlace(net, singers: table);
  for (final m in moods.where((m) => !m.keyed)) {
    test(m.en, () async {
      HttpOverrides.global = null;
      final w = Stopwatch()..start();
      final all = m.kind != null ? await places.kind(m.kind!) : await places.mood(m.names(const Words(true)));
      var first = 0, n = 0, names = '';
      await for (final l in v.whole(all)) {
        if (l.length > 5 && first == 0) first = w.elapsedMilliseconds;
        n = l.length;
        names = l.take(6).map((s) => '${s.artist}/${s.title}').join(' | ');
      }
      print('${m.en}: $n of ${all.length} play, shown after ${first}ms, done by ${w.elapsedMilliseconds}ms: $names');
    });
  }
}
