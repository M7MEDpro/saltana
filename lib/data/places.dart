import 'dart:math';

import 'match.dart';
import 'net.dart';
import 'read.dart';
import 'song.dart';

/// Every place songs are looked for. Each answers on its own and may fail on
/// its own without the others noticing.
class Places {
  Places(this.net, {this.country = 'EG'});
  final Net net;
  final String country;

  static const _deezer = 'api.deezer.com';
  static List<Map> _data(dynamic j) => ((j as Map)['data'] as List? ?? const []).cast<Map>();

  /// Deezer names singers in the language it's asked in, so it's asked in both:
  /// one name to show, the other to be found by.
  Future<List<Song>> _twice(Uri u, {bool arabic = false}) async {
    final both = await Future.wait([
      net.json(u, headers: {'Accept-Language': arabic ? 'ar' : 'en'}),
      net.json(u, headers: {'Accept-Language': arabic ? 'en' : 'ar'}).then<dynamic>((j) => j, onError: (_) => {'data': const []}),
    ]);
    final names = {for (final t in _data(both[1])) t['id']: (t['artist'] as Map?)?['name'] as String?};
    return [for (final t in _data(both[0])) ?deezerSong(t, otherArtist: names[t['id']])];
  }

  Future<List<Song>> deezer(String q, {int limit = 40}) =>
      _twice(Uri.https(_deezer, '/search', {'q': q, 'limit': '$limit'}), arabic: isArabic(q));

  Future<List<Song>> itunes(String q) async {
    final j = await net.json(
      Uri.https('itunes.apple.com', '/search', {'media': 'music', 'entity': 'song', 'limit': '30', 'country': country, 'term': q}),
    ) as Map;
    return [for (final (i, t) in ((j['results'] as List?) ?? const []).indexed) ?itunesSong(t as Map, i)];
  }

  Future<List<Song>> audius(String q) async => [
    for (final t in _data(
      await net.json(Uri.https('api.audius.co', '/v1/tracks/search', {'query': q, 'limit': '20', 'app_name': 'Saltana'})),
    ))
      ?audiusSong(t),
  ];

  /// Songs their makers give away. The door is narrow, a few searches a day,
  /// so it's only knocked on when somebody asks for what can be saved.
  Future<List<Song>> jamendo(String q) async {
    final j = await net.json(
      Uri.https('api.openverse.org', '/v1/audio/', {'q': q, 'category': 'music', 'source': 'jamendo', 'page_size': '20'}),
      fresh: const Duration(days: 1),
    ) as Map;
    return [for (final t in (j['results'] as List?) ?? const []) ?jamendoSong(t as Map)];
  }

  Future<List<Album>> archive(String q) async {
    final w = plain(q);
    if (w.isEmpty) return const [];
    final j = await net.json(
      Uri.https('archive.org', '/advancedsearch.php', {
        'q': 'mediatype:audio AND collection:netlabels AND licenseurl:*creativecommons* AND (title:($w) OR subject:($w) OR creator:($w))',
        'fl[]': ['identifier', 'title', 'creator', 'licenseurl'],
        'sort[]': 'downloads desc',
        'rows': '12',
        'output': 'json',
      }),
    ) as Map;
    return [for (final d in ((j['response'] as Map?)?['docs'] as List?) ?? const []) ?archiveAlbum(d as Map)];
  }

  Future<List<Artist>> artists(String q) async {
    final all = [
      for (final a in _data(
        await net.json(
          Uri.https(_deezer, '/search/artist', {'q': q, 'limit': '12'}),
          headers: {'Accept-Language': isArabic(q) ? 'ar' : 'en'},
        ),
      ))
        Artist('${a['id']}', tidy(a['name'] as String), a['picture_big'] as String?, fans: a['nb_fan'] as int? ?? 0),
    ];
    // People misspell singers and then upload under the misspelling. The one
    // with the crowd is the one meant.
    final f = bones(q), p = plain(q);
    double near(Artist a) =>
        (plain(a.name) == p || bones(a.name) == f ? 2.0 : alike(bones(a.name), f)) + log(a.fans + 1) / 7;
    return all..sort((a, b) => near(b).compareTo(near(a)));
  }

  Future<List<Album>> albums(String q) async => [
    for (final a in _data(await net.json(Uri.https(_deezer, '/search/album', {'q': q, 'limit': '15'}), headers: {'Accept-Language': isArabic(q) ? 'ar' : 'en'})))
      Album('deezer:${a['id']}', tidy(a['title'] as String), tidy((a['artist'] as Map)['name'] as String), a['cover_big'] as String?),
  ];

  Future<List<Song>> top(String artist) async => gather(const [], await _twice(Uri.https(_deezer, '/artist/$artist/top', {'limit': '50'})));

  Future<List<Album>> records(Artist by) async {
    final seen = <String>{};
    return [
      for (final a in _data(await net.json(Uri.https(_deezer, '/artist/${by.id}/albums', {'limit': '60'}))))
        if (seen.add(plain(a['title'] as String)))
          Album('deezer:${a['id']}', tidy(a['title'] as String), by.name, a['cover_big'] as String?, year: (a['release_date'] as String?)?.split('-').first),
    ];
  }

  Future<List<Song>> songsOn(Album a) async {
    final id = a.id.substring(a.id.indexOf(':') + 1);
    if (a.id.startsWith('archive:')) return archiveSongs(id, await net.json(Uri.https('archive.org', '/metadata/$id')) as Map);
    final all = await _twice(Uri.https(_deezer, '/album/$id/tracks', {'limit': '100'}));
    return [for (final s in all) s.copy(album: a.title, art: s.art ?? a.art)];
  }

  /// Songs that go with this one, by the people who make that sort of music.
  Future<List<Song>> like(Song s) async {
    final who = await artists(people(s.artist).first);
    if (who.isEmpty || !sameArtist(who.first.name, s.artist)) return const [];
    final all = await _twice(Uri.https(_deezer, '/artist/${who.first.id}/radio', {'limit': '40'}));
    return [for (final x in gather(const [], all)) if (!sameSong(x, s)) x];
  }

  /// What the country is playing.
  Future<List<Song>> chart() async {
    final place = country.toLowerCase();
    final j = await net.json(
      Uri.https('rss.marketingtools.apple.com', '/api/v2/$place/music/most-played/50/songs.json'),
      fresh: const Duration(hours: 6),
    ) as Map;
    final ids = [for (final r in ((j['feed'] as Map)['results'] as List).cast<Map>()) '${r['id']}'];
    final l = await net.json(
      Uri.https('itunes.apple.com', '/lookup', {'country': country, 'id': ids.join(',')}),
      fresh: const Duration(hours: 6),
    ) as Map;
    final by = {for (final t in (l['results'] as List).cast<Map>()) '${t['trackId']}': t};
    return [for (final (i, id) in ids.indexed) if (by[id] != null) ?itunesSong(by[id]!, i)];
  }

  /// Popular songs whose makers let anyone save them.
  Future<List<Song>> given() async => [
    for (final t in _data(await net.json(Uri.https('api.audius.co', '/v1/tracks/trending', {'app_name': 'Saltana', 'limit': '100'}))))
      if (audiusSong(t) case final s? when s.keepable != null && s.seconds < 600) s,
  ];

  /// A taste of the song. Deezer's go stale within the hour, so they're asked
  /// for again.
  Future<String?> taste(Song s) async {
    final d = s.at(From.deezer);
    if (d != null) {
      try {
        final t = await net.json(Uri.https(_deezer, '/track/${d.id}'), fresh: const Duration(minutes: 5)) as Map;
        final p = t['preview'] as String?;
        if (p != null && p.isNotEmpty) return p;
      } on NetTrouble {
        // The other place may still have one.
      }
    }
    return s.at(From.itunes)?.url;
  }

  /// The same song as other places know it: its cover, its length, its number.
  Future<Song> fill(Song s) async {
    final found = await deezer('${s.artist} ${s.title}', limit: 8);
    for (final f in found) {
      if (sameSong(s, f)) return join(s, f);
    }
    return s;
  }
}

/// Anyone can put a file on Audius and call it "Adele - Hello". Those aren't
/// theirs to share, so they're never shown.
bool lifted(Song s, Iterable<Song> all) {
  if (s.at(From.audius) == null || s.sources.length > 1) return false;
  final title = ' ${plain(s.title)} ', frame = nameOf(s.title);
  final parts = [for (final p in s.title.split(_parts)) nameOf(p).letters];
  for (final x in all) {
    if (identical(x, s) || x.at(From.deezer) == null && x.at(From.itunes) == null) continue;
    for (final who in [x.artist, for (final a in x.also) a.split('\t').last]) {
      if (sameArtist(who, s.artist)) return false;
      if (plain(who).length > 3 && named(s.title, [who]).isNotEmpty) return true;
    }
    // Somebody else's well-known song under their own name.
    if (x.weight > .45 && frame.letters == nameOf(x.title).letters && (x.seconds - s.seconds).abs() < 6) return true;
    if (x.weight > .45 && parts.length > 1 && parts.contains(nameOf(x.title).letters)) return true;
  }
  return _reworked.hasMatch(title) && _dashed.hasMatch(s.title);
}

final _parts = RegExp(r'\s*[-–|_]\s*'), _dashed = RegExp(r'\s[-–x]\s');
final _reworked = RegExp(r'\b(cover|remix|bootleg|mashup|flip|edit|vs|x)\b');
