import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/store.dart';

void main() {
  test('what could not be written is written the next time', () {
    final dir = Directory.systemTemp.createTempSync('saltana');
    final store = Store(dir);
    // Something in the way, the way a full phone would be.
    final wall = Directory('${dir.path}/library.new.json')..createSync();
    store.write('library', () => {'n': 1});
    store.flush();
    expect(store.read('library'), isNull);
    wall.deleteSync();
    store.write('queue', () => {'n': 2});
    store.flush();
    expect((store.read('library'), store.read('queue')).toString(), '({n: 1}, {n: 2})');
  });
}
