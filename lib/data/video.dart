import 'match.dart';
import 'net.dart';
import 'song.dart';

/// Finding which video is a song's own, from places that say so openly:
/// MusicBrainz and Wikidata, and YouTube itself when the listener has a key.
class VideoPlace {
  VideoPlace(this.net, {this.key});
  final Net net;
  final String? key;
  static DateTime _last = DateTime(2000);

  Future<Source?> find(Song s) async {
    for (final way in [_byNumber, _byName, if (key != null) _byKey]) {
      try {
        final id = await way(s);
        if (id != null) return Source(From.youtube, id, matched: DateTime.now().millisecondsSinceEpoch ~/ 86400000);
      } on NetTrouble catch (e) {
        if (e.kind == Trouble.offline) rethrow;
      } catch (_) {
        // An answer in a shape nobody expected is no answer.
      }
    }
    return null;
  }

  /// A video that's there and may be played outside YouTube. It says 401 when
  /// the owner doesn't want that.
  Future<bool> _good(String id, Song s) async {
    final j = await net.json(
      Uri.https('www.youtube.com', '/oembed', {'format': 'json', 'url': 'https://www.youtube.com/watch?v=$id'}),
    ) as Map;
    final t = plain('${j['title']}'), n = nameOf(s.title);
    return (n.takes.contains('live') || !nameOf('${j['title']}').takes.contains('live')) &&
        ([n.letters, for (final a in s.also) nameOf(a.split('\t').first).letters].any(t.contains) || bones(t).contains(n.frame));
  }

  Future<String?> _byNumber(Song s) async {
    if (s.isrc == null) return null;
    // One question a second is what they ask of everybody.
    final wait = const Duration(milliseconds: 1100) - DateTime.now().difference(_last);
    if (!wait.isNegative) await Future<void>.delayed(wait);
    _last = DateTime.now();
    final j = await net.json(Uri.https('musicbrainz.org', '/ws/2/isrc/${s.isrc}', {'inc': 'url-rels', 'fmt': 'json'}), wait: const Duration(seconds: 5)) as Map;
    for (final r in (j['recordings'] as List? ?? const []).cast<Map>()) {
      for (final l in (r['relations'] as List? ?? const []).cast<Map>()) {
        final id = Uri.tryParse('${(l['url'] as Map?)?['resource']}');
        final v = id != null && id.host.endsWith('youtube.com') ? id.queryParameters['v'] : null;
        if (v != null && await _good(v, s)) return v;
      }
    }
    return null;
  }

  Future<String?> _byName(Song s) async {
    if (nameOf(s.title).takes.isNotEmpty) return null;
    final latin = [(s.title, s.artist), for (final a in s.also) (a.split('\t').first, a.split('\t').last)].where((n) => !isArabic('${n.$1}${n.$2}')).firstOrNull;
    if (latin == null) return null;
    final who = people(latin.$2).first;
    final j = await net.json(
      Uri.https('www.wikidata.org', '/w/api.php', {
        'action': 'query', 'format': 'json', 'generator': 'search', 'gsrlimit': '4', 'prop': 'entityterms', 'wbetlanguage': 'en', //
        'gsrsearch': '${nameOf(latin.$1).core} $who haswbstatement:P1651',
      }),
      wait: const Duration(seconds: 5),
    ) as Map;
    final pages = [...?((j['query'] as Map?)?['pages'] as Map?)?.values.cast<Map>()]..sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
    for (final p in pages) {
      final terms = p['entityterms'] as Map?;
      if (plain('${(terms?['label'] as List?)?.firstOrNull}') != nameOf(latin.$1).letters) continue;
      if (!plain('${(terms?['description'] as List?)?.firstOrNull}').contains(plain(who))) continue;
      final c = await net.json(Uri.https('www.wikidata.org', '/w/api.php', {'action': 'wbgetclaims', 'format': 'json', 'property': 'P1651', 'entity': '${p['title']}'}), wait: const Duration(seconds: 5)) as Map;
      for (final v in (((c['claims'] as Map)['P1651'] as List?) ?? const []).cast<Map>()) {
        final id = '${((v['mainsnak'] as Map)['datavalue'] as Map?)?['value']}';
        if (await _good(id, s)) return id;
      }
    }
    return null;
  }

  Future<String?> _byKey(Song s) async {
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
    return bestVideo(s, [for (final i in items) (id: i.id, title: unescapeTitle('${i.s['title']}'), channel: unescapeTitle('${i.s['channelTitle']}'), seconds: long[i.id] ?? 0)]);
  }
}

String unescapeTitle(String s) => tidy(s.replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#39;', "'"));

int isoSeconds(String s) {
  final m = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?').firstMatch(s);
  int n(int i) => int.tryParse(m?[i] ?? '') ?? 0;
  return n(1) * 3600 + n(2) * 60 + n(3);
}

String? bestVideo(Song s, List<({String id, String title, String channel, int seconds})> all) {
  final names = [(s.title, s.artist), for (final a in s.also) (a.split('\t').first, a.split('\t').last)];
  final mine = nameOf(s.title);
  String? best;
  var top = 1.6;
  for (final (i, v) in all.indexed) {
    final t = nameOf(v.title), whole = plain('${v.title} ${v.channel}'), frame = bones(whole);
    var score = -.05 * i;
    if (names.any((n) => whole.contains(nameOf(n.$1).letters) || nameOf(n.$1).frame.length > 2 && frame.contains(nameOf(n.$1).frame))) score += 1;
    if (names.any((n) => people(n.$2).any((p) => whole.contains(plain(p)) || bones(p).length > 2 && frame.contains(bones(p))))) score += 1;
    if (names.any((n) => sameArtist(n.$2, v.channel.replaceAll(RegExp(r'( - Topic|VEVO)$'), '')))) score += .5;
    if (s.seconds > 0 && v.seconds > 0) {
      final gap = (s.seconds - v.seconds).abs();
      score += gap <= 3 ? .6 : gap <= 20 ? .2 : gap > 90 ? -1 : -.2;
    }
    score -= .7 * t.takes.difference(mine.takes).length + .7 * mine.takes.difference(t.takes).length;
    if (score > top) (best, top) = (v.id, score);
  }
  return best;
}
