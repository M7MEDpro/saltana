import 'dart:math';

import 'library.dart';
import 'match.dart';
import 'net.dart';
import 'places.dart';
import 'song.dart';

/// What to play next, worked out here on the phone from what's been played,
/// finished, skipped and hearted. None of that is sent to anybody: only the
/// singers' names go out, in the same questions a search would ask.
class Advice {
  const Advice({this.forYou = const [], this.mixes = const [], this.singers = const [], this.fresh = const []});
  final List<Song> forYou;
  final List<Mix> mixes;
  final List<Artist> singers;
  final List<Album> fresh;
  bool get empty => forYou.isEmpty && mixes.isEmpty && singers.isEmpty && fresh.isEmpty;

  Map<String, dynamic> toJson() => {
    'forYou': [for (final s in forYou) s.toJson()],
    'mixes': [for (final m in mixes) {'name': m.name, 'songs': [for (final s in m.songs) s.toJson()]}],
    'singers': [for (final a in singers) {'id': a.id, 'name': a.name, 'art': ?a.art}],
    'fresh': [for (final a in fresh) {'id': a.id, 'title': a.title, 'artist': a.artist, 'art': ?a.art, 'year': ?a.year}],
  };
  factory Advice.of(Map j) {
    List<Song> songs(Object? l) => [for (final s in l! as List) Song.of(s as Map)];
    return Advice(
      forYou: songs(j['forYou']),
      mixes: [for (final m in j['mixes'] as List) Mix((m as Map)['name'] as String, songs(m['songs']))],
      singers: [for (final a in j['singers'] as List) Artist((a as Map)['id'] as String, a['name'] as String, a['art'] as String?)],
      fresh: [for (final a in j['fresh'] as List) Album((a as Map)['id'] as String, a['title'] as String, a['artist'] as String, a['art'] as String?, year: a['year'] as String?)],
    );
  }
}

/// A listener's singer, and others like them.
class Mix {
  const Mix(this.name, this.songs);
  final String name;
  final List<Song> songs;
}

/// How much [s] is liked, going by what's been done with it.
double fondness(Library l, Song s, DateTime now) {
  final id = l.idOf(s), n = l.counts[id];
  var x = 0.0;
  if (l.liked.contains(id)) x += 3;
  if (l.lists.any((p) => p.songs.contains(id))) x += 1;
  if (n != null) {
    // Last month's favourite counts for half of this month's.
    final days = max(0, now.millisecondsSinceEpoch ~/ 86400000 - n.day);
    x += (min(n.plays, 8) * .8 - n.skips * .9) * pow(.5, days / 30);
  }
  return x;
}

/// The singers that come out of that, best first.
List<(String, double)> favourites(Library l, DateTime now) {
  final by = <String, double>{}, name = <String, String>{};
  void add(String who, double x) {
    final k = bones(who).length > 2 ? bones(who) : plain(who);
    if (k.isEmpty) return;
    name.putIfAbsent(k, () => who);
    by.update(k, (v) => v + x, ifAbsent: () => x);
  }

  for (final a in l.stars) {
    add(a.name, 6);
  }
  final ids = {...l.liked, ...l.counts.keys, for (final p in l.lists) ...p.songs};
  for (final s in l.of(ids)) {
    final x = fondness(l, s, now);
    for (final (i, who) in people(s.artist).take(2).indexed) {
      add(who, x / (i + 1));
    }
  }
  final all = [
    for (final e in by.entries)
      // Forty songs by one singer say more than ten do, but not four times more.
      if (e.value > .5) (name[e.key]!, sqrt(e.value)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return all;
}

/// Puts songs from several singers' stations in one order: how much the singer
/// is liked, how high the station has it, and how many stations have it.
/// Nothing that's known already, and nobody who keeps being skipped.
List<Song> blend(Library l, List<(double, List<Song>)> stations, {required int seed, required DateTime now, int most = 2}) {
  final score = <String, double>{}, by = <String, Song>{}, dice = Random(seed);
  final tired = <String, int>{};
  for (final e in l.counts.entries) {
    final s = l.songs[e.key];
    if (s != null && e.value.skips > e.value.plays) tired.update(bones(s.artist), (n) => n + 1, ifAbsent: () => 1);
  }
  for (final (love, songs) in stations) {
    for (final (i, s) in songs.indexed) {
      final id = l.idOf(s), n = l.counts[id];
      if (l.likes(s) || n != null && (n.plays > 1 || n.skips > 0)) continue;
      by.putIfAbsent(s.id, () => s);
      final x = love * (1 / (1 + i * .06)) + s.weight * .4 - (tired[bones(s.artist)] ?? 0) * .6;
      score.update(s.id, (v) => v + x, ifAbsent: () => x + dice.nextDouble() * .5);
    }
  }
  final order = score.keys.toList()..sort((a, b) => score[b]!.compareTo(score[a]!));
  return spread(gather(const [], [for (final id in order) if (score[id]! > 0) by[id]!]), most: most);
}

/// What comes after a song, best first. [near] are the songs that go with it,
/// and among those it's the listener's own taste that decides: the singers they
/// love move up, the ones they skip move down, and the songs they love
/// themselves come back now and then.
List<Song> after(Library l, List<Song> seeds, List<List<Song>> near, {required DateTime now}) {
  String who(String a) => bones(people(a).firstOrNull ?? a);
  final top = favourites(l, now), most = top.firstOrNull?.$2 ?? 1, love = {for (final (n, x) in top) bones(n): x / most};
  final tired = <String, int>{}, score = <String, double>{}, by = <String, Song>{};
  for (final e in l.counts.entries) {
    final s = l.songs[e.key];
    if (s != null && e.value.skips > e.value.plays) tired.update(who(s.artist), (n) => n + 1, ifAbsent: () => 1);
  }
  double taste(Song s) => (love[who(s.artist)] ?? 0) * .8 - (tired[who(s.artist)] ?? 0) * .5;
  for (final list in near) {
    for (final (i, x) in list.indexed) {
      final s = l.known(x);
      by.putIfAbsent(s.id, () => s);
      score.update(s.id, (v) => v + .4, ifAbsent: () => 1 / (1 + i * .05) + taste(s) + fondness(l, s, now).clamp(-1, 1) * .3);
    }
  }
  final around = {for (final s in [...seeds, ...by.values]) who(s.artist)};
  final loved = [
    for (final s in l.of({...l.liked, ...l.counts.keys}))
      if (!by.containsKey(s.id) && around.contains(who(s.artist)) && fondness(l, s, now) > .5) (s, fondness(l, s, now)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final others = by.keys.toList()..sort((a, b) => score[b]!.compareTo(score[a]!));
  // One that's known to be loved for every three that may be new.
  final all = <Song>[];
  for (var i = 0; i < others.length || i < loved.length * 3; i++) {
    if (i < others.length) all.add(by[others[i]]!);
    if (i % 3 == 2 && i ~/ 3 < loved.length) all.add(loved[i ~/ 3].$1);
  }
  return all;
}

/// Everything the home page suggests, made once a day.
Future<Advice> advise(Places p, Library l, {DateTime? now}) async {
  final at = now ?? DateTime.now(), day = at.millisecondsSinceEpoch ~/ 86400000;
  final top = favourites(l, at).take(6).toList();
  if (top.isEmpty) return const Advice();
  Future<T> or<T>(Future<T> f, T other) => f.then((x) => x, onError: (Object e) => e is NetTrouble && e.kind == Trouble.offline ? throw e : other);

  final who = await Future.wait([for (final (n, _) in top) or(p.singer(n), null)]);
  final known = [for (final (i, a) in who.indexed) if (a != null) (a, top[i].$2)];
  final (radios, nears, records) = await (
    Future.wait([for (final (a, _) in known) or(p.radio(a.id), const <Song>[])]),
    Future.wait([for (final (a, _) in known.take(4)) or(p.near(a.id), const <Artist>[])]),
    Future.wait([for (final (a, _) in known) or(p.records(a), const <Album>[])]),
  ).wait;

  final mixes = <Mix>[];
  for (final (i, (a, _)) in known.take(4).indexed) {
    if (radios[i].length < 8) continue;
    // Theirs that are loved already, among others that aren't known yet.
    final mine = [for (final s in l.of({...l.liked, ...l.counts.keys})) if (sameArtist(s.artist, a.name) && fondness(l, s, at) > 0) s]..shuffle(Random(day + i));
    final other = [...radios[i]]..shuffle(Random(day * 7 + i));
    final all = <Song>[];
    for (var k = 0; k < other.length; k++) {
      all.add(other[k]);
      if (k.isOdd && k ~/ 2 < min(mine.length, 8)) all.add(mine[k ~/ 2]);
    }
    mixes.add(Mix(a.name, spread(gather(const [], all), most: 8).take(40).toList()));
  }

  final have = {for (final (n, _) in favourites(l, at)) bones(n)}, votes = <String, (Artist, double)>{};
  for (final (i, list) in nears.indexed) {
    for (final (k, a) in list.indexed) {
      if (have.contains(bones(a.name))) continue;
      final x = known[i].$2 / (1 + k * .15);
      votes.update(a.id, (v) => (v.$1, v.$2 + x), ifAbsent: () => (a, x));
    }
  }
  final singers = votes.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));

  final fresh = [
    for (final list in records)
      for (final a in list)
        if (a.out != null && at.difference(a.out!).inDays < 150 && !a.out!.isAfter(at)) a,
  ]..sort((a, b) => b.out!.compareTo(a.out!));

  return Advice(
    forYou: blend(l, [for (final (i, (_, love)) in known.indexed) (love, radios[i])], seed: day, now: at).take(40).toList(),
    mixes: mixes,
    singers: [for (final (a, _) in singers.take(12)) a],
    fresh: fresh.take(12).toList(),
  );
}
