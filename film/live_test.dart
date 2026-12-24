// Asks the real places. Not part of the tests: it needs the net.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/links.dart';
import 'package:saltana/data/lyrics.dart';
import 'package:saltana/data/net.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/search.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/data/video.dart';

void main() => test('live', () async {
  final net = Net(), p = Places(net);
  void say(Object? o) => stdout.writeln('$o');
  Future<void> t(String n, Future<Object?> Function() f) async {
    final w = Stopwatch()..start();
    try {
      final r = await f();
      say('## $n ${w.elapsedMilliseconds}ms $r');
    } catch (e) {
      say('## $n FAIL $e');
    }
  }

  final vids = VideoPlace(net), lyr = LyricsPlace(net), imp = Importer(net, p);
  await Future.wait([
    for (final q in ['نور العين عمرو دياب', 'كايروكي', 'the weeknd blinding lights'])
      t(q, () async {
        final w = Stopwatch()..start();
        int? first;
        late Found f;
        await for (f in search(p, q)) {
          first ??= w.elapsedMilliseconds;
        }
        final s = f.songs.first;
        final v = await vids.find(s);
        final l = await lyr.find(s);
        return 'first $first, ${f.songs.length} songs, ${f.artists.take(2).map((a) => a.name)}, ${f.albums.length} albums\n   ${f.songs.take(4).map((s) => '${s.title}/${s.artist}/${s.sources.map((x) => x.from.name).join('+')}').join('\n   ')}\n   video ${v?.id} lyrics ${l?.lines.length} ${l?.synced}';
      }),
    t('given jazz', () async {
      final f = await search(p, 'jazz', given: true).last;
      final a = f.albums.first;
      final on = await p.songsOn(a);
      return '${f.songs.length} songs all keep ${f.songs.every((s) => s.keepable != null)}, ${f.albums.length} records; ${a.title}: ${on.length} ${on.first.title} ${on.first.seconds} ${on.first.keepable?.license} ${on.first.keepable?.url}';
    }),
    t('chart', () async => (await p.chart()).take(3).map((s) => '${s.title}/${s.artist}/${s.seconds}').toList()),
    t('audius given', () async => (await p.given()).length),
    t('spotify', () async {
      final b = await imp.bring(readLink('https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M')!);
      final x = await p.fill(b.songs.first);
      return '${b.name} ${b.songs.length} ${b.art}; ${x.title} ${x.art != null} ${x.isrc}';
    }),
    t('apple', () async {
      final b = await imp.bring(readLink('https://music.apple.com/eg/playlist/todays-hits/pl.f4d106fed2bd41149aaacabb233eb5eb')!);
      return '${b.name} ${b.songs.length} ${b.songs.first.id} ${b.songs.first.art}';
    }),
    t('yt list', () async {
      final b = await imp.bring(readLink('https://www.youtube.com/playlist?list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI')!);
      return '${b.name} ${b.songs.length} ${b.songs.first.title}/${b.songs.first.artist}';
    }),
    t('gone', () async => (await imp.bring(readLink('https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBMxx')!)).name),
    t('singer', () async {
      final a = (await p.artists('عمرو دياب')).first;
      return '${a.name} ${a.fans} top ${(await p.top(a.id)).take(3).map((s) => s.title)} records ${(await p.records(a)).length} like ${(await p.like(Song(id: 'x', title: 'تملى معاك', artist: 'Amr Diab', seconds: 271, sources: const []))).length}';
    }),
  ]);
}, timeout: const Timeout(Duration(minutes: 2)));
