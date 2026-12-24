import 'dart:convert';

import 'match.dart';
import 'net.dart';
import 'song.dart';

class Line {
  const Line(this.at, this.words);
  final Duration at;
  final String words;
}

class Lyrics {
  const Lyrics(this.lines, {this.synced = false, this.silent = false});
  final List<Line> lines;
  final bool synced;

  /// There are no words to this one.
  final bool silent;

  /// Which line is being sung at [t], or -1 before the first.
  int at(Duration t) {
    var lo = 0, hi = lines.length;
    while (lo < hi) {
      final m = (lo + hi) >> 1;
      lines[m].at <= t ? lo = m + 1 : hi = m;
    }
    return lo - 1;
  }

  String write() => jsonEncode({
    'synced': synced,
    'silent': silent,
    'lines': [for (final l in lines) [l.at.inMilliseconds, l.words]],
  });
  factory Lyrics.read(String s) {
    final j = jsonDecode(s) as Map;
    return Lyrics(
      [for (final l in j['lines'] as List) Line(Duration(milliseconds: (l as List)[0] as int), l[1] as String)],
      synced: j['synced'] == true,
      silent: j['silent'] == true,
    );
  }
}

final _stamp = RegExp(r'\[(\d+):(\d{1,2})(?:[.:](\d{1,3}))?\]');

/// Reads the timed kind, where a line may be sung more than once and so
/// carries more than one time.
Lyrics parseTimed(String s) {
  final offset = int.tryParse(RegExp(r'\[offset:\s*([+-]?\d+)\]', caseSensitive: false).firstMatch(s)?[1] ?? '') ?? 0;
  final out = <Line>[];
  for (final raw in const LineSplitter().convert(s)) {
    final stamps = _stamp.allMatches(raw).toList();
    if (stamps.isEmpty) continue;
    final words = tidy(raw.substring(stamps.last.end).replaceAll(RegExp(r'<\d+:\d+(?:\.\d+)?>'), ''));
    for (final m in stamps) {
      final f = (m[3] ?? '0').padRight(3, '0');
      final ms = int.parse(m[1]!) * 60000 + int.parse(m[2]!) * 1000 + int.parse(f) - offset;
      out.add(Line(Duration(milliseconds: ms < 0 ? 0 : ms), words));
    }
  }
  final at = {for (final (i, l) in out.indexed) l: i};
  out.sort((a, b) => a.at != b.at ? a.at.compareTo(b.at) : at[a]!.compareTo(at[b]!));
  return Lyrics(out, synced: true);
}

Lyrics? readLyrics(Map j) {
  if (j['instrumental'] == true) return const Lyrics([], silent: true);
  final timed = j['syncedLyrics'] as String?, words = j['plainLyrics'] as String?;
  if (timed != null && timed.trim().isNotEmpty) {
    final l = parseTimed(timed);
    if (l.lines.any((x) => x.words.isNotEmpty)) return l;
  }
  if (words == null || words.trim().isEmpty) return null;
  return Lyrics([for (final w in const LineSplitter().convert(words.trim())) Line(Duration.zero, tidy(w))]);
}

/// Picks whichever answer is this song, timed before not.
Map? bestLyrics(Song s, Iterable<Map> all) {
  Map? best;
  var top = 0.0;
  final names = [(s.title, s.artist), for (final a in s.also) (a.split('\t').first, a.split('\t').last)];
  for (final m in all) {
    final secs = (m['duration'] as num?)?.round() ?? 0;
    final gap = s.seconds == 0 || secs == 0 ? 3 : (secs - s.seconds).abs();
    if (gap > 12) continue;
    final t = nameOf('${m['trackName'] ?? m['name']}'), a = '${m['artistName']}';
    final title = names.map((n) => alike(nameOf(n.$1).frame, t.frame)).reduce((x, y) => x > y ? x : y);
    if (title < .7 || !names.any((n) => sameArtist(n.$2, a))) continue;
    final timed = (m['syncedLyrics'] as String?)?.isNotEmpty ?? false;
    // Times made for another cut of the song run ahead or behind.
    final score = title * 2 - gap * .15 + (timed && gap <= 4 ? 2 : 0) + (m['instrumental'] == true ? -.5 : 0);
    if (best == null || score > top) (best, top) = (m, score);
  }
  return best;
}

class LyricsPlace {
  const LyricsPlace(this.net);
  final Net net;
  static const _host = 'lrclib.net';

  /// Null when nobody has written them down. Throws when it couldn't ask.
  Future<Lyrics?> find(Song s) async {
    final names = [(s.title, s.artist), for (final a in s.also) (a.split('\t').first, a.split('\t').last)];
    if (s.seconds > 0) {
      for (final (t, a) in names.take(2)) {
        try {
          final j = await net.json(
            Uri.https(_host, '/api/get', {'track_name': nameOf(t).core, 'artist_name': people(a).first, 'duration': '${s.seconds}'}),
          ) as Map;
          if (readLyrics(j) case final l? when l.synced || l.silent) return l;
        } on NetTrouble catch (e) {
          if (e.kind == Trouble.offline) rethrow;
        }
      }
    }
    Map? best;
    for (final (t, a) in names.take(3)) {
      final j = await net.json(
        Uri.https(_host, '/api/search', {'q': '${nameOf(t).core} ${people(a).first}'}),
        wait: const Duration(seconds: 25),
      ) as List;
      best = bestLyrics(s, [?best, ...j.cast<Map>()]);
      if ((best?['syncedLyrics'] as String?)?.isNotEmpty ?? false) break;
    }
    return best == null ? null : readLyrics(best);
  }
}
