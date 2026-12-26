import 'dart:async';

import 'match.dart';
import 'net.dart';
import 'read.dart';
import 'singers.dart';
import 'song.dart';

typedef Clip = ({String id, String title, String channel, int seconds});

/// Finding which video is a song's own, from places that say so openly: the
/// singer's own channel, MusicBrainz and Wikidata, and YouTube itself when the
/// listener has a key.
class VideoPlace {
  VideoPlace(this.net, {this.key, this.singers});
  final Net net;
  /// For YouTube's own search, when there is one: the listener's, or the app's.
  final String? key;
  final Singers? singers;

  /// Looked for not long ago without luck, so nobody waits for that twice.
  final _none = <String, DateTime>{};

  /// The singer's own channels are believed first, then the others in turn.
  /// [not] are videos that turned out not to play.
  Future<Source?> find(Song s, {Set<String> not = const {}}) async {
    final last = _none[s.id];
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 30)) return null;
    var sure = true;
    Object? down;
    for (final way in [_byLabel, _byChannel, _byLabelNow, if (key != null) ...[_byUploads, _byKey]]) {
      try {
        if (await way(s, not).timeout(const Duration(seconds: 9)) case final id?) return _found(id);
      } catch (e) {
        // Too slow, or in a shape nobody expected: no answer either way.
        sure = false;
        if (e is NetTrouble && e.kind == Trouble.offline) down = e;
      }
    }
    if (down != null) throw down;
    if (sure) _none[s.id] = DateTime.now();
    return null;
  }

  /// Those of [all] that play as soon as they're tapped, more of them each
  /// time. What's been given stays where it is.
  Stream<List<Song>> whole(List<Song> all, {int most = 40}) async* {
    var out = const <Song>[], i = 0;
    final asked = <int, Future<(int, Song?)>>{};
    while (out.length < most && (i < all.length || asked.isNotEmpty)) {
      while (i < all.length && asked.length < 10) {
        final n = i++, s = all[n];
        asked[n] = s.whole != null || s.at(From.youtube) != null
            ? Future.value((n, s))
            : find(s).then((v) => (n, v == null ? null : s.having(v)), onError: (_) => (n, null));
      }
      final (n, s) = await Future.any(asked.values);
      unawaited(asked.remove(n));
      if (s != null) yield out = [...out, s];
    }
  }

  Source _found(String id) => Source(From.youtube, id, matched: DateTime.now().millisecondsSinceEpoch ~/ 86400000);

  /// Everyone who sings on [s], under the numbers Deezer has for them.
  Future<List<String>> _ids(String name) => _numbers[name] ??= _askIds(name)
    ..catchError((Object _) {
      _numbers.remove(name);
      return const <String>[];
    }).ignore();
  final _numbers = <String, Future<List<String>>>{};
  Future<List<String>> _askIds(String name) async {
    final j = await net.json(Uri.https('api.deezer.com', '/search/artist', {'q': name, 'limit': '8'}), headers: const {'Accept-Language': 'en'}) as Map;
    final hits = [
      for (final h in (j['data'] as List).cast<Map>())
        if (isArabic('${h['name']}') != isArabic(name) || sameArtist('${h['name']}', name)) h,
    ]..sort((a, b) => (b['nb_fan'] as int? ?? 0).compareTo(a['nb_fan'] as int? ?? 0));
    return [for (final h in hits.take(2)) '${h['id']}'];
  }

  Iterable<String> _who(Song s) => {...people(s.artist).take(3), for (final a in s.also) ...people(a.split('\t').last).take(1)}.take(5);

  Future<String?> _byChannel(Song s, Set<String> not) async {
    final table = singers;
    if (table == null) return null;
    final seen = <String>{};
    for (final who in _who(s)) {
      for (final id in await _ids(who)) {
        if (!seen.add(id)) continue;
        final k = await table.of(id);
        final named = bestVideo(s, [
          for (final (v, names) in k.videos)
            for (final n in names)
              if (!not.contains(v)) (id: v, title: n, channel: who, seconds: 0),
        ]);
        final all = [for (final l in await Future.wait([for (final c in k.channels.take(4)) clips(c)])) ...l];
        // The feeds hold what's really there today, so they go first.
        final best = bestVideo(s, [for (final c in all) if (!not.contains(c.id)) (id: c.id, title: c.title, channel: who, seconds: 0)]) ?? named;
        if (best != null) return best;
      }
    }
    return null;
  }

  /// A singer's older songs are mostly their label's to put up. The Arab ones
  /// are known, with what each is best known for. They come first: it's the
  /// record itself, where a singer's own channel may only have it from a
  /// concert, and nobody has to be asked.
  Future<String?> _byLabel(Song s, Set<String> not) async => _named(s, not, [
    for (final (v, names) in (await _labels()).videos)
      for (final n in names) (v, n),
  ]);

  /// The same from what the labels have put up since, for a song that's likely
  /// to be with one of them.
  Future<String?> _byLabelNow(Song s, Set<String> not) async => ![s.title, s.artist, ...s.also].any(isArabic) ? null : _named(s, not, [
    for (final l in await Future.wait([for (final c in (await _labels()).channels) clips(c)]))
      for (final c in l) (c.id, c.title),
  ]);

  Future<Known> _labels() async => await singers?.of('labels') ?? Singers.none;

  /// Nothing says whose song it is but the title, so it has to name them.
  String? _named(Song s, Set<String> not, List<(String, String)> all) {
    final who = {for (final n in _who(s)) ...[plain(n), bones(n)]}.where((n) => n.length > 2).toSet();
    return bestVideo(s, [
      for (final (id, t) in all)
        if (!not.contains(id) && (who.any(plain(t).contains) || who.any(bones(t).contains))) (id: id, title: t, channel: '', seconds: 0),
    ]);
  }

  /// What a channel is best known for, and its latest.
  Future<List<Clip>> clips(String channel) async {
    final rest = channel.substring(2);
    final both = await Future.wait([
      for (final list in ['UULP$rest', 'UULF$rest'])
        net
            .kept('https://www.youtube.com/feeds/videos.xml?playlist_id=$list', fresh: const Duration(hours: 6))
            .then<List<Clip>>(readClips, onError: (Object e) => e is NetTrouble && e.kind == Trouble.offline ? throw e : const <Clip>[]),
    ]);
    final seen = <String>{};
    return [for (final l in both) for (final c in l) if (seen.add(c.id)) c];
  }

  /// Everything the singer has put up, not only the latest: with a key a whole
  /// channel costs next to nothing to read, where one search costs a hundred
  /// times as much.
  Future<String?> _byUploads(Song s, Set<String> not) async {
    final table = singers;
    if (table == null) return null;
    for (final who in _who(s).take(2)) {
      final id = (await _ids(who)).firstOrNull;
      if (id == null) continue;
      for (final c in (await table.of(id)).channels.take(2)) {
        final best = bestVideo(s, [for (final v in await (_shelf[c] ??= _uploads(c))) if (!not.contains(v.id)) (id: v.id, title: v.title, channel: who, seconds: 0)]);
        if (best != null) return best;
      }
    }
    return null;
  }

  final _shelf = <String, Future<List<Clip>>>{};
  Future<List<Clip>> _uploads(String channel) async {
    final out = <Clip>[];
    String? page;
    try {
      do {
        final j = await net.json(
          Uri.https('www.googleapis.com', '/youtube/v3/playlistItems', {
            'part': 'snippet', 'maxResults': '50', 'playlistId': 'UU${channel.substring(2)}', 'key': key!, 'pageToken': ?page, //
          }),
        ) as Map;
        for (final i in (j['items'] as List).cast<Map>()) {
          final n = i['snippet'] as Map;
          out.add((id: '${(n['resourceId'] as Map)['videoId']}', title: unescape('${n['title']}'), channel: '${n['channelTitle']}', seconds: 0));
        }
        page = j['nextPageToken'] as String?;
      } while (page != null && out.length < 1000);
    } catch (_) {
      unawaited(_shelf.remove(channel));
      if (out.isEmpty) rethrow;
    }
    return out;
  }

  Future<String?> _byKey(Song s, Set<String> not) async {
    final j = await net.json(
      Uri.https('www.googleapis.com', '/youtube/v3/search', {
        'part': 'snippet', 'type': 'video', 'videoEmbeddable': 'true', 'videoCategoryId': '10', 'maxResults': '10', //
        'q': '${s.title} ${s.artist}', 'key': key!,
      }),
    ) as Map;
    final items = [for (final i in (j['items'] as List).cast<Map>()) (id: '${(i['id'] as Map)['videoId']}', s: i['snippet'] as Map)];
    if (items.isEmpty) return null;
    final d = await net.json(
      Uri.https('www.googleapis.com', '/youtube/v3/videos', {'part': 'contentDetails', 'id': [for (final i in items) i.id].join(','), 'key': key!}),
    ) as Map;
    final long = {for (final v in (d['items'] as List).cast<Map>()) v['id']: isoSeconds('${(v['contentDetails'] as Map)['duration']}')};
    return bestVideo(s, [for (final i in items) if (!not.contains(i.id)) (id: i.id, title: unescapeTitle('${i.s['title']}'), channel: unescapeTitle('${i.s['channelTitle']}'), seconds: long[i.id] ?? 0)]);
  }
}

List<Clip> readClips(String xml) {
  String? tag(String s, String t) => RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(s)?[1];
  return [
    for (final m in RegExp(r'<entry>(.*?)</entry>', dotAll: true).allMatches(xml))
      if (tag(m[1]!, 'yt:videoId') case final id?) (id: id, title: unescape(tag(m[1]!, 'title') ?? ''), channel: unescape(tag(tag(m[1]!, 'author') ?? '', 'name') ?? ''), seconds: 0),
  ];
}

String unescapeTitle(String s) => tidy(s.replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#39;', "'"));

int isoSeconds(String s) {
  final m = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?').firstMatch(s);
  int n(int i) => int.tryParse(m?[i] ?? '') ?? 0;
  return n(1) * 3600 + n(2) * 60 + n(3);
}

final _notIt = RegExp(
  r' (teaser|promo|trailer|behind the scenes|making of|reaction|recap|interview|shorts|coming soon|snippet|full album|vlog|episode|برومو|كواليس|اعلان|تيزر|قريبا|لقاء|حلقه|البوم) ',
);
final _record = RegExp(r' (audio|lyrics?|visuali[sz]er|كلمات|بالكلمات) ');
final _parts = RegExp(r'[|\-–—:()\[\]{}"“”«»/]| l ');
const _said = {
  'official', 'music', 'video', 'lyric', 'lyrics', 'audio', 'visualizer', 'visualiser', 'clip', 'hd', 'hq', '4k', 'mv', 'exclusive', 'new', 'song', 'full', 'version', 'album', 'the', 'with', 'by', 'from', 'remastered', //
  'كلمات', 'فيديو', 'كليب', 'الكليب', 'الرسمي', 'رسمي', 'حصري', 'حصريا', 'اغنيه', 'بالكلمات', 'النسخه', 'الاصليه', 'من', 'البوم',
};

/// Whether some part of [title] is [name] and nothing more, once the singer
/// and the words every video has are taken off.
bool _whole(String title, (String, String) name) {
  final n = nameOf(name.$1), singer = {for (final p in people(name.$2)) ...plain(p).split(' ')};
  String bare(String s) => [for (final w in plain(s).split(' ')) if (!_said.contains(w) && !RegExp(r'^(19|20)\d\d$').hasMatch(w)) w].join(' ');
  final want = bare(n.core);
  if (want.isEmpty) return plain(title).contains(n.letters);
  final frame = bones(want);
  bool same(String x) => x == want || x.isNotEmpty && frame.length > 2 && bones(x) == frame;
  for (final p in title.split(_parts)) {
    final x = bare(p);
    if (same(x) || same([for (final w in x.split(' ')) if (!singer.contains(w)) w].join(' '))) return true;
  }
  return false;
}

String? bestVideo(Song s, List<Clip> all) {
  final names = [(s.title, s.artist), for (final a in s.also) (a.split('\t').first, a.split('\t').last)];
  final mine = nameOf(s.title);
  String? best;
  var top = 1.6;
  for (final (i, v) in all.indexed) {
    final t = nameOf(v.title), whole = plain('${v.title} ${v.channel}'), frame = bones(whole);
    var score = -.01 * i;
    if (_notIt.hasMatch(' $whole ')) score -= 1.2;
    if (names.any((n) => _whole(v.title, n))) {
      score += 1.2;
    } else if (names.any((n) {
      // Part of a longer name says less, and one word of it hardly anything.
      final m = nameOf(n.$1);
      return m.letters.contains(' ') && (' $whole '.contains(' ${m.letters} ') || m.frame.length > 4 && frame.contains(m.frame));
    })) {
      score += .8;
    }
    if (names.any((n) => people(n.$2).any((p) => whole.contains(plain(p)) || bones(p).length > 2 && frame.contains(bones(p))))) score += 1;
    if (names.any((n) => sameArtist(n.$2, v.channel.replaceAll(RegExp(r'( - Topic|VEVO)$'), '')))) score += .5;
    if (s.seconds > 0 && v.seconds > 0) {
      final gap = (s.seconds - v.seconds).abs();
      score += gap <= 3 ? .6 : gap <= 20 ? .2 : gap > 90 ? -1 : -.2;
    }
    score -= .7 * t.takes.difference(mine.takes).length + .7 * mine.takes.difference(t.takes).length;
    // A singer's channel and singer agree whatever the title, so the title has
    // to say something for itself.
    if (score <= 1.6) continue;
    // Of two that are the song, the record itself before a filmed one: its
    // picture is the cover, and there's no talking before it starts.
    if (v.channel.endsWith(' - Topic')) {
      score += .5;
    } else if (_record.hasMatch(' $whole ')) {
      score += .3;
    }
    if (score > top) (best, top) = (v.id, score);
  }
  return best;
}
