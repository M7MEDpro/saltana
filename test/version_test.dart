import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/newer.dart';
import 'package:saltana/version.dart';

void main() {
  test('the version is the same wherever it is written', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $version+'));
  });

  test('a later version is newer, and the same one is not', () {
    expect([isNewer('1.2.1', '1.2.0'), isNewer('1.10', '1.9.9'), isNewer('2', '1.9')], everyElement(isTrue));
    expect([isNewer('1.2.0', '1.2'), isNewer('1.1.9', '1.2.0'), isNewer('', '1.0')], everyElement(isFalse));
  });

  test('only the library goes into the backup', () {
    for (final f in ['backup', 'moving']) {
      final all = RegExp('path="([^"]*)"').allMatches(File('android/app/src/main/res/xml/$f.xml').readAsStringSync());
      expect({for (final m in all) m[1]}, {'saltana/library.json'});
    }
  });
}
