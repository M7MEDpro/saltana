import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'match.dart';
import 'mishaps.dart';
import 'song.dart';
import 'store.dart';

final storeProvider = Provider<Store>((_) => throw UnimplementedError('given in main'));

@immutable
class Playlist {
  const Playlist({required this.id, required this.name, this.songs = const [], this.link, this.art});
  final String id, name;
  final List<String> songs;

  /// Where it was brought from, to bring it again.
  final String? link;
  final String? art;

  Playlist copy({String? name, List<String>? songs}) => Playlist(id: id, name: name ?? this.name, songs: songs ?? this.songs, link: link, art: art);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'songs': songs, 'link': ?link, 'art': ?art};
  factory Playlist.of(Map j) => Playlist(
    id: j['id'] as String,
    name: j['name'] as String,
    songs: (j['songs'] as List).cast<String>(),
    link: j['link'] as String?,
    art: j['art'] as String?,
  );
}

/// A copy on this phone.
@immutable
class Kept {
  const Kept(this.file, this.bytes, {this.art, this.auto = false, this.day = 0});
  final String file;
  final int bytes;
  final String? art;

  /// Saved by the app itself, into the room it was given, and since which day.
  final bool auto;
  final int day;
  Map<String, dynamic> toJson() => {'file': file, 'bytes': bytes, 'art': ?art, if (auto) 'auto': true, if (auto) 'day': day};
  factory Kept.of(Map j) => Kept(j['file'] as String, j['bytes'] as int, art: j['art'] as String?, auto: j['auto'] == true, day: j['day'] as int? ?? 0);
}

/// What's been done with a song: heard through, passed over, and the day of
/// the last of those, counted from 1970.
typedef Count = ({int plays, int skips, int day});

@immutable
class Library {
  Library({this.songs = const {}, this.liked = const [], this.lists = const [], this.recent = const [], this.kept = const {}, this.shift = const {}, this.counts = const {}, this.stars = const []});

  final Map<String, Song> songs;

  /// Newest first, all of these.
  final List<String> liked;
  final List<Playlist> lists;
  final List<String> recent;
  final Map<String, Kept> kept;

  /// How far a song's lyrics were nudged, in milliseconds.
  final Map<String, int> shift;
  final Map<String, Count> counts;

  /// The singers with a heart, newest first.
  final List<Artist> stars;

  late final _by = {
    for (final s in songs.values)
      for (final x in s.sources)
        // One video may well have been picked for two songs.
        if (x.from != From.youtube) x.key: s.id,
  };
  late final _liked = liked.toSet();

  /// The id [s] goes by here, whichever place this copy of it came from.
  String idOf(Song s) {
    if (songs.containsKey(s.id)) return s.id;
    for (final x in s.sources) {
      final id = _by[x.key];
      if (id != null) return id;
    }
    return s.id;
  }

  /// [s] with everything that's been learnt about it since.
  Song known(Song s) => songs[idOf(s)] ?? s;
  bool isStar(String name) => stars.any((a) => plain(a.name) == plain(name) || sameArtist(a.name, name));

  /// What's played most, best first.
  List<Song> get most => of([for (final e in counts.entries.toList()..sort((a, b) => b.value.plays.compareTo(a.value.plays))) if (e.value.plays > 1) e.key]);
  bool likes(Song s) => _liked.contains(idOf(s));
  Kept? copyOf(Song s) => kept[idOf(s)];
  bool offline(Song s) => copyOf(s) != null || known(s).at(From.file) != null;
  List<Song> of(Iterable<String> ids) => [for (final id in ids) ?songs[id]];
  Playlist? list(String id) => lists.where((l) => l.id == id).firstOrNull;
  int get bytes => kept.values.fold(0, (a, b) => a + b.bytes);

  Library copy({
    Map<String, Song>? songs,
    List<String>? liked,
    List<Playlist>? lists,
    List<String>? recent,
    Map<String, Kept>? kept,
    Map<String, int>? shift,
    Map<String, Count>? counts,
    List<Artist>? stars,
  }) => Library(
    songs: songs ?? this.songs,
    liked: liked ?? this.liked,
    lists: lists ?? this.lists,
    recent: recent ?? this.recent,
    kept: kept ?? this.kept,
    shift: shift ?? this.shift,
    counts: counts ?? this.counts,
    stars: stars ?? this.stars,
  );

  Map<String, dynamic> toJson() {
    // Songs only passing through aren't kept for ever.
    final used = {
      ...liked,
      ...recent,
      ...counts.keys,
      ...kept.keys,
      for (final l in lists) ...l.songs,
      // What the listener matched by hand is worth remembering by itself.
      for (final s in songs.values)
        if (s.at(From.file) != null || s.at(From.youtube) != null) s.id,
    };
    return {
      'v': 1,
      'songs': [
        for (final s in songs.values)
          if (used.contains(s.id)) s.toJson(),
      ],
      'liked': liked,
      'lists': [for (final l in lists) l.toJson()],
      'recent': recent,
      'kept': {for (final e in kept.entries) e.key: e.value.toJson()},
      'shift': shift,
      'counts': {for (final e in counts.entries) e.key: [e.value.plays, e.value.skips, e.value.day]},
      'stars': [for (final a in stars) {'id': a.id, 'name': a.name, 'art': ?a.art}],
    };
  }

  /// Takes what it can, and tells [bad] of whatever it can't.
  factory Library.of(Map j, {void Function(Object)? bad}) {
    List<T> all<T>(Object? l, T Function(dynamic) make) => readable(l, make, bad: bad);
    Map<String, T> map<T>(Object? m, T Function(dynamic) make) => {
      for (final (k, v) in all(m is Map ? [...m.entries] : null, (e) => ((e as MapEntry).key as String, make(e.value)))) k: v,
    };
    return Library(
      songs: {for (final s in all(j['songs'], (s) => Song.of(s as Map))) s.id: s},
      liked: all(j['liked'], (x) => x as String),
      lists: all(j['lists'], (l) => Playlist.of(l as Map)),
      recent: all(j['recent'], (x) => x as String),
      kept: map(j['kept'], (k) => Kept.of(k as Map)),
      shift: map(j['shift'], (n) => n as int),
      counts: map(j['counts'], (n) => (plays: (n as List)[0] as int, skips: n[1] as int, day: n[2] as int)),
      stars: all(j['stars'], (a) => Artist((a as Map)['id'] as String, a['name'] as String, a['art'] as String?)),
    );
  }
}

final libraryProvider = NotifierProvider<Librarian, Library>(Librarian.new);

class Librarian extends Notifier<Library> {
  Store get _store => ref.read(storeProvider);

  @override
  Library build() {
    final j = _store.read('library');
    if (j is! Map) return Library();
    Object? bad;
    final l = Library.of(j, bad: (e) => bad = e);
    if (bad != null) {
      _store.aside('library');
      Mishaps.note(bad!);
    }
    // On a new phone the library comes back from its backup and the songs
    // themselves don't.
    final here = {for (final e in l.kept.entries) if (_store.file('songs/${e.value.file}').existsSync()) e.key: e.value};
    return here.length == l.kept.length ? l : l.copy(kept: here);
  }

  void _set(Library l) {
    state = l;
    _store.write('library', l.toJson);
  }

  /// Takes the songs in, joined with whatever is known of them already, and
  /// gives back their ids here.
  (Map<String, Song>, List<String>) _take(Iterable<Song> all) {
    final songs = {...state.songs}, ids = <String>[], here = state;
    final by = <String, String>{};
    for (final s in all) {
      var id = here.idOf(s);
      if (!songs.containsKey(id)) id = s.sources.map((x) => by[x.key]).nonNulls.firstOrNull ?? id;
      final had = songs[id];
      songs[id] = had == null ? s : (had.id == s.id && had.sources.length >= s.sources.length && had.art != null ? had : join(had, s));
      for (final x in s.sources) {
        if (x.from != From.youtube) by[x.key] = id;
      }
      ids.add(id);
    }
    return (songs, ids);
  }

  Song remember(Song s) {
    final (songs, ids) = _take([s]);
    _set(state.copy(songs: songs));
    return songs[ids.first]!;
  }

  /// Puts [s] in as it is, sources and all.
  void put(Song s) => _set(state.copy(songs: {...state.songs, s.id: s}));

  bool like(Song s) {
    final (songs, ids) = _take([s]);
    final id = ids.first, on = !state.liked.contains(id);
    _set(state.copy(songs: songs, liked: on ? [id, ...state.liked] : [...state.liked.where((x) => x != id)]));
    return on;
  }

  void played(Song s) {
    final (songs, ids) = _take([s]);
    _set(state.copy(songs: songs, recent: [ids.first, ...state.recent.where((x) => x != ids.first)].take(100).toList()));
  }

  /// A song was heard through, or passed over.
  void heard(Song s, {required bool through}) {
    final id = state.idOf(s), was = state.counts[id];
    if (!state.songs.containsKey(id)) return;
    final n = (plays: (was?.plays ?? 0) + (through ? 1 : 0), skips: (was?.skips ?? 0) + (through ? 0 : 1), day: DateTime.now().millisecondsSinceEpoch ~/ 86400000);
    final all = {...state.counts, id: n};
    // The oldest go once there are more than anybody's taste needs.
    if (all.length > 1500) all.remove(all.entries.reduce((a, b) => a.value.day <= b.value.day ? a : b).key);
    _set(state.copy(counts: all));
  }

  bool star(Artist a) {
    final on = !state.isStar(a.name);
    _set(state.copy(stars: on ? [a, ...state.stars] : [for (final x in state.stars) if (plain(x.name) != plain(a.name) && !sameArtist(x.name, a.name)) x]));
    return on;
  }

  void forget() => _set(state.copy(recent: const []));

  Playlist make(String name, {Iterable<Song> songs = const [], String? link, String? art}) {
    final (all, ids) = _take(songs);
    // Two made in the same moment still need a name each.
    var id = DateTime.now().microsecondsSinceEpoch;
    while (state.list('$id') != null) {
      id++;
    }
    final l = Playlist(id: '$id', name: name.trim(), songs: ids.toSet().toList(), link: link, art: art);
    _set(state.copy(songs: all, lists: [l, ...state.lists]));
    return l;
  }

  /// How many of them weren't there before.
  int addTo(String list, Iterable<Song> songs) {
    final (all, ids) = _take(songs);
    final l = state.list(list);
    if (l == null) return 0;
    final next = {...l.songs, ...ids}.toList();
    _change(l.copy(songs: next), songs: all);
    return next.length - l.songs.length;
  }

  void _change(Playlist l, {Map<String, Song>? songs}) =>
      _set(state.copy(songs: songs, lists: [for (final x in state.lists) x.id == l.id ? l : x]));

  void rename(String list, String name) {
    final l = state.list(list);
    if (l != null && name.trim().isNotEmpty) _change(l.copy(name: name.trim()));
  }

  void order(String list, List<String> songs) {
    final l = state.list(list);
    if (l != null) _change(l.copy(songs: songs));
  }

  /// Takes it away and says how to put it back.
  VoidCallback drop(String list) {
    final i = state.lists.indexWhere((x) => x.id == list);
    if (i < 0) return () {};
    final l = state.lists[i];
    _set(state.copy(lists: [...state.lists]..removeAt(i)));
    return () => _set(state.copy(lists: [...state.lists]..insert(i.clamp(0, state.lists.length), l)));
  }

  void keep(String id, Kept k) => _set(state.copy(kept: {...state.kept, id: k}));
  void unkeep(String id) {
    final k = state.kept[id];
    if (k == null) return;
    _set(state.copy(kept: {...state.kept}..remove(id)));
    for (final f in [k.file, ?k.art]) {
      final x = _store.file('songs/$f');
      if (x.existsSync()) x.deleteSync();
    }
  }

  void nudge(String id, int by) {
    final n = (state.shift[id] ?? 0) + by;
    _set(state.copy(shift: {...state.shift, id: n}));
  }

  /// The music already on the phone. Each file finds the song it is, so a list
  /// brought from elsewhere plays from the phone where it can.
  int own(List<Song> files) {
    final songs = <String, Song>{};
    // Files that have gone since the last look are let go of.
    final there = {for (final f in files) f.at(From.file)!.id};
    for (final s in state.songs.values) {
      final f = s.at(From.file);
      if (f == null || f.license == 'picked' || there.contains(f.id)) {
        songs[s.id] = s;
      } else if (s.sources.length > 1) {
        songs[s.id] = s.without(From.file);
      }
    }
    final by = {for (final s in songs.values) if (s.at(From.file) != null) s.at(From.file)!.id: s.id};
    final frames = <String, List<String>>{};
    for (final s in songs.values) {
      for (final t in {s.title, for (final a in s.also) a.split('\t').first}) {
        frames.putIfAbsent(nameOf(t).frame, () => []).add(s.id);
      }
    }
    for (final f in files) {
      final src = f.at(From.file)!;
      if (by[src.id] != null) continue;
      final same = [...?frames[nameOf(f.title).frame]].where((id) => songs[id]!.at(From.file) == null && sameSong(songs[id]!, f)).firstOrNull;
      same == null ? songs[f.id] = f : songs[same] = songs[same]!.having(src);
    }
    _set(state.copy(songs: songs));
    return files.length;
  }
}
