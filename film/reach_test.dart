import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/singers.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/data/match.dart';
import 'package:saltana/data/video.dart';

/// How many well-known songs find their own video, asked for real.
void main() {
  test('reach', () async {
    HttpOverrides.global = null;
    final net = Net(), places = Places(net), table = Singers(() async => ByteData.sublistView(File('assets/singers.gz').readAsBytesSync()));
    final v = VideoPlace(net, singers: table);
    final chart = await places.chart();
    final typed = ['عمرو دياب تملي معاك', 'شيرين كلام عينيه', 'حماقي ما بلاش', 'كايروكي كان لك معايا', 'ويجز البخت', 'تامر حسني عيش بشوقك', 'انغام سيدي وصالك', 'محمد منير شبابيك', 'فيروز نسم علينا الهوى', 'ام كلثوم انت عمري', 'coldplay yellow', 'adele hello', 'the weeknd blinding lights', 'queen bohemian rhapsody', 'eminem lose yourself', 'ed sheeran shape of you', 'billie eilish birds of a feather', 'daft punk get lucky', 'arctic monkeys do i wanna know', 'sia unstoppable'];
    final songs = [for (final s in chart.take(40)) ('chart', s)];
    for (final t in typed) {
      final l = rank(t, await places.deezer(t, limit: 25));
      if (l.isNotEmpty) songs.add(('known', l.first));
    }
    final got = <String, (int, int)>{};
    var i = 0;
    Future<void> hand() async {
      while (i < songs.length) {
        final (k, s) = songs[i++];
        final w = Stopwatch()..start();
        Source? f;
        try { f = await v.find(s); } catch (e) { print('ERR $e'); }
        final n = got[k] ?? (0, 0);
        got[k] = (n.$1 + (f == null ? 0 : 1), n.$2 + 1);
        String t = '';
        if (f != null) { try { t = '${(await net.json(Uri.https('www.youtube.com', '/oembed', {'format': 'json', 'url': 'https://www.youtube.com/watch?v=${f.id}'})) as Map)['title']}'; } catch (e) { t = 'NOEMBED $e'; } }
        print('$k ${w.elapsedMilliseconds}ms ${f?.id ?? '-----------'} ${s.title} / ${s.artist}  =>  $t');
      }
    }
    await Future.wait([for (var h = 0; h < 4; h++) hand()]);
    print(got);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
