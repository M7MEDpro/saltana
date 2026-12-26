import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saltana/data/net.dart';

void main() {
  http.Response say(Object o) => http.Response(jsonEncode(o), 200);

  test('Deezer is never asked more often than it allows, and all get an answer', () {
    fakeAsync((time) {
      final asked = <Duration>[];
      final net = Net(MockClient((_) async {
        asked.add(time.elapsed);
        return say({'data': 1});
      }), () => DateTime(2026).add(time.elapsed));
      var got = 0;
      for (var i = 0; i < 120; i++) {
        net.json(Uri.https('api.deezer.com', '/$i')).then((_) => got++);
      }
      time.elapse(const Duration(seconds: 1));
      expect(asked.length, lessThanOrEqualTo(45));
      time.elapse(const Duration(seconds: 20));
      expect(got, 120);
    });
  });

  test('told it is too often, it asks once more a little later', () {
    fakeAsync((time) {
      var n = 0;
      final net = Net(MockClient((_) async => say(n++ == 0 ? {'error': {'code': 4}} : {'data': 'yes'})));
      Object? got;
      net.json(Uri.https('api.deezer.com', '/x')).then((j) => got = j);
      time.elapse(const Duration(seconds: 3));
      expect(n, 2);
      expect(got, {'data': 'yes'});
    });
  });
}
