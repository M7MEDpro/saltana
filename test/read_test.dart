import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/links.dart';
import 'package:saltana/data/lyrics.dart';
import 'package:saltana/data/read.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/data/video.dart';

void main() {
  group('lyrics', () {
    test('times, repeats, an offset and lines with nothing on them', () {
      final l = parseTimed('[ar:X]\n[offset:+500]\n[00:10.50]one\n[00:20.00][01:00.25]two\n[00:30]\n[00:40.123]<00:40.2>three');
      expect(l.lines.map((x) => (x.at.inMilliseconds, x.words)), [(10000, 'one'), (19500, 'two'), (29500, ''), (39623, 'three'), (59750, 'two')]);
      expect(l.at(Duration.zero), -1);
      expect(l.at(const Duration(seconds: 10)), 0);
      expect(l.at(const Duration(seconds: 25)), 1);
      expect(l.at(const Duration(hours: 1)), 4);
    });
    test('survive being saved', () {
      final l = Lyrics.read(parseTimed('[00:01.00]"a"\n[00:02.00]b').write());
      expect(l.lines.map((x) => x.words), ['"a"', 'b']);
      expect(l.synced, isTrue);
    });
    test('the timed ones for the right cut win', () {
      const s = Song(id: '1', title: 'تملى معاك', artist: 'عمرو دياب', seconds: 271);
      Map m(String t, String a, num d, {bool timed = true}) => {'trackName': t, 'artistName': a, 'duration': d, 'syncedLyrics': timed ? '[00:01.00]x' : null, 'plainLyrics': 'x'};
      final right = m('Tamally maak', 'عمرو دياب', 272);
      expect(bestLyrics(s, [m('Saaban alaya', 'عمرو دياب', 271), m('Tamally maak', 'عمرو دياب', 269, timed: false), right, m('Tamally Maak', 'Someone', 271)]), same(right));
      expect(bestLyrics(s, [m('Tamally maak', 'عمرو دياب', 400)]), isNull);
    });
    test('no words is an answer too', () {
      expect(readLyrics({'instrumental': true})!.silent, isTrue);
      expect(readLyrics({'plainLyrics': '  ', 'syncedLyrics': ''}), isNull);
    });
  });

  group('links', () {
    test('every shape people paste', () {
      (String, String, String)? r(String s) => switch (readLink(s)) { final l? => (l.from, l.type, l.id), _ => null };
      expect(r('https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M?si=abc'), ('spotify', 'playlist', '37i9dQZF1DXcBWIGoYBM5M'));
      expect(r('شوف دي https://open.spotify.com/intl-ar/track/3AJwUDP919kvQ9QcozQPxg حلوة'), ('spotify', 'track', '3AJwUDP919kvQ9QcozQPxg'));
      expect(r('spotify:playlist:37i9dQZF1DXcBWIGoYBM5M'), ('spotify', 'playlist', '37i9dQZF1DXcBWIGoYBM5M'));
      expect(r('open.spotify.com/album/4yP0hdKOZPNshxUOjY0cZj'), ('spotify', 'album', '4yP0hdKOZPNshxUOjY0cZj'));
      expect(r('https://www.deezer.com/en/playlist/3155776842'), ('deezer', 'playlist', '3155776842'));
      expect(r('https://music.apple.com/eg/playlist/todays-hits/pl.f4d1'), ('apple', 'playlist', 'pl.f4d1'));
      expect(r('https://music.apple.com/eg/album/x/123?i=456'), ('apple', 'track', '456'));
      expect(r('https://youtu.be/9qnqYL0eNNI?si=x'), ('youtube', 'video', '9qnqYL0eNNI'));
      expect(r('https://m.youtube.com/watch?v=9qnqYL0eNNI&list=RD9qn'), ('youtube', 'video', '9qnqYL0eNNI'));
      expect(r('https://www.youtube.com/playlist?list=PLabc'), ('youtube', 'playlist', 'PLabc'));
      expect(r('https://spotify.link/abcdef')?.$1, 'short');
      expect(r('https://open.spotify.com/artist/4gzpq5DPGxSnKTe4SA8HAU'), ('spotify', 'artist', '4gzpq5DPGxSnKTe4SA8HAU'));
      expect(r('https://www.deezer.com/artist/1314'), ('deezer', 'artist', '1314'));
      expect(r('https://soundcloud.com/forss/flickermood')?.$1, 'page');
      expect(r('https://play.anghami.com/song/1038497')?.$1, 'page');
    });
    test('anything else is just words', () {
      for (final s in ['', 'عمرو دياب', 'https://open.spotify.com/', 'https://open.spotify.com/playlist/../../x', 'http://[', 'spotify:x']) {
        expect(readLink(s), isNull, reason: s);
      }
    });
    test('any page that says what song it is about', () {
      String page(String title, {String about = '', String type = 'music.song', String head = ''}) =>
          '<title>$head</title><meta property="og:title" content="$title"/><meta content="$about" property="og:description"><meta property="og:type" content="$type">';
      (String, String)? r(String p, String host) => switch (readPage(p, 'https://$host/x')) { final s? => (s.title, s.artist), _ => null };
      expect(r(page('Flickermood', head: 'Stream Flickermood by Forss | Listen online for free on SoundCloud'), 'soundcloud.com'), ('Flickermood', 'Forss'));
      expect(r(page('Blue Moon', about: 'The Marcels · song · 1961'), 'play.anghami.com'), ('Blue Moon', 'The Marcels'));
      expect(r(page('Coldplay – Yellow'), 'genius.com'), ('Yellow', 'Coldplay'));
      expect(r(page('Loser - Tame Impala: Song Lyrics, Music Videos &amp; Concerts'), 'www.shazam.com'), ('Loser', 'Tame Impala'));
      expect(r(page('Some shop', type: 'website'), 'example.com'), isNull);
    });
    test('a real playlist page', () {
      final b = readSpotify(jsonDecode(File('test/real/spotify.json').readAsStringSync()) as Map);
      expect(b.name, 'Today’s Top Hits');
      expect(b.songs.length, 6);
      expect((b.songs.first.title, b.songs.first.artist, b.songs.first.seconds), ('Stop The Wedding!', 'Ashe', 199));
      expect(b.songs.first.id, startsWith('spotify:'));
    });
    test('a list from a note', () {
      final l = readList('1. تملي معاك - عمرو دياب\n2) Yellow – Coldplay\n\n- يونس\n* Yellow - Coldplay\nhttps://x.y');
      expect(l.map((s) => (s.title, s.artist)), [('تملي معاك', 'عمرو دياب'), ('Yellow', 'Coldplay'), ('يونس', '')]);
    });
    test('who sings in a video', () {
      (String, String) v(String t, String c) {
        final s = readVideo('x', t, c);
        return (s.title, s.artist);
      }

      expect(v('Coldplay - Yellow (Official Video)', 'Coldplay'), ('Yellow', 'Coldplay'));
      expect(v('Yellow', 'Coldplay - Topic'), ('Yellow', 'Coldplay'));
      expect(v('BELLAKEO (Video Oficial) - Peso Pluma, Anitta', 'Peso Pluma').$2, 'Peso Pluma, Anitta');
    });
  });

  test('the right video among ten', () {
    const s = Song(id: '1', title: 'تملى معاك', artist: 'عمرو دياب', seconds: 271, also: ['Tamly Maak\tAmr Diab']);
    String? pick(List<(String, String, String, int)> l) => bestVideo(s, [for (final v in l) (id: v.$1, title: v.$2, channel: v.$3, seconds: v.$4)]);
    expect(
      pick([('a', 'Amr Diab - Tamally Maak (Live)', 'Fan', 300), ('b', 'تملى معاك - كاريوكي', 'Karaoke', 271), ('c', 'Amr Diab - Tamally Maak عمرو دياب - تملى معاك', 'Amr Diab', 273)]),
      'c',
    );
    expect(pick([('a', 'Cooking show', 'Chef', 271)]), isNull);
    expect(isoSeconds('PT4M31S'), 271);
    expect(isoSeconds('PT1H2S'), 3602);
  });

  test('songs survive being saved', () {
    const s = Song(id: 'a', title: 'b', artist: 'c', seconds: 3, also: ['x\ty'], sources: [Source(From.audius, '1', url: 'u', full: true, keep: true, by: 'z', matched: 4)]);
    expect(jsonEncode(Song.of(jsonDecode(jsonEncode(s.toJson())) as Map).toJson()), jsonEncode(s.toJson()));
  });

  test('a record without an open licence is left where it is', () {
    expect(archiveSongs('x', {'metadata': {'title': 't'}, 'files': [{'name': 'a.mp3', 'format': 'VBR MP3'}]}), isEmpty);
  });
}
