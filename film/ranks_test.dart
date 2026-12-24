// Prints what each real search comes out as, for reading.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/match.dart';

import '../test/real.dart';

void main() => test('look', () {
  for (final (k, q) in searches) {
    final all = answers(k);
    stdout.writeln('\n== $q  (${all.length} of ${raw(k)})');
    for (final s in rank(q, all).take(7)) {
      stdout.writeln('  ${s.title} | ${s.artist} | ${s.seconds} | ${s.sources.map((x) => x.from.name).join('+')}');
    }
  }
});
