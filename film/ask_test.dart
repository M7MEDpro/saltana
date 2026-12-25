import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/links.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/search.dart';

/// What real searches and links come out as, for reading.
void main() => test('ask', () async {
  HttpOverrides.global = null;
  final p = Places(Net());
  final asked = ['حماقي ما بلاش', 'فيروز نسم علينا الهوى', 'ام كلثوم انت عمري', 'tamally ma3ak', 'amr diab', 'Today\'s Top Hits', 'اغاني حزينه', 'مهرجانات 2026', 'hits masr', 'وسع وسع', 'wegz', 'yellow'];
  Future<String> one(String q) async {
    final w = Stopwatch()..start();
    var first = 0;
    late Found f;
    await for (final x in search(p, q)) {
      f = x;
      if (first == 0 && x.songs.isNotEmpty) first = w.elapsedMilliseconds;
    }
    return '== $q (first ${first}ms, all ${w.elapsedMilliseconds}ms)\n   songs: ${f.songs.take(4).map((s) => '${s.title} / ${s.artist}').join(' | ')}\n   singer: ${f.artists.take(2).map((a) => a.name).join(' | ')}\n   lists: ${f.lists.take(4).map((l) => '${l.title} (${l.count})').join(' | ')}';
  }
  for (var i = 0; i < asked.length; i += 3) {
    stdout.writeln((await Future.wait(asked.skip(i).take(3).map(one))).join('\n'));
  }
  final im = Importer(Net(), p);
  for (final u in ['https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M', 'https://open.spotify.com/artist/4gzpq5DPGxSnKTe4SA8HAU', 'https://www.deezer.com/artist/1314', 'https://soundcloud.com/forss/flickermood', 'https://play.anghami.com/song/1038497', 'https://music.youtube.com/watch?v=yKNxeF4KMsY', 'https://genius.com/Coldplay-yellow-lyrics', 'https://music.apple.com/eg/artist/coldplay/471744']) {
    final l = readLink(u);
    final r = l == null ? 'not a link' : await im.bring(l).then((b) => '${b.name}: ${b.songs.length} songs, ${b.songs.take(2).map((s) => '${s.title} / ${s.artist}').join(' | ')}', onError: (Object e) => 'ERR $e');
    stdout.writeln('$u\n   $r');
  }
}, timeout: const Timeout(Duration(minutes: 2)));
