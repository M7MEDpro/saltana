import 'match.dart';
import 'song.dart';

/// Turning each place's answer into songs. Nothing here goes out to the net, so
/// all of it is tested on answers that were really given.

Song? deezerSong(Map t, {String? otherArtist}) {
  if (t['title'] == null || t['artist'] == null) return null;
  final title = nameOf(t['title'] as String).shown, artist = tidy((t['artist'] as Map)['name'] as String);
  final album = t['album'] as Map?;
  final other = otherArtist == null || otherArtist == artist ? null : tidy(otherArtist);
  final arabic = isArabic(title);
  final shown = other != null && isArabic(artist) != arabic && isArabic(other) == arabic ? other : artist;
  final preview = t['preview'] as String?;
  // Whoever else sings on it may be the one it was put up by.
  final besides = {
    for (final c in t['contributors'] as List? ?? const [])
      if (c case {'name': final String n} when !sameArtist(n, artist) && (other == null || !sameArtist(n, other))) tidy(n),
  }.take(3);
  return Song(
    id: 'deezer:${t['id']}',
    title: title,
    artist: shown,
    album: album?['title'] as String?,
    seconds: t['duration'] as int? ?? 0,
    art: album?['cover_big'] as String?,
    isrc: t['isrc'] as String?,
    also: [if (other != null) '$title\t${shown == artist ? other : artist}', for (final n in besides) '$title\t$n'],
    weight: ((t['rank'] as int? ?? 0) / 1e6).clamp(0, 1),
    sources: [Source(From.deezer, '${t['id']}', url: preview == null || preview.isEmpty ? null : preview, seconds: 30)],
  );
}

Song? itunesSong(Map t, int place) {
  if (t['kind'] != 'song' || t['trackName'] == null) return null;
  return Song(
    id: 'itunes:${t['trackId']}',
    title: nameOf(t['trackName'] as String).shown,
    artist: tidy(t['artistName'] as String),
    album: tidy(t['collectionName'] as String? ?? '').replaceFirst(RegExp(r' - (Single|EP)$'), ''),
    seconds: ((t['trackTimeMillis'] as int? ?? 0) / 1000).round(),
    art: (t['artworkUrl100'] as String?)?.replaceFirst('100x100', '500x500'),
    // It says nothing of how popular a song is, only which it puts first.
    weight: (.5 - place * .02).clamp(0, 1),
    sources: [Source(From.itunes, '${t['trackId']}', url: t['previewUrl'] as String?, seconds: 30)],
  );
}

Song? audiusSong(Map t) {
  if (t['is_streamable'] == false || (t['access'] as Map?)?['stream'] == false) return null;
  final id = t['id'] as String, user = t['user'] as Map, licence = t['license'] as String?;
  final given = t['is_downloadable'] == true && t['is_download_gated'] != true;
  final shared = licence != null && RegExp(r'\bCC\b').hasMatch(licence);
  final base = 'https://api.audius.co/v1/tracks/$id';
  return Song(
    id: 'audius:$id',
    title: nameOf(t['title'] as String).shown,
    artist: tidy(user['name'] as String),
    seconds: t['duration'] as int? ?? 0,
    art: (t['artwork'] as Map?)?['480x480'] as String?,
    weight: ((t['play_count'] as int? ?? 0) / 200000).clamp(0, .45),
    sources: [
      Source(
        From.audius,
        id,
        url: '$base/stream?app_name=Saltana',
        full: true,
        keep: given || shared,
        by: user['name'] as String,
        license: shared ? RegExp(r'CC[ A-Z-]*').firstMatch(licence)![0]!.trim() : null,
        page: 'https://audius.co${t['permalink'] ?? ''}',
        seconds: t['duration'] as int?,
      ),
    ],
  );
}

Song? jamendoSong(Map t) {
  if (t['provider'] != 'jamendo' || t['url'] == null) return null;
  final id = RegExp(r'trackid=(\d+)').firstMatch(t['url'] as String)?[1];
  if (id == null) return null;
  final s = ((t['duration'] as int? ?? 0) / 1000).round();
  return Song(
    id: 'jamendo:$id',
    title: nameOf(_text(t['title'] as String)).shown,
    artist: _text(t['creator'] as String? ?? ''),
    album: _text((t['audio_set'] as Map?)?['title'] as String? ?? ''),
    seconds: s,
    art: t['thumbnail'] as String?,
    weight: .2,
    sources: [
      Source(
        From.jamendo,
        id,
        url: t['url'] as String,
        full: true,
        keep: true,
        by: _text(t['creator'] as String? ?? ''),
        license: 'CC ${(t['license'] as String? ?? 'by').toUpperCase()}',
        page: t['foreign_landing_url'] as String?,
        seconds: s,
      ),
    ],
  );
}

Album? archiveAlbum(Map d) {
  final licence = d['licenseurl'] as String?;
  if (d['title'] == null || licence == null || !licence.contains('creativecommons.org')) return null;
  final by = d['creator'];
  return Album(
    'archive:${d['identifier']}',
    tidy('${d['title']}'.replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '')),
    tidy(by is List ? by.join(', ') : '${by ?? ''}'),
    'https://archive.org/services/img/${d['identifier']}',
    free: true,
  );
}

/// Every track on one of the Archive's records.
List<Song> archiveSongs(String id, Map m) {
  final about = m['metadata'] as Map? ?? const {}, licence = '${about['licenseurl'] ?? ''}';
  if (!licence.contains('creativecommons.org')) return const [];
  final by = about['creator'];
  final files = [
    for (final f in m['files'] as List? ?? const [])
      if ('${(f as Map)['name']}'.toLowerCase().endsWith('.mp3') && '${f['format']}'.contains('MP3') && !'${f['format']}'.contains('64Kbps')) f,
  ];
  int n(Map f) => int.tryParse('${f['track'] ?? ''}'.split('/').first) ?? 999;
  files.sort((a, b) => n(a) != n(b) ? n(a).compareTo(n(b)) : '${a['name']}'.compareTo('${b['name']}'));
  return [
    for (final f in files)
      () {
        final name = f['name'] as String, s = _length('${f['length'] ?? 0}');
        final artist = tidy('${f['artist'] ?? f['creator'] ?? (by is List ? by.join(', ') : by) ?? ''}');
        return Song(
          id: 'archive:$id/$name',
          title: tidy('${f['title'] ?? name.split('/').last.replaceFirst(RegExp(r'\.mp3$', caseSensitive: false), '').replaceAll('_', ' ')}'),
          artist: artist,
          album: tidy('${about['title'] ?? ''}'),
          seconds: s,
          art: 'https://archive.org/services/img/$id',
          sources: [
            Source(
              From.archive,
              '$id/$name',
              url: Uri.https('archive.org', '/download/$id/$name').toString(),
              full: true,
              keep: true,
              by: artist,
              license: 'CC ${RegExp(r'licenses/([a-z-]+)').firstMatch(licence)?[1]?.toUpperCase() ?? 'BY'}',
              page: 'https://archive.org/details/$id',
              seconds: s,
            ),
          ],
        );
      }(),
  ];
}

int _length(String s) => s.contains(':')
    ? s.split(':').fold(0, (a, b) => a * 60 + (double.tryParse(b)?.round() ?? 0))
    : double.tryParse(s)?.round() ?? 0;

String _text(String s) => tidy(
  s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAllMapped(RegExp(r'&#x([0-9a-f]+);', caseSensitive: false), (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)))
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!))),
);
String unescape(String s) => _text(s);
