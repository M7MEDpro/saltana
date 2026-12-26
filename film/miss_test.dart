// Which well-known songs of a singer are found, and what each was taken for.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/singers.dart';
import 'package:saltana/data/video.dart';

void main() {
  test('miss', () async {
    HttpOverrides.global = null;
    final net = Net(), places = Places(net, country: 'EG');
    final singers = Singers(() async => ByteData.sublistView(File('assets/singers.gz').readAsBytesSync()));
    final video = VideoPlace(net, singers: singers);
    var all = 0, got = 0;
    await Future.wait([
      for (final who in Platform.environment['WHO']!.split(','))
        () async {
          final a = await places.singer(who);
          if (a == null) return print('$who: nobody');
          final top = (await places.top(a.id)).take(10).toList();
          final found = await Future.wait([for (final s in top) video.find(s).then((v) => v?.id, onError: (e) => 'ERR $e')]);
          final names = await Future.wait([
            for (final id in found)
              id == null || id.startsWith('ERR') ? Future.value('$id') : net.json(Uri.https('www.youtube.com', '/oembed', {'format': 'json', 'url': 'https://www.youtube.com/watch?v=$id'})).then((j) => '${(j as Map)['title']}', onError: (e) => 'NOT TO BE PLAYED $e'),
          ]);
          all += top.length;
          got += found.nonNulls.length;
          print('\n== $who: ${found.nonNulls.length}/${top.length}\n${[for (final (i, s) in top.indexed) '  ${s.title}  =>  ${names[i]}'].join('\n')}');
        }(),
    ]);
    print('\nTOTAL $got/$all');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
