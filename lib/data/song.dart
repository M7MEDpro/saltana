import 'package:flutter/foundation.dart';

/// Where a song can be had from. The person listening never sees these names
/// unless they ask who to thank.
enum From { deezer, itunes, spotify, youtube, audius, jamendo, archive, file }

@immutable
class Source {
  const Source(
    this.from,
    this.id, {
    this.url,
    this.full = false,
    this.keep = false,
    this.by,
    this.license,
    this.page,
    this.seconds,
    this.matched,
  });

  final From from;
  final String id;

  /// Something that can be played as it is.
  final String? url;

  /// The whole song rather than a taste of it.
  final bool full;

  /// Whoever made it lets anyone save a copy.
  final bool keep;

  /// Who to credit, under which licence, and where it lives.
  final String? by, license, page;
  final int? seconds;

  /// When a video was matched to the song by itself, in days since 1970. Those
  /// are looked up afresh after a month. One the listener picked has none.
  final int? matched;

  String get key => '${from.name}:$id';

  Map<String, dynamic> toJson() => {
    'from': from.name,
    'id': id,
    'url': ?url,
    if (full) 'full': true,
    if (keep) 'keep': true,
    'by': ?by,
    'license': ?license,
    'page': ?page,
    'seconds': ?seconds,
    'matched': ?matched,
  };
  factory Source.of(Map j) => Source(
    From.values.byName(j['from'] as String),
    j['id'] as String,
    url: j['url'] as String?,
    full: j['full'] == true,
    keep: j['keep'] == true,
    by: j['by'] as String?,
    license: j['license'] as String?,
    page: j['page'] as String?,
    seconds: j['seconds'] as int?,
    matched: j['matched'] as int?,
  );
}

@immutable
class Song {
  const Song({
    required this.id,
    required this.title,
    required this.artist,
    this.album,
    this.seconds = 0,
    this.art,
    this.sources = const [],
    this.also = const [],
    this.weight = 0,
    this.isrc,
  });

  final String id, title, artist;
  final String? album, art, isrc;
  final int seconds;
  final List<Source> sources;

  /// The same song under the names other places have for it, as
  /// "title\tartist". Lyrics are often filed under one of those.
  final List<String> also;

  /// How much it's listened to, from 0 to 1.
  final double weight;

  Source? at(From f) => sources.where((s) => s.from == f).firstOrNull;
  Source? get whole => sources.where((s) => s.full && s.url != null).firstOrNull;
  Source? get keepable => sources.where((s) => s.keep && s.url != null).firstOrNull;
  Source? get taste =>
      sources.where((s) => !s.full && s.url != null && s.from != From.file).firstOrNull;

  Song copy({
    String? id,
    String? title,
    String? artist,
    String? album,
    int? seconds,
    String? art,
    List<Source>? sources,
    List<String>? also,
    double? weight,
    String? isrc,
  }) => Song(
    id: id ?? this.id,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album ?? this.album,
    seconds: seconds ?? this.seconds,
    art: art ?? this.art,
    sources: sources ?? this.sources,
    also: also ?? this.also,
    weight: weight ?? this.weight,
    isrc: isrc ?? this.isrc,
  );

  /// With [s] put in the place of whatever came from there before.
  Song having(Source s) => copy(
    sources: [
      for (final x in sources)
        if (x.from != s.from) x,
      s,
    ],
  );
  Song without(From f) => copy(
    sources: [
      for (final x in sources)
        if (x.from != f) x,
    ],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'album': ?album,
    'seconds': seconds,
    'art': ?art,
    'isrc': ?isrc,
    if (also.isNotEmpty) 'also': also,
    'sources': [for (final s in sources) s.toJson()],
  };
  factory Song.of(Map j) => Song(
    id: j['id'] as String,
    title: j['title'] as String,
    artist: j['artist'] as String,
    album: j['album'] as String?,
    seconds: j['seconds'] as int? ?? 0,
    art: j['art'] as String?,
    isrc: j['isrc'] as String?,
    also: [...?(j['also'] as List?)?.cast<String>()],
    sources: [for (final s in j['sources'] as List? ?? const []) Source.of(s as Map)],
  );

  @override
  bool operator ==(Object other) => other is Song && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class Artist {
  const Artist(this.id, this.name, this.art, {this.fans = 0});
  final String id, name;
  final String? art;
  final int fans;
}

/// A list of songs somebody has made and shown to everybody.
@immutable
class Listing {
  const Listing(this.id, this.title, this.art, this.count);
  final String id, title;
  final String? art;
  final int count;

  String get link => 'https://www.deezer.com/playlist/$id';
}

/// A record, wherever it's from. [id] starts with the place that has it.
@immutable
class Album {
  const Album(this.id, this.title, this.artist, this.art, {this.year, this.free = false, this.out});
  final String id, title, artist;
  final String? art, year;

  /// The day it came out.
  final DateTime? out;

  /// All of it can be saved.
  final bool free;
}
