import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/advice.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/match.dart';
import '../data/net.dart';
import '../data/places.dart';
import '../data/settings.dart';
import '../data/singers.dart';
import '../data/song.dart';
import '../data/video.dart';
import 'deck.dart';
import 'sound.dart';

/// Where a song has got to on its way to being heard.
enum Stage {
  idle,

  /// Looking for somewhere to play it from.
  finding,
  ready,

  /// Neither the whole song nor a piece of it was found, so the listener can
  /// point at it, if they care to.
  pick,

  /// It can't be played, for the reason in [Playing.why].
  stuck,
}

enum How { file, stream, video }

enum Why { offline, refused, gone, screen }

enum Again { no, all, one }

@immutable
class Playing {
  const Playing({
    this.queue = const [],
    this.at = 0,
    this.on = false,
    this.stage = Stage.idle,
    this.how,
    this.why,
    this.waiting = false,
    this.again = Again.no,
    this.before,
    this.name,
    this.sleep,
    this.sleepAfter = false,
  });

  final List<Song> queue;
  final int at;

  /// Whether it should be heard, even while it's still being found.
  final bool on;
  final Stage stage;
  final How? how;
  final Why? why;
  final bool waiting;
  final Again again;

  /// The queue as it was before it was shuffled.
  final List<Song>? before;

  /// What the queue came from: a playlist's name, say.
  final String? name;
  final DateTime? sleep;
  final bool sleepAfter;

  bool get shuffled => before != null;
  Song? get song => at < queue.length ? queue[at] : null;
  bool get video => stage == Stage.ready && how == How.video;

  bool get busy => stage == Stage.finding || stage == Stage.ready && waiting;

  Playing copy({
    List<Song>? queue,
    int? at,
    bool? on,
    Stage? stage,
    How? Function()? how,
    Why? Function()? why,
    bool? waiting,
    Again? again,
    List<Song>? Function()? before,
    String? Function()? name,
    DateTime? Function()? sleep,
    bool? sleepAfter,
  }) => Playing(
    queue: queue ?? this.queue,
    at: at ?? this.at,
    on: on ?? this.on,
    stage: stage ?? this.stage,
    how: how == null ? this.how : how(),
    why: why == null ? this.why : why(),
    waiting: waiting ?? this.waiting,
    again: again ?? this.again,
    before: before == null ? this.before : before(),
    name: name == null ? this.name : name(),
    sleep: sleep == null ? this.sleep : sleep(),
    sleepAfter: sleepAfter ?? this.sleepAfter,
  );
}

/// Where the song has got to. Kept apart from everything else, since it
/// changes several times a second.
class Clock {
  final at = ValueNotifier(Duration.zero);
  final of = ValueNotifier(Duration.zero);
  double get part => of.value == Duration.zero ? 0 : (at.value.inMilliseconds / of.value.inMilliseconds).clamp(0, 1);
}

final clockProvider = Provider<Clock>((_) => Clock());
final soundProvider = Provider<Voice>((_) => Sound());
final deckProvider = Provider<Voice>((_) => Deck());
final singersProvider = Provider<Singers>((_) => Singers(() => rootBundle.load('assets/singers.gz')));

/// One built into the app, if whoever builds it has one.
const _built = String.fromEnvironment('VIDEO_KEY');

/// Told of a song on the screen, before anybody taps it for nothing.
final hasProvider = FutureProvider.autoDispose.family<bool, Song>((ref, s) async {
  final p = ref.read(playerProvider.notifier);
  // What it asks of others can't be asked while this is being made.
  await null;
  return p.has(s);
}, retry: (_, _) => null);

final videoPlaceProvider = Provider<VideoPlace>(
  (ref) => VideoPlace(
    ref.watch(netProvider),
    singers: ref.watch(singersProvider),
    key: ref.watch(settingsProvider.select((s) => s.key)) ?? (_built.isEmpty ? null : _built),
  ),
);
final playerProvider = NotifierProvider<Player, Playing>(Player.new);

class Player extends Notifier<Playing> {
  int _ticket = 0;
  Voice? _voice, _last;
  bool _tapped = false;
  Duration _resume = Duration.zero;
  Timer? _sleep, _fade;

  /// Songs passed over in a row, so a queue of nothing playable ends.
  int _passed = 0;
  bool _away = false;

  /// When a song was cut off by the app going out of sight.
  DateTime? _cut;

  /// The song being heard, until it's been put down as heard or passed over.
  Song? _hearing;

  /// Why the last video for this song wouldn't play, and how many didn't.
  Why? _no;
  int _tries = 0;

  Clock get clock => ref.read(clockProvider);
  Voice get _sound => ref.read(soundProvider);
  Voice get _deck => ref.read(deckProvider);
  Librarian get _lib => ref.read(libraryProvider.notifier);

  @override
  Playing build() {
    for (final v in [_sound, _deck]) {
      final subs = [
        v.at.listen((t) => _mine(v) ? clock.at.value = t : null),
        v.length.listen((d) {
          if (_mine(v) && d != null && d > Duration.zero) clock.of.value = d;
        }),
        v.going.listen((g) {
          // Paused by a call, a headset pulled out, or a tap on the video.
          if (_mine(v) && g != state.on) state = state.copy(on: g);
        }),
        v.waiting.listen((w) => _mine(v) && w != state.waiting ? state = state.copy(waiting: w) : null),
        v.ended.listen((_) => _mine(v) ? _over() : null),
        v.failed.listen((e) => _mine(v) ? _broke(e) : null),
      ];
      ref.onDispose(() {
        for (final s in subs) {
          s.cancel();
        }
      });
    }
    ref.onDispose(() {
      _sleep?.cancel();
      _fade?.cancel();
    });
    final j = ref.read(storeProvider).read('queue');
    if (j is! Map) return const Playing();
    try {
      final q = [for (final s in j['queue'] as List) Song.of(s as Map)];
      if (q.isEmpty) return const Playing();
      _resume = Duration(milliseconds: j['ms'] as int);
      final at = (j['at'] as int).clamp(0, q.length - 1);
      clock
        ..at.value = _resume
        ..of.value = Duration(seconds: q[at].seconds);
      return Playing(queue: q, at: at, name: j['name'] as String?, again: Again.values.byName(j['again'] as String));
    } catch (_) {
      return const Playing();
    }
  }

  bool _mine(Voice v) => identical(v, _voice) && state.stage == Stage.ready;

  void save() {
    final p = state, ms = clock.at.value.inMilliseconds;
    ref.read(storeProvider).write('queue', () => {
      // A queue can be a whole library; what's near is what matters.
      'queue': [for (final s in p.queue.skip(max(0, p.at - 50)).take(300)) s.toJson()],
      'at': min(p.at, 50),
      'ms': ms,
      'name': p.name,
      'again': p.again.name,
    });
  }

  // ---- what the listener does

  /// Plays [songs] from [at], or from the first there's all of when nobody
  /// said where. Comes back once it's known how it went.
  Future<Stage> play(List<Song> songs, {int? at, String? name, bool shuffle = false}) {
    if (songs.isEmpty) return Future.value(state.stage);
    if (shuffle) {
      final mixed = [...songs]..shuffle();
      state = state.copy(queue: mixed, at: 0, before: () => songs, name: () => name);
    } else {
      state = state.copy(queue: songs, at: at ?? 0, before: () => null, name: () => name);
    }
    return _start(tapped: true, any: at == null);
  }

  Future<Stage> jump(int i) {
    state = state.copy(at: i.clamp(0, state.queue.length - 1));
    return _start(tapped: true);
  }

  Future<void> toggle() async {
    if (state.song == null) return;
    if (state.stage != Stage.ready) {
      if (state.stage == Stage.finding) {
        state = state.copy(on: !state.on);
        return;
      }
      await _start(from: _resume, tapped: true);
      return;
    }
    final on = !state.on;
    // Asked for from the lock screen, a video waits until it can be seen.
    if (on && _away && state.video) {
      _cut = DateTime.now();
      return;
    }
    state = state.copy(on: on);
    await (on ? _voice!.play() : _voice!.pause());
    if (!on) save();
  }

  Future<void> pause() async {
    if (state.on) await toggle();
  }

  Future<void> resume() async {
    if (!state.on) await toggle();
  }

  Future<void> next({bool tapped = true}) async {
    if (state.queue.isEmpty) return;
    // Songs like these come after the last one, unless it's told not to.
    final first = state.queue.first;
    while (state.at + 1 >= state.queue.length) {
      final n = state.queue.length;
      // The first of them will do, the rest can come while it plays.
      await Future.any([_grow(), _some.future]);
      // Something else was put on meanwhile.
      if (state.queue.firstOrNull != first) return;
      if (state.queue.length == n) break;
    }
    if (state.at + 1 < state.queue.length) {
      state = state.copy(at: state.at + 1);
    } else if (state.again == Again.all || tapped && state.queue.length > 1) {
      state = state.copy(at: 0);
    } else {
      // Nothing to go on to is no reason to stop what's playing.
      if (tapped && state.on) return;
      return _rest();
    }
    await _start(tapped: tapped, any: tapped);
  }

  Future<void> back() async {
    // Early in a song it means the one before; later on, from the top.
    if (state.at == 0 || clock.at.value > const Duration(seconds: 4)) return seek(Duration.zero);
    state = state.copy(at: state.at - 1);
    await _start(tapped: true, back: true);
  }

  Future<void> seek(Duration to) async {
    final max = clock.of.value;
    final t = to < Duration.zero ? Duration.zero : (max > Duration.zero && to > max ? max : to);
    clock.at.value = t;
    if (state.stage == Stage.ready) {
      await _voice!.seek(t);
    } else {
      _resume = t;
    }
  }

  void again() => _keep(state.copy(again: Again.values[(state.again.index + 1) % 3]));

  void shuffle() {
    final now = state.song;
    if (now == null) return;
    if (state.before case final before?) {
      final i = before.indexOf(now);
      return _keep(state.copy(queue: before, at: max(0, i), before: () => null));
    }
    final rest = [...state.queue]..removeAt(state.at);
    _keep(state.copy(queue: [now, ...rest..shuffle()], at: 0, before: () => state.queue));
  }

  void playNext(Song s) => _put(s, state.at + 1);
  void addLast(Iterable<Song> all) {
    if (state.queue.isEmpty) {
      unawaited(play(all.toList()));
      return;
    }
    _keep(state.copy(queue: [...state.queue, ...all], before: () => state.before == null ? null : [...state.before!, ...all]));
  }

  void _put(Song s, int i) {
    if (state.queue.isEmpty) {
      unawaited(play([s]));
      return;
    }
    _keep(state.copy(queue: [...state.queue]..insert(i, s), before: () => state.before == null ? null : [...state.before!, s]));
  }

  void remove(int i) {
    if (i == state.at || i < 0 || i >= state.queue.length) return;
    final s = state.queue[i];
    _keep(state.copy(
      queue: [...state.queue]..removeAt(i),
      at: i < state.at ? state.at - 1 : state.at,
      before: () => state.before == null ? null : ([...state.before!]..remove(s)),
    ));
  }

  void move(int from, int to) {
    final q = [...state.queue], s = q.removeAt(from);
    q.insert(to, s);
    var at = state.at;
    if (from == at) {
      at = to;
    } else {
      if (from < at) at--;
      if (to <= at) at++;
    }
    _keep(state.copy(queue: q, at: at));
  }

  void _keep(Playing p) {
    state = p;
    save();
  }

  /// The listener says which video [s] is, or which file.
  Future<void> settle(Song s, Source from) async {
    final song = _lib.remember(s).having(from);
    _lib.put(song);
    if (state.song != null && ref.read(libraryProvider).idOf(state.song!) == song.id) await _start(tapped: true);
  }

  /// Stops by itself after [d], or at the end of this song when null.
  void sleepIn(Duration? d, {bool after = false}) {
    _sleep?.cancel();
    _fade?.cancel();
    if (d != null) _sleep = Timer(d, _drift);
    state = state.copy(sleep: () => d == null ? null : DateTime.now().add(d), sleepAfter: after);
  }

  /// Goes quiet over a few seconds rather than all at once.
  void _drift() {
    var left = 24;
    _fade = Timer.periodic(const Duration(milliseconds: 250), (t) {
      left--;
      _voice?.volume(max(0, left / 24));
      if (left > 0) return;
      t.cancel();
      _cut = null;
      state = state.copy(sleep: () => null);
      pause().whenComplete(() => _voice?.volume(1));
    });
  }

  /// The app went out of sight, or came back.
  void away(bool gone) {
    _away = gone;
    if (gone) {
      save();
      ref.read(storeProvider).flush();
      // YouTube doesn't allow its videos to go on where they can't be seen.
      if (state.video && state.on) {
        unawaited(pause());
        _cut = DateTime.now();
      }
      return;
    }
    // Back before long, it goes on from where it was, with nothing to press.
    final cut = _cut;
    _cut = null;
    if (cut == null || state.on || DateTime.now().difference(cut) > const Duration(minutes: 15)) return;
    if (state.stage == Stage.ready || state.stage == Stage.stuck && state.why == Why.screen) unawaited(resume());
  }

  // ---- what happens then

  Future<Stage> _start({Duration from = Duration.zero, bool tapped = false, bool anew = true, bool any = false, bool back = false}) async {
    final ticket = ++_ticket;
    if (tapped) _passed = 0;
    if (anew) {
      _leave();
      _no = null;
      _tries = 0;
    }
    _tapped = tapped;
    _resume = from;
    final song = state.song;
    if (song == null) return state.stage;
    final old = _voice;
    _voice = null;
    clock
      ..at.value = from
      ..of.value = Duration(seconds: song.seconds);
    state = state.copy(stage: Stage.finding, on: true, how: () => null, why: () => null, waiting: false);
    if (old != null) unawaited(old.pause().catchError((_) {}));
    save();

    final known = _lib.remember(song);
    final (How, String)? way;
    try {
      way = await _way(known);
    } on NetTrouble catch (e) {
      if (ticket != _ticket) return state.stage;
      return _stuck(e.kind == Trouble.offline ? Why.offline : Why.gone, tapped);
    }
    if (ticket != _ticket || !ref.mounted) return state.stage;
    if (way == null) {
      if (!tapped && _away) return _stuck(Why.screen, tapped);
      // Left to itself it goes on to a song it has all of.
      if (!tapped && state.at + 1 < state.queue.length && ++_passed < state.queue.length) {
        state = state.copy(at: state.at + 1);
        return _start();
      }
      if (any || back) {
        final i = await _firstWhole(ticket, back: back);
        if (ticket != _ticket || !ref.mounted) return state.stage;
        if (i != null) {
          state = state.copy(at: i);
          return _start(tapped: true);
        }
      }
      if (_no case final why?) return _stuck(why, tapped);
      state = state.copy(stage: Stage.pick, on: false);
      // Whoever would rather have the next one shouldn't wait for it.
      unawaited(_ahead(ticket));
      return Stage.pick;
    }
    if (way.$1 != How.file && !ref.read(onlineProvider)) return _stuck(Why.offline, tapped);
    if (way.$1 == How.video && _away) return _stuck(Why.screen, tapped);
    final v = way.$1 == How.video ? _deck : _sound;
    _playing = way.$1 == How.video ? way.$2 : null;
    final on = state.on;
    await _use(v, way.$1, on: on);
    try {
      await v.load(way.$2, from: from, play: on);
    } catch (e) {
      if (ticket == _ticket) await _broke(e);
      return state.stage;
    }
    if (ticket != _ticket) return state.stage;
    if (state.stage == Stage.ready) {
      _passed = 0;
      _resume = Duration.zero;
      _lib.played(known);
      _hearing = known;
      unawaited(_ahead(ticket));
    }
    return state.stage;
  }

  /// The nearest song there's all of, when it's a list that was asked for and
  /// not this very song.
  Future<int?> _firstWhole(int ticket, {bool back = false}) async {
    final lib = ref.read(libraryProvider), q = state.queue;
    final near = [
      if (back) for (var i = state.at - 1; i >= 0; i--) i else for (var i = state.at + 1; i < q.length; i++) i,
    ];
    for (var n = 0; n < min(near.length, 40); n += 8) {
      final some = near.skip(n).take(8).toList();
      final ways = await Future.wait([for (final s in [for (final i in some) q[i]]) _way(lib.known(s)).then((w) => w, onError: (_) => null)]);
      if (ticket != _ticket || !ref.mounted) return null;
      final k = ways.indexWhere((w) => w != null && (w.$1 != How.video || !_away));
      if (k >= 0) return some[k];
    }
    return null;
  }

  /// Puts down how it went with the song that's being left.
  void _leave({bool end = false}) {
    final s = _hearing;
    _hearing = null;
    if (s == null) return;
    final part = clock.part, at = clock.at.value;
    if (end || part > .5) return _lib.heard(s, through: true);
    if (_voice != null && at > const Duration(seconds: 2) && at < const Duration(seconds: 40)) _lib.heard(s, through: false);
  }

  /// Finds the next song while this one plays, so that there's no gap.
  Future<void> _ahead(int ticket) async {
    final lib = ref.read(libraryProvider);
    for (var i = state.at + 1; i < min(state.queue.length, state.at + 7); i++) {
      try {
        if (await _way(lib.known(state.queue[i])) != null) return;
      } on NetTrouble {
        return;
      }
      if (ticket != _ticket || !ref.mounted) return;
    }
    if (state.at + 2 >= state.queue.length) await _grow();
  }

  Future<void>? _growing;

  /// Adds songs to the listener's taste that go with the ones playing, and only
  /// ones there's all of.
  Future<void> _grow() => _growing ??= _company().whenComplete(() => _growing = null);
  Future<void> _company() async {
    // One that was put on meanwhile needs company of its own.
    while (await _more() && ref.mounted && state.at + 2 >= state.queue.length) {}
  }

  var _some = Completer<void>();
  Future<bool> _more() async {
    if (state.again != Again.no || state.queue.isEmpty || !ref.read(settingsProvider).goOn) return false;
    var last = state.queue.last;
    final seeds = <Song>[];
    for (final s in state.queue.reversed.take(12)) {
      if (seeds.length < 3 && !seeds.any((x) => sameArtist(x.artist, s.artist))) seeds.add(s);
    }
    final loved = [for (final (n, _) in favourites(ref.read(libraryProvider), DateTime.now()).take(25)) n];
    final all = await Future.wait([
      for (final (i, s) in seeds.indexed) ref.read(placesProvider).like(s, close: i == 0, loved: loved).then((l) => l, onError: (_) => const <Song>[]),
    ]);
    if (!ref.mounted) return false;
    final lib = ref.read(libraryProvider), now = DateTime.now();
    var near = after(lib, seeds, all, now: now);
    final places = ref.read(placesProvider);
    if (all.every((l) => l.isEmpty)) {
      // Nobody knows what goes with this one, so it's down to taste.
      final some = await Future.wait([
        for (final (n, _) in favourites(lib, now).take(2))
          places.singer(n).then<List<Song>>((a) => a == null ? const [] : places.radio(a.id)).then((l) => l, onError: (_) => const <Song>[]),
      ]);
      if (!ref.mounted) return false;
      near = after(lib, seeds, some, now: now);
    }
    // With the phone locked, or no net, it's what can be heard that way.
    final dark = _away;
    if (dark) near = [for (final s in near) if (_held(lib.known(s)) != null) s];
    if (dark || near.isEmpty) {
      near = [...near, ...[for (final s in lib.songs.values) if (lib.offline(s)) s]..shuffle()];
      if (dark && near.length < 10) near.addAll(await places.given().then((l) => l, onError: (_) => const <Song>[]));
      if (!ref.mounted) return false;
    }
    bool fresh(Song s) {
      final n = lib.counts[lib.idOf(s)];
      return (n == null || n.skips <= n.plays) && !state.queue.any((q) => q.id == s.id || sameSong(q, s)) && !lib.recent.take(30).contains(lib.idOf(s));
    }

    final wanted = spread([for (final s in gather(const [], near)) if (fresh(s)) lib.known(s)], most: 3), ready = <Song>[];
    var got = 0;
    for (var i = 0; i < min(wanted.length, 48) && got < 10; i += 4) {
      // A dozen in a row that can't be had: somebody's waiting, so it's what's
      // sure to play.
      if (i == 12 && got == 0 && ready.isEmpty && await _sure(last)) return false;
      final four = wanted.skip(i).take(4).toList();
      final ways = await Future.wait([for (final s in four) _way(s).then((w) => w, onError: (_) => null)]);
      if (!ref.mounted) return false;
      ready.addAll([for (final (k, w) in ways.indexed) if (w != null && (w.$1 != How.video || !_away)) four[k]]);
      // Nobody twice running. Whoever's left over waits for the next ones.
      final out = <Song>[];
      for (var before = state.queue.lastOrNull; before != null; before = out.last) {
        final k = ready.indexWhere((s) => !sameArtist(s.artist, before!.artist));
        if (k < 0) break;
        out.add(ready.removeAt(k));
      }
      if (state.queue.isEmpty || state.again != Again.no) return false;
      if (state.queue.last != last) return true;
      if (out.isEmpty) continue;
      got += out.length;
      last = out.last;
      _keep(state.copy(queue: [...state.queue, ...out], before: () => state.before == null ? null : [...state.before!, ...out]));
      final told = _some;
      _some = Completer();
      told.complete();
    }
    // A singer nobody is like, or a phone with one singer's songs on it.
    if (got == 0 && ready.isNotEmpty) {
      _keep(state.copy(queue: [...state.queue, ...ready], before: () => state.before == null ? null : [...state.before!, ...ready]));
    } else if (got == 0) {
      await _sure(last);
    }
    return false;
  }

  /// When none of what goes with [last] can be had: what's on the phone, and
  /// more by the same singer from whoever gives it away. True when there's any.
  Future<bool> _sure(Song last) async {
    final more = await ref.read(placesProvider).audius(last.artist).then((l) => l, onError: (_) => const <Song>[]);
    if (!ref.mounted || state.queue.isEmpty || state.queue.last != last || state.again != Again.no) return false;
    final lib = ref.read(libraryProvider), lately = lib.recent.take(5).toSet();
    final all = [
      for (final s in gather(const [], [
        ...[for (final s in lib.songs.values) if (lib.offline(s)) s]..shuffle(),
        ...more.where((s) => sameArtist(s.artist, last.artist)),
      ]))
        if (!state.queue.any((q) => q.id == s.id || sameSong(q, s)) && _held(lib.known(s)) != null) lib.known(s),
    ];
    // What was only just heard comes last.
    final out = [...all.where((s) => !lately.contains(lib.idOf(s))), ...all.where((s) => lately.contains(lib.idOf(s)))].take(10).toList();
    if (out.isEmpty) return false;
    _keep(state.copy(queue: [...state.queue, ...out], before: () => state.before == null ? null : [...state.before!, ...out]));
    return true;
  }

  /// Whether there's all of [s] to be had. No answer, when it can't be asked,
  /// isn't a no.
  Future<bool> has(Song s) async {
    final k = ref.read(libraryProvider).known(s);
    if (_held(k) != null || k.at(From.youtube) != null) return true;
    try {
      return await ref.read(videoPlaceProvider).find(k, not: _bad) != null;
    } catch (_) {
      return true;
    }
  }

  Future<void> _use(Voice v, How how, {bool on = true}) async {
    if (_last case final l? when !identical(l, v)) unawaited(l.stop().catchError((_) {}));
    _voice = _last = v;
    state = state.copy(stage: Stage.ready, how: () => how, why: () => null, on: on, waiting: true);
  }

  /// The best there is: a copy here, the listener's own file, the whole song
  /// from whoever gives it, and then its video.
  Future<(How, String)?> _way(Song s) async {
    if (_held(s) case final h?) return h;
    final y = s.at(From.youtube);
    final today = DateTime.now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final good = y != null && !_bad.contains(y.id);
    if (good && (y.matched == null || today - y.matched! < 30)) return (How.video, y.id);
    final found = await ref.read(videoPlaceProvider).find(s, not: _bad);
    if (found == null) return good ? (How.video, y.id) : null;
    // One the listener chose stays theirs, even while it won't play.
    if (y != null && y.matched == null) return (How.video, found.id);
    _lib.put(_lib.remember(s).having(found));
    return (How.video, found.id);
  }

  /// How [s] plays without a video, which means with the phone locked too.
  (How, String)? _held(Song s) {
    final same = [s, ..._twins(s)];
    for (final x in same) {
      if (_file(x) case final f?) return (How.file, f);
    }
    for (final x in same) {
      if (x.whole case final w?) return (How.stream, w.url!);
    }
    return null;
  }

  String? _file(Song s) {
    if (ref.read(libraryProvider).copyOf(s) case final kept?) {
      final f = ref.read(storeProvider).file('songs/${kept.file}');
      if (f.existsSync()) return f.absolute.path;
      _lib.unkeep(s.id);
    }
    final f = s.at(From.file)?.url;
    return f != null && (!f.startsWith('/') || File(f).existsSync()) ? f : null;
  }

  /// The same song where it's known under another name, so that a video is only
  /// played when there's nothing else.
  List<Song> _twins(Song s) {
    final lib = ref.read(libraryProvider);
    if (!identical(lib.songs, _songs) || !identical(lib.kept, _kept)) {
      _songs = lib.songs;
      _kept = lib.kept;
      _own = {};
      for (final x in lib.songs.values) {
        if (x.whole == null && x.at(From.file) == null && !lib.kept.containsKey(x.id)) continue;
        (_own[_frames[x.title] ??= nameOf(x.title).frame] ??= []).add(x);
      }
    }
    if (_own.isEmpty) return const [];
    return [for (final x in _own[_frames[s.title] ??= nameOf(s.title).frame] ?? const <Song>[]) if (x.id != s.id && _surely(x, s)) x];
  }

  /// A search may take two songs for one and little is lost. Here the wrong one
  /// would be heard, so the names have to be the same to the letter, or the same
  /// in the other alphabet with the same length.
  bool _surely(Song a, Song b) {
    if (!sameSong(a, b)) return false;
    final n = nameOf(a.title), m = nameOf(b.title);
    return a.isrc != null && a.isrc == b.isrc ||
        n.letters == m.letters ||
        isArabic(n.letters) != isArabic(m.letters) && n.frame.length > 3 && a.seconds > 0 && (a.seconds - b.seconds).abs() < 4;
  }

  Map<String, Song>? _songs;
  Map<String, Kept>? _kept;
  var _own = <String, List<Song>>{};
  final _frames = <String, String>{};

  /// Videos that wouldn't play.
  final _bad = <String>{};
  String? _playing;

  Future<Stage> _stuck(Why why, bool tapped) async {
    state = state.copy(stage: Stage.stuck, on: false, why: () => why);
    if (why == Why.screen) _cut = DateTime.now();
    // Nobody is looking, so the music goes on with whatever can be played.
    if (!tapped && ++_passed < state.queue.length) {
      final lib = ref.read(libraryProvider);
      for (var i = state.at + 1; i < state.queue.length; i++) {
        final way = _held(lib.known(state.queue[i]));
        if (way != null && (why != Why.offline || way.$1 == How.file)) {
          state = state.copy(at: i);
          return _start();
        }
      }
    }
    return state.stage;
  }

  Future<void> _broke(Object e) async {
    final why = switch (e) {
      DeckRefusal(code: 101 || 150 || 152 || 153) => Why.refused,
      DeckRefusal(code: 100 || 2 || 5) => Why.gone,
      DeckRefusal() => Why.offline,
      _ => state.how == How.file ? Why.gone : Why.offline,
    };
    _resume = clock.at.value;
    _voice = null;
    final s = state.song;
    // Another is tried by itself. It's not for the listener to hear about.
    if (s != null && state.how == How.video && why != Why.offline) {
      if (_playing case final id?) _bad.add(id);
      final k = ref.read(libraryProvider).known(s);
      if (k.at(From.youtube)?.matched != null) _lib.put(k.without(From.youtube));
      _no = why;
      _resume = Duration.zero;
      _hearing = null;
      if (++_tries < 5) {
        await _start(tapped: _tapped, anew: false);
        return;
      }
    }
    await _stuck(why, _tapped && !_away);
  }

  Future<void> _over() async {
    _leave(end: true);
    if (state.sleepAfter) {
      state = state.copy(sleepAfter: false);
      return _rest();
    }
    if (state.again == Again.one) {
      await seek(Duration.zero);
      return _voice?.play();
    }
    await next(tapped: false);
  }

  Future<void> _rest() async {
    _leave();
    final v = _voice;
    _voice = null;
    _ticket++;
    _resume = Duration.zero;
    clock.at.value = Duration.zero;
    state = state.copy(stage: Stage.idle, on: false, how: () => null);
    save();
    await v?.stop();
  }

  Future<void> stop() => _rest();
}
