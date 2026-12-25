// What follows a song, asked of the real places. Needs the net.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/search.dart';
import 'package:saltana/data/singers.dart';
import 'package:saltana/player/player.dart';

import 'package:saltana/data/downloads.dart';
import '../test/fakes.dart';

void main() {
  for (final (q, taste) in [
    ('the weeknd blinding lights', <String>[]),
    ('the weeknd blinding lights', ['dua lipa levitating', 'dua lipa new rules']),
    ('ويجز البخت', <String>[]),
    ('عمرو دياب نور العين', ['حماقي', 'تامر حسني']),
  ]) {
    test('$q $taste', timeout: const Timeout(Duration(seconds: 50)), () async {
      final w = World(), c = ProviderContainer(overrides: [
        for (final (i, o) in w.overrides.indexed) if (i != 1 && i != 3) o,
        netProvider.overrideWithValue(Net()),
        singersProvider.overrideWithValue(Singers(() async => ByteData.sublistView(File('assets/singers.gz').readAsBytesSync()))),
      ]);
      c.listen(playerProvider, (_, _) {});
      final places = c.read(placesProvider), lib = c.read(libraryProvider.notifier);
      for (final t in taste) {
        for (final s in (await search(places, t).last).songs.take(2)) {
          lib.like(s);
        }
      }
      final s = (await search(places, q).last).songs.first, t = Stopwatch()..start();
      final p = c.read(playerProvider.notifier);
      await p.play([s]);
      final ready = t.elapsedMilliseconds;
      int? first;
      var last = 0, still = 0;
      while (t.elapsed < const Duration(seconds: 28) && still < 40) {
        await Future.delayed(const Duration(milliseconds: 200));
        final n = c.read(playerProvider).queue.length;
        if (n > 1) first ??= t.elapsedMilliseconds;
        still = n == last && n > 1 ? still + 1 : 0;
        last = n;
      }
      final now = c.read(playerProvider);
      stdout.writeln('## $q | likes $taste\n   ${now.stage.name} ${now.how?.name} in $ready ms, next found by $first ms\n   ${now.queue.map((s) => '${s.title} / ${s.artist}').join('\n   ')}');
      c.dispose();
    });
  }
}
