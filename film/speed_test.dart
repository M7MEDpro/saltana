import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/match.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/song.dart';

import '../test/real.dart';

void main() {
  test('how long an answer takes to put together', () {
    for (final q in ['adele', 'lofi', 'cairokee', 'mounir', 'yellow', 'bohemian']) {
      final parts = [deezer(q), itunes(q), audius(q)];
      for (var i = 0; i < 2; i++) {
        final t = Stopwatch()..start();
        var all = <Song>[];
        for (final p in parts) {
          all = gather(all, p);
        }
        final a = t.elapsedMilliseconds;
        all = [for (final s in all) if (!lifted(s, all)) s];
        final b = t.elapsedMilliseconds;
        rank(q, all);
        debugPrint('$q ${all.length}: gather $a, lifted ${b - a}, rank ${t.elapsedMilliseconds - b}');
      }
    }
  });
}
