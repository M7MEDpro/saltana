import 'dart:convert';

import 'match.dart';
import 'net.dart';
import 'places.dart';
import 'read.dart';
import 'song.dart';

enum LinkKind { songs, song }

/// A link somebody pasted, once it's known what it points at.
class Link {
  const Link(this.from, this.type, this.id, this.url);
  final String from, type, id, url;
  bool get many => type != 'track' && type != 'video';
}

final _url = RegExp(r'(?:https?://|spotify:)[^\s<>"]+');

/// Whose links are read properly or not at all.
const _known = {'open.spotify.com', 'play.spotify.com', 'music.apple.com', 'itunes.apple.com', 'www.deezer.com', 'deezer.com'};

Link? readLink(String text) {
  final m = _url.firstMatch(text) ?? RegExp(r'(?:play\.anghami|soundcloud|on\.soundcloud|open\.spotify|music\.apple|www\.deezer|(?:www\.|m\.|music\.)?youtube)\.com/\S+|youtu\.be/\S+').firstMatch(text);
  if (m == null) return null;
  final s = m[0]!.startsWith('http') || m[0]!.startsWith('spotify:') ? m[0]! : 'https://${m[0]}';
  if (s.startsWith('spotify:')) {
    final p = s.split(':');
    return p.length < 3 || !{'playlist', 'album', 'track', 'artist'}.contains(p[p.length - 2]) ? null : Link('spotify', p[p.length - 2], p.last, s);
  }
  final u = Uri.tryParse(s);
  if (u == null) return null;
  final path = u.pathSegments.where((x) => x.isNotEmpty).toList(), host = u.host;
  String? after(String w) {
    final i = path.indexOf(w);
    return i < 0 || i + 1 >= path.length ? null : path[i + 1];
  }

  if (host == 'open.spotify.com' || host == 'play.spotify.com') {
    for (final t in ['playlist', 'album', 'track', 'artist']) {
      final id = after(t);
      if (id != null && RegExp(r'^[A-Za-z0-9]{10,}$').hasMatch(id)) return Link('spotify', t, id, s);
    }
  }
  if (host.endsWith('deezer.com')) {
    for (final t in ['playlist', 'album', 'track', 'artist']) {
      final id = after(t);
      if (id != null && RegExp(r'^\d+$').hasMatch(id)) return Link('deezer', t, id, s);
    }
  }
  if (host == 'music.apple.com' || host == 'itunes.apple.com') {
    final one = u.queryParameters['i'];
    if (one != null) return Link('apple', 'track', one, s);
    if (path.contains('playlist') || path.contains('album')) return Link('apple', path.contains('playlist') ? 'playlist' : 'album', path.last, s);
    if (path.contains('song')) return Link('apple', 'track', path.last, s);
    if (path.contains('artist')) return Link('apple', 'artist', path.last, s);
  }
  if (host == 'youtu.be' && path.isNotEmpty) return Link('youtube', 'video', path.first, s);
  if (host.endsWith('youtube.com')) {
    final v = u.queryParameters['v'] ?? after('shorts') ?? after('live') ?? after('embed'), l = u.queryParameters['list'];
    // A mix is made up for whoever is watching, so there's nothing to fetch.
    if (l != null && !l.startsWith('RD') && (v == null || path.contains('playlist'))) return Link('youtube', 'playlist', l, s);
    if (v != null) return Link('youtube', 'video', v, s);
    final c = after('channel');
    if (c != null && c.startsWith('UC')) return Link('youtube', 'playlist', 'UU${c.substring(2)}', s);
  }
  if ({'spotify.link', 'link.deezer.com', 'deezer.page.link', 'spotify.app.link'}.contains(host)) return Link('short', 'short', '', s);
  // Whatever page it is, if it's about a song it says so.
  if (u.hasScheme && host.contains('.') && path.isNotEmpty && !_known.contains(host)) return Link('page', 'track', '', s);
  return null;
}

class Brought {
  const Brought(this.name, this.songs, {this.art, this.cut = false});
  final String name;
  final List<Song> songs;
  final String? art;

  /// There may be more where these came from than it would hand over.
  final bool cut;
}

/// Lines of "song - singer", as people keep them in a note.
List<Song> readList(String text) {
  final out = <Song>[], seen = <String>{};
  for (final raw in const LineSplitter().convert(text)) {
    final l = tidy(raw.replaceFirst(RegExp(r'^\s*(?:\d+\s*[.)\-:]|[-*•])\s*'), ''));
    if (l.length < 2 || _url.hasMatch(l)) continue;
    final p = l.split(RegExp(r'\s+[-–—|]\s+|\t|;'));
    final id = 'list:${plain(l).replaceAll(' ', '_')}';
    if (seen.add(id)) out.add(Song(id: id, title: p.first.trim(), artist: p.length > 1 ? p[1].trim() : ''));
  }
  return out;
}

final _next = RegExp(r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>', dotAll: true);
final _server = RegExp(r'<script type="application/json" id="serialized-server-data">(.*?)</script>', dotAll: true);

Brought readSpotify(Map data) {
  final e = data['entity'] as Map;
  final pictures = ((e['coverArt'] as Map?)?['sources'] ?? (e['visualIdentity'] as Map?)?['image']) as List? ?? const [];
  final art = pictures.isEmpty ? null : (pictures.last as Map)['url'] as String?;
  final list = e['trackList'] as List?;
  if (list == null) {
    return Brought(tidy('${e['title']}'), [
      Song(
        id: 'spotify:${e['id']}',
        title: nameOf('${e['title']}').shown,
        artist: tidy([for (final a in (e['artists'] as List? ?? const [])) (a as Map)['name']].join(', ')),
        seconds: ((e['duration'] as num? ?? 0) / 1000).round(),
        art: art,
        sources: [Source(From.spotify, '${e['id']}')],
      ),
    ], art: art);
  }
  final album = e['type'] == 'album';
  return Brought(
    tidy('${e['title'] ?? e['name']}'),
    [
      for (final t in list.cast<Map>())
        if ('${t['uri']}'.startsWith('spotify:track:'))
          Song(
            id: '${t['uri']}'.replaceFirst('spotify:track:', 'spotify:'),
            title: nameOf('${t['title']}').shown,
            artist: tidy('${t['subtitle']}'),
            album: album ? tidy('${e['title']}') : null,
            seconds: ((t['duration'] as num? ?? 0) / 1000).round(),
            art: album ? art : null,
            sources: [Source(From.spotify, '${t['uri']}'.split(':').last)],
          ),
    ],
    art: art,
    cut: list.length >= 100,
  );
}

/// "Yellow", "Coldplay" out of what a page says of itself to whoever shares it.
Song? readPage(String page, String url) {
  String? tag(String n) {
    final m = RegExp('<meta[^>]+(?:property|name)="$n"[^>]+content="([^"]*)"').firstMatch(page) ?? RegExp('<meta[^>]+content="([^"]*)"[^>]+(?:property|name)="$n"').firstMatch(page);
    return m == null ? null : unescape(m[1]!).trim();
  }

  final host = Uri.parse(url).host;
  final title = tag('og:title') ?? '', about = tag('og:description') ?? '', head = unescape(RegExp(r'<title[^>]*>(.*?)</title>', dotAll: true).firstMatch(page)?[1] ?? '');
  if (title.isEmpty || !'${tag('og:type')}'.startsWith('music.song') && !host.contains('youtube')) return null;
  String clean(String s) => s.replaceFirst(RegExp(r'\s*(?:: Song Lyrics.*|Lyrics.*|\|.*)$'), '').trim();
  var t = clean(title), who = '';
  if (host.contains('soundcloud')) {
    who = RegExp(r'^Stream (.*) by (.*?) \| Listen').firstMatch(head)?[2] ?? '';
  } else if (host.contains('anghami')) {
    who = about.split(RegExp('[·•]')).first.trim();
  } else if (t.split(RegExp(r'\s[-–—]\s')) case [final a, final b]) {
    // "Loser - Tame Impala" in one place, "Coldplay – Yellow" in the rest.
    (t, who) = host.contains('shazam') ? (a, b) : (b, a);
  } else if (RegExp(r'^(.*) by (.*)$').firstMatch(t) case final m?) {
    (t, who) = (m[1]!, m[2]!);
  }
  return Song(id: 'page:${plain('$t $who').replaceAll(' ', '_')}', title: nameOf(t).shown, artist: tidy(who), art: tag('og:image'));
}

Brought readApple(String page) {
  final m = _server.firstMatch(page);
  if (m == null) throw const NetTrouble(Trouble.odd, 'apple');
  final songs = <Song>[];
  void walk(Object? x) {
    if (x is Map) {
      if (x['title'] is String && x['artistName'] is String && x['duration'] is num) {
        final art = ((x['artwork'] as Map?)?['dictionary'] as Map?)?['url'] as String?;
        final id = '${x['id']}'.split(RegExp(r'[ -]')).lastWhere((p) => RegExp(r'^\d+$').hasMatch(p), orElse: () => plain('${x['title']}${x['artistName']}').replaceAll(' ', '_'));
        songs.add(
          Song(
            id: 'itunes:$id',
            title: nameOf(x['title'] as String).shown,
            artist: tidy(x['artistName'] as String),
            seconds: ((x['duration'] as num) / 1000).round(),
            art: art?.replaceFirst('{w}x{h}', '500x500').replaceFirst('{w}', '500').replaceFirst('{h}', '500').replaceFirst('{c}', 'bb').replaceFirst('{f}', 'jpg'),
          ),
        );
      }
      x.values.forEach(walk);
    } else if (x is List) {
      x.forEach(walk);
    }
  }

  walk(jsonDecode(m[1]!));
  final title = RegExp(r'<meta (?:property|name)="(?:og|apple):title" content="([^"]*)"').firstMatch(page)?[1] ?? '';
  return Brought(
    unescape(title).replaceFirst(RegExp(r'\s*(?:on|على) Apple Music\s*$'), '').replaceFirst(RegExp(r'^.*?Playlist:?\s+'), ''),
    gather(const [], songs),
  );
}

/// "Singer - Song (Official Video)" on a channel called "SingerVEVO".
Song readVideo(String id, String title, String channel) {
  final who = tidy(channel).replaceFirst(RegExp(r'\s*-\s*Topic$'), '').replaceFirst(RegExp(r'VEVO$'), '');
  final p = tidy(title).split(RegExp(r'\s+[-–—|]\s+'));
  var (t, a) = (p.first, who);
  if (p.length > 1) {
    // Whichever side is the channel is the singer; otherwise singers go first.
    (a, t) = sameArtist(p[1], who) && !sameArtist(p[0], who) ? (p[1], p[0]) : (p[0], p[1]);
  }
  return Song(
    id: 'youtube:$id',
    title: nameOf(t).shown,
    artist: tidy(a.replaceAll(RegExp(r'[\(\[].*?[\)\]]'), '')),
    art: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    sources: [Source(From.youtube, id)],
  );
}

Brought readFeed(String xml) {
  String? tag(String s, String t) => RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(s)?[1];
  final entries = RegExp(r'<entry>(.*?)</entry>', dotAll: true).allMatches(xml).map((m) => m[1]!).toList();
  return Brought(unescape(tag(xml.split('<entry>').first, 'title') ?? ''), [
    for (final e in entries)
      if (tag(e, 'yt:videoId') case final id?) readVideo(id, unescape(tag(e, 'title') ?? ''), unescape(tag(tag(e, 'author') ?? '', 'name') ?? '')),
  ], cut: entries.length >= 15);
}

class Importer {
  const Importer(this.net, this.places, {this.key});
  final Net net;
  final Places places;

  /// The listener's own YouTube key, when they've given one.
  final String? key;

  Future<Brought> bring(Link link) async {
    switch (link.from) {
      case 'short':
        final r = await net.get(Uri.parse(link.url));
        final to = readLink('${r.request?.url}') ?? readLink(RegExp(r'https://open\.spotify\.com/(?:playlist|album|track|artist)/[A-Za-z0-9]+').firstMatch(r.body)?[0] ?? '');
        if (to == null || to.from == 'short' || to.from == 'page') throw const NetTrouble(Trouble.gone, 'short');
        return bring(to);
      case 'spotify':
        final page = await net.text(Uri.https('open.spotify.com', '/embed/${link.type}/${link.id}'));
        final m = _next.firstMatch(page);
        final Object? data;
        try {
          data = (((jsonDecode(m![1]!) as Map)['props'] as Map)['pageProps'] as Map)['state'];
        } catch (_) {
          throw const NetTrouble(Trouble.odd, 'spotify');
        }
        // Private and deleted ones come back as a page with nothing in it.
        if (data is! Map || (data['data'] as Map?)?['entity'] == null) throw const NetTrouble(Trouble.gone, 'spotify');
        return readSpotify(data['data'] as Map);
      case 'page':
        final r = await net.get(Uri.parse(link.url), headers: const {'Accept': 'text/html'}), to = readLink('${r.request?.url ?? link.url}');
        if (to != null && to.from != 'page') return bring(to);
        final s = readPage(utf8.decode(r.bodyBytes, allowMalformed: true), '${r.request?.url ?? link.url}');
        if (s == null) throw const NetTrouble(Trouble.gone, 'page');
        return Brought(s.title, [await places.fill(s)]);
      case 'deezer':
        if (link.type == 'artist') {
          final a = await net.json(Uri.https('api.deezer.com', '/artist/${link.id}')) as Map;
          final best = await places.top(link.id);
          if (best.isEmpty) throw const NetTrouble(Trouble.gone, 'deezer');
          return Brought(tidy('${a['name']}'), best, art: a['picture_big'] as String?);
        }
        if (link.type == 'playlist') {
          final l = await net.json(Uri.https('api.deezer.com', '/playlist/${link.id}')) as Map, all = await places.songsIn(link.id);
          return Brought(tidy('${l['title']}'), all, art: l['picture_big'] as String?, cut: (l['nb_tracks'] as int? ?? 0) > all.length + 20);
        }
        final j = await net.json(Uri.https('api.deezer.com', '/${link.type}/${link.id}')) as Map;
        if (link.type == 'track') return Brought(tidy('${j['title']}'), [?deezerSong(j)]);
        final art = (j['picture_big'] ?? j['cover_big']) as String?;
        final all = [
          for (final t in ((j['tracks'] as Map)['data'] as List).cast<Map>()) ?deezerSong(t),
        ];
        return Brought(tidy('${j['title']}'), [for (final s in all) s.art == null ? s.copy(art: art) : s], art: art, cut: (j['nb_tracks'] as int? ?? 0) > all.length);
      case 'apple' when link.type == 'artist':
        final j = await net.json(Uri.https('itunes.apple.com', '/lookup', {'id': link.id, 'country': places.country, 'entity': 'song', 'limit': '50'})) as Map;
        final all = (j['results'] as List).cast<Map>(), l = [for (final (i, t) in all.indexed) ?itunesSong(t, i)];
        if (l.isEmpty) throw const NetTrouble(Trouble.gone, 'apple');
        return Brought(tidy('${all.first['artistName']}'), gather(const [], l));
      case 'apple':
        if (link.type == 'track') {
          final j = await net.json(Uri.https('itunes.apple.com', '/lookup', {'id': link.id, 'country': places.country})) as Map;
          final l = [for (final t in (j['results'] as List).cast<Map>()) ?itunesSong(t, 0)];
          if (l.isEmpty) throw const NetTrouble(Trouble.gone, 'apple');
          return Brought(l.first.title, l);
        }
        final b = readApple(await net.text(Uri.parse(link.url)));
        if (b.songs.isEmpty) throw const NetTrouble(Trouble.gone, 'apple');
        return b;
      case 'youtube':
        if (link.type == 'video') {
          final j = await net.json(Uri.https('www.youtube.com', '/oembed', {'format': 'json', 'url': 'https://www.youtube.com/watch?v=${link.id}'})) as Map;
          final s = readVideo(link.id, '${j['title']}', '${j['author_name']}');
          return Brought(s.title, [s]);
        }
        if (key != null) return _whole(link.id);
        return readFeed(await net.text(Uri.https('www.youtube.com', '/feeds/videos.xml', {'playlist_id': link.id})));
    }
    throw const NetTrouble(Trouble.gone);
  }

  Future<Brought> _whole(String list) async {
    final songs = <Song>[];
    String? page;
    final about = await net.json(Uri.https('www.googleapis.com', '/youtube/v3/playlists', {'part': 'snippet', 'id': list, 'key': key!})) as Map;
    final items = about['items'] as List;
    if (items.isEmpty) throw const NetTrouble(Trouble.gone, 'youtube');
    do {
      final j = await net.json(
        Uri.https('www.googleapis.com', '/youtube/v3/playlistItems', {'part': 'snippet', 'maxResults': '50', 'playlistId': list, 'key': key!, 'pageToken': ?page}),
      ) as Map;
      for (final i in (j['items'] as List).cast<Map>()) {
        final s = i['snippet'] as Map, who = s['videoOwnerChannelTitle'] as String?;
        if (who != null) songs.add(readVideo((s['resourceId'] as Map)['videoId'] as String, unescape('${s['title']}'), who));
      }
      page = j['nextPageToken'] as String?;
    } while (page != null && songs.length < 500);
    return Brought(unescape('${((items.first as Map)['snippet'] as Map)['title']}'), songs, cut: page != null);
  }
}
