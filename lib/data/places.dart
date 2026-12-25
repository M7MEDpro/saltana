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

  /// Lists other people have made. There are dozens under any one name, a good
  /// few with two songs in them, so the fuller ones go first.
  Future<List<Listing>> lists(String q, {int limit = 50}) async {
    final want = plain(q), f = bones(q), seen = <String>{};
    final all = [
      for (final (i, p) in _data(await net.json(Uri.https(_deezer, '/search/playlist', {'q': q, 'limit': '$limit'}))).indexed)
        if (p['public'] != false && (p['nb_tracks'] as int? ?? 0) >= 8)
          (
            Listing('${p['id']}', tidy(p['title'] as String), p['picture_big'] as String?, p['nb_tracks'] as int),
            () {
              final t = plain('${p['title']}'), n = p['nb_tracks'] as int;
              final near = t == want ? 1.0 : (t.contains(want) ? .8 : (f.length > 2 && bones(t).contains(f) ? .7 : .3 * alike(bones(t), f)));
              final maker = '${(p['user'] as Map?)?['name']}'.startsWith('Deezer') ? .5 : 0.0;
              return near + maker + (n >= 25 && n <= 300 ? .3 : (n > 1000 ? -.2 : 0)) - i * .008;
            }(),
          ),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    // One of each name is enough, but the same name twice may be all there is.
    final first = [for (final (l, _) in all) if (seen.add(plain(l.title))) l];
    return [...first, for (final (l, _) in all) if (!first.contains(l)) l].take(30).toList();
  }

  /// All that's in a list, up to [most].
  Future<List<Song>> songsIn(String list, {int most = 500}) async {
    final out = <Song>[];
    for (var at = 0; at < most; at += 100) {
      final all = await _twice(Uri.https(_deezer, '/playlist/$list/tracks', {'limit': '100', 'index': '$at'}));
      out.addAll(all);
      if (all.length < 90) break;
    }
    return gather(const [], out);
  }

  /// Songs for a mood: the ones that many people have put in lists of that
  /// name. One list is one person's taste, and six of them agree on something.
  Future<List<Song>> mood(List<String> names) async {
    Object? down;
    final found = await Future.wait([
      for (final n in names)
        lists(n).then((l) => l, onError: (Object e) {
          down = e;
          return const <Listing>[];
        }),
    ]);
    if (down != null && found.every((l) => l.isEmpty)) throw down!;
    final pick = [for (final l in found) ...l.where((x) => x.count >= 15).take(names.length > 1 ? 4 : 7)].take(8);
    final all = await Future.wait([
      for (final l in pick)
        _twice(Uri.https(_deezer, '/playlist/${l.id}/tracks', {'limit': '100'}), arabic: isArabic(names.first)).then((x) => x, onError: (_) => const <Song>[]),
    ]);
    final score = <String, double>{}, by = <String, Song>{};
    for (final l in all) {
      for (final (i, s) in l.indexed) {
        by.putIfAbsent(s.id, () => s);
        score.update(s.id, (x) => x + 1, ifAbsent: () => .4 * s.weight - i * .002);
      }
    }
    // Someone's stray favourite is on one list, and however famous it is, none
    // of the others have its singer.
    String who(Song s) => bones(people(s.artist).firstOrNull ?? s.artist);
    final on = <String, int>{};
    for (final l in all) {
      for (final w in {for (final s in l) who(s)}) {
        on.update(w, (x) => x + 1, ifAbsent: () => 1);
      }
    }
    final agreed = [for (final id in score.keys) if (on[who(by[id]!)]! > 1) id];
    final order = (agreed.length < 25 ? score.keys.toList() : agreed)..sort((a, b) => score[b]!.compareTo(score[a]!));
    return spread(gather(const [], [for (final id in order.take(240)) by[id]!]), most: 4).take(160).toList();
  }

  /// Who else is listened to by those who listen to this singer.
  Future<List<Artist>> near(String artist) async => [
    for (final a in _data(await net.json(Uri.https(_deezer, '/artist/$artist/related', {'limit': '15'}), headers: const {'Accept-Language': 'ar'})))
      Artist('${a['id']}', tidy(a['name'] as String), a['picture_big'] as String?, fans: a['nb_fan'] as int? ?? 0),
  ];

  /// The singer known by [name], if there's no doubt about who that is.
  Future<Artist?> singer(String name) async {
    final who = await artists(name);
    return who.isEmpty || !sameArtist(who.first.name, name) && isArabic(who.first.name) == isArabic(name) ? null : who.first;
  }

  Future<List<Song>> radio(String artist) async => gather(const [], await _twice(Uri.https(_deezer, '/artist/$artist/radio', {'limit': '40'})));

  Future<List<Song>> top(String artist) async => gather(const [], await _twice(Uri.https(_deezer, '/artist/$artist/top', {'limit': '50'})));

  Future<List<Album>> records(Artist by) async {
    final seen = <String>{};
    return [
      for (final a in _data(await net.json(Uri.https(_deezer, '/artist/${by.id}/albums', {'limit': '60'}))))
        if (seen.add(plain(a['title'] as String)))
          Album('deezer:${a['id']}', tidy(a['title'] as String), by.name, a['cover_big'] as String?, year: (a['release_date'] as String?)?.split('-').first, out: DateTime.tryParse('${a['release_date']}')),
    ];
  }

  Future<List<Song>> songsOn(Album a) async {
    final id = a.id.substring(a.id.indexOf(':') + 1);
    if (a.id.startsWith('archive:')) return archiveSongs(id, await net.json(Uri.https('archive.org', '/metadata/$id')) as Map);
    final all = await _twice(Uri.https(_deezer, '/album/$id/tracks', {'limit': '100'}));
    return [for (final s in all) s.copy(album: a.title, art: s.art ?? a.art)];
  }

  /// Songs that go with this one, by the people who make that sort of music.
  /// A station goes far afield, so when it matters the best of those [close] to
  /// this singer are put in between, the ones that are [loved] first.
  Future<List<Song>> like(Song s, {bool close = false, List<String> loved = const []}) async {
    final by = people(s.artist).firstOrNull, who = by == null ? null : await singer(by);
    if (who == null) return const [];
    Future<List<T>> or<T>(Future<List<T>> f) => f.then((l) => l, onError: (_) => <T>[]);
    final (station, kin) = await (or(radio(who.id)), close ? or(near(who.id)) : Future.value(const <Artist>[])).wait;
    final dear = [for (final a in kin) if (loved.any((n) => sameArtist(n, a.name))) a];
    final best = await Future.wait([
      for (final a in [...dear.take(2), ...kin.where((a) => !dear.contains(a))].take(4)) or(top(a.id)).then((l) => (l.take(16).toList()..shuffle()).take(5).toList()),
    ]);
    final between = [for (var i = 0; i < 5; i++) for (final l in best) if (i < l.length) l[i]], out = <Song>[];
    for (var i = 0; i < max(station.length, between.length); i++) {
      if (i < between.length) out.add(between[i]);
      if (i < station.length) out.add(station[i]);
    }
    return [for (final x in out) if (!sameSong(x, s)) x];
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

  /// Free, full songs of one kind.
  Future<List<Song>> kind(String name) async => [
    for (final t in _data(await net.json(Uri.https('api.audius.co', '/v1/tracks/trending', {'app_name': 'Saltana', 'genre': name, 'time': 'month', 'limit': '100'}))))
      if (audiusSong(t) case final s? when s.seconds < 600) s,
  ];

  /// The same song as other places know it: its cover, its length, its number.
  Future<Song> fill(Song s) async {
    final found = await deezer('${s.artist} ${s.title}', limit: 8);
    for (final f in found) {
      if (sameSong(s, f)) return join(s, f);
    }
    return s;
  }
}

/// The same songs with no singer more than [most] times, and never twice
/// running when there's anybody else.
List<Song> spread(List<Song> all, {int most = 3}) {
  final left = <Song>[], seen = <String, int>{}, out = <Song>[];
  String who(Song s) => bones(people(s.artist).firstOrNull ?? s.artist);
  for (final s in all) {
    if (seen.update(who(s), (n) => n + 1, ifAbsent: () => 1) <= most) left.add(s);
  }
  while (left.isNotEmpty) {
    final i = out.isEmpty ? 0 : left.indexWhere((s) => who(s) != who(out.last));
    out.add(left.removeAt(max(0, i)));
  }
  return out;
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
