import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/held.dart';
import '../core/icons.dart';
import '../core/motion.dart';
import '../core/page.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/advice.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/match.dart';
import '../data/newer.dart';
import '../data/song.dart';
import '../data/store.dart';
import '../player/player.dart';
import '../version.dart' as at;
import 'actions.dart';
import 'bring.dart';
import 'library.dart';
import 'lists.dart';
import 'search.dart';
import 'settings.dart';
import 'shell.dart';
import 'song_sheet.dart';

/// Shown at once from last time, then made new, so opening the app never means
/// looking at nothing.
final chartProvider = StreamProvider<List<Song>>((ref) async* {
  final store = ref.read(storeProvider), was = store.read('chart'), place = ref.read(countryProvider);
  var old = const <Song>[];
  if (was is Map && was['place'] == place) {
    old = readable(was['songs'], (s) => Song.of(s as Map));
    if (old.isNotEmpty) yield old;
  }
  try {
    final now = await ref.read(placesProvider).chart();
    if (now.isEmpty) return;
    // Only what plays at a tap, in the order of the chart.
    var some = const <Song>[];
    await for (final l in ref.read(videoPlaceProvider).whole(now, most: now.length)) {
      some = l;
      if (old.isEmpty) yield l;
    }
    if (some.isEmpty) {
      if (old.isEmpty) yield now;
      return;
    }
    final has = {for (final s in some) s.id: s}, all = [for (final s in now) ?has[s.id]];
    store.write('chart', () => {'place': place, 'songs': [for (final s in all) s.toJson()]});
    // What's being looked at doesn't move about.
    if (old.isNotEmpty) yield all;
  } catch (_) {
    if (old.isEmpty) rethrow;
  }
}, retry: (_, _) => null);

final givenProvider = FutureProvider<List<Song>>((ref) => ref.read(placesProvider).given(), retry: (_, _) => null);
final likeProvider = FutureProvider.family<List<Song>, String>((ref, id) async {
  final s = ref.read(libraryProvider).songs[id];
  return s == null || s.artist.isEmpty ? const [] : ref.read(placesProvider).like(s);
}, retry: (_, _) => null);

/// What's suggested, made anew each day and shown at once from last time. The
/// first few things a new listener likes count straight away.
final adviceProvider = StreamProvider<Advice>((ref) async* {
  final n = ref.watch(libraryProvider.select((l) => min(4, l.liked.length + l.stars.length + l.counts.length)));
  final store = ref.read(storeProvider), was = store.read('advice'), day = DateTime.now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  var old = const Advice();
  if (was is Map) {
    try {
      old = Advice.of(was['what'] as Map);
      if (!old.empty) yield old;
      if (was['day'] == day && was['n'] == n) return;
    } catch (_) {
      // From another version. It's made again below.
    }
  }
  if (n == 0) return;
  try {
    final lib = ref.read(libraryProvider), video = ref.read(videoPlaceProvider);
    var now = await advise(ref.read(placesProvider), lib);
    if (now.empty) return;
    // It isn't much of a suggestion if it has to be looked for.
    final all = now.forYou.map(lib.known).toList();
    final whole = await video.whole(all, most: 20).fold(const <Song>[], (_, l) => l);
    now = Advice(forYou: whole.length < 6 ? all : whole, mixes: now.mixes, singers: now.singers, fresh: now.fresh);
    store.write('advice', () => {'day': day, 'n': n, 'what': now.toJson()});
    yield now;
  } catch (_) {
    if (old.empty) rethrow;
  }
}, retry: (_, _) => null);

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<Home> {
  /// How far it's been pulled down, which is how long the letter is held.
  final _pull = ValueNotifier(0.0);
  bool _again = false;

  /// Settled once a visit, so the row doesn't change under a finger.
  late final _from = ref.read(libraryProvider).recent.firstOrNull;

  /// Nobody we know anything about yet, so they're asked, for as long as this
  /// visit lasts.
  late final _new = () {
    final l = ref.read(libraryProvider);
    return l.stars.isEmpty && l.liked.length + l.counts.length < 4;
  }();

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_again) return;
    setState(() => _again = true);
    ref
      ..invalidate(chartProvider)
      ..invalidate(adviceProvider)
      ..invalidate(givenProvider);
    await Future.wait([
      ref.read(chartProvider.future).then((_) {}, onError: (_) {}),
      Future<void>.delayed(const Duration(milliseconds: 700)),
    ]);
    if (mounted) setState(() => _again = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = context.w, s = context.skin, pad = MediaQuery.paddingOf(context), lib = ref.watch(libraryProvider);
    final chart = ref.watch(chartProvider), top = chart.value ?? const <Song>[], given = ref.watch(givenProvider).value ?? const <Song>[];
    final advice = ref.watch(adviceProvider).value ?? const Advice();
    final close = _from == null || advice.forYou.length > 3 ? const <Song>[] : ref.watch(likeProvider(_from)).value ?? const <Song>[];
    final open = ref.read(tabProvider.notifier).open;
    final here = [for (final x in lib.songs.values) if (lib.offline(x)) x];
    final country = ref.watch(countryProvider);

    // What's gone back to most days, two taps away at most.
    final tiles = <(Widget, String, VoidCallback)>[
      if (lib.liked.isNotEmpty || lib.recent.isNotEmpty || lib.lists.isNotEmpty) (const LikedTile(size: 56, radius: 0), w.liked, () => open(const ListPage(null))),
      if (here.isNotEmpty) (Container(width: 56, height: 56, color: s.ink, alignment: Alignment.center, child: Glyph(Ic.phone, color: s.ground, size: 25)), w.onPhone, () => _toPhone()),
      for (final l in lib.lists) (Mosaic(lib.of(l.songs), size: 56, radius: 0, art: l.art), l.name, () => open(ListPage(l.id))),
    ].take(4).toList();
    final recent = lib.of(lib.recent.take(12));
    for (final (i, x) in recent.indexed) {
      if (tiles.length >= 6) break;
      tiles.add((Cover(x, size: 56, radius: 0), x.title, () => playOne(ref, recent, i, name: w.recent)));
    }
    if (tiles.length.isOdd) tiles.removeLast();

    return ColoredBox(
      color: s.ground,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
          final over = n.metrics.minScrollExtent - n.metrics.pixels;
          _pull.value = over.clamp(0, 120).toDouble();
          if (n is ScrollUpdateNotification && n.dragDetails == null && over > 60) unawaited(_refresh());
          return false;
        },
        child: Stack(
          children: [
            CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: 20, end: 8, top: pad.top + 6, bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _pull,
                      builder: (_, pull, _) => TweenAnimationBuilder<double>(
                        tween: Tween(end: 1 + (_again ? 3 : pull / 26)),
                        duration: Duration(milliseconds: _again ? 700 : 120),
                        curve: easeOut,
                        builder: (_, h, _) => Padding(padding: const EdgeInsets.only(top: 6), child: Wordmark(size: 26, hold: h)),
                      ),
                    ),
                    IconTap(Ic.tune, label: w.settings, onTap: () => open(const SettingsPage())),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: Press(
                  onTap: () => ref.read(askProvider.notifier).ask(),
                  label: w.ask,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 50),
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                    decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(12)),
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          Glyph(Ic.find, size: 22, color: s.soft),
                          const SizedBox(width: 11),
                          Expanded(child: Text(w.ask, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(16, color: s.soft))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (ref.watch(newerProvider).value case final v?)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(12)),
                    child: PlainRow(
                      title: w.newer(v),
                      sub: w.newerSub,
                      onTap: () => unawaited(ref.read(phoneProvider).open('${at.home}/releases/latest').catchError((_) {})),
                      end: IconTap(Ic.x, label: w.hush, size: 20, color: s.soft, onTap: ref.read(newerProvider.notifier).hush),
                    ),
                  ),
                ),
              ),
            if (tiles.isEmpty)
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    _Start(Ic.link, w.startLink, w.startLinkSub, () => open(const BringPage())),
                    _Start(Ic.phone, w.startPhone, w.startPhoneSub, () => unawaited(findMine(context, ref))),
                  ],
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  itemCount: tiles.length ~/ 2,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(children: [Expanded(child: _Tile(tiles[i * 2])), const SizedBox(width: 9), Expanded(child: _Tile(tiles[i * 2 + 1]))]),
                  ),
                ),
              ),
            // Its place is kept from the start, so that nothing is pushed down
            // from under a finger when it comes.
            if (_new && (top.length > 10 || chart.isLoading)) ...[
              SliverToBoxAdapter(child: Heading(w.whoLike, top: 18)),
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(w.whoLikeSub, style: tx(14.5, color: s.soft)))),
              SliverToBoxAdapter(child: _Who(top.length > 10 ? top : const [])),
            ],
            if (advice.forYou.length > 3) ...[
              SliverToBoxAdapter(child: Heading(w.forYou, top: 18)),
              SliverToBoxAdapter(child: _shelf(advice.forYou, w.forYou)),
            ],
            if (advice.mixes.isNotEmpty) ...[
              SliverToBoxAdapter(child: Heading(w.mixes)),
              SliverToBoxAdapter(
                child: Shelf([
                  for (final m in advice.mixes)
                    (coverOf(ref, m.songs.firstWhere((x) => sameArtist(x.artist, m.name), orElse: () => m.songs.first)), w.mixOf(m.name), _names(m), () => open(SongsPage(title: w.mixOf(m.name), songs: AsyncData(m.songs)))),
                ]),
              ),
            ],
            if (close.length > 3) ...[
              SliverToBoxAdapter(child: Heading(w.like1(lib.songs[_from]?.title ?? ''), top: 18)),
              SliverToBoxAdapter(child: _shelf(close, w.similar)),
            ],
            SliverToBoxAdapter(child: Heading(w.chart(country), top: 18)),
            if (top.isEmpty)
              SliverToBoxAdapter(
                child: chart.isLoading
                    ? const Waiting(top: 50)
                    : here.isNotEmpty
                    ? Empty(title: w.offlineTitle, sub: w.offlineHome, action: w.showOffline, onTap: _toPhone)
                    : Empty(title: w.noChart, sub: w.cantReach, action: w.retry, onTap: _refresh),
              )
            else ...[
              SliverList.builder(
                itemCount: top.length.clamp(0, 10),
                itemBuilder: (_, i) => Settle(
                  i: i,
                  child: SongRow(top[i], onTap: () => playOne(ref, top, i, name: w.chart(country)), onMore: () => openSong(context, ref, top[i])),
                ),
              ),
              if (top.length > 10)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Btn(w.allChart, tight: true, onTap: () => open(const ChartPage())),
                  ),
                ),
            ],
            if (advice.fresh.isNotEmpty) ...[
              SliverToBoxAdapter(child: Heading(w.freshOf)),
              SliverToBoxAdapter(child: Shelf([for (final a in advice.fresh) (pictureOf(ref, a.art), a.title, a.artist, () => open(AlbumPage(a)))])),
            ],
            if (advice.singers.length > 2) ...[
              SliverToBoxAdapter(child: Heading(w.mayLike)),
              SliverToBoxAdapter(child: singersShelf(ref, advice.singers)),
            ],
            if (given.length > 3) ...[
              SliverToBoxAdapter(child: Heading(w.given)),
              SliverToBoxAdapter(child: _shelf(given.take(30).toList(), w.given)),
            ],
            SliverToBoxAdapter(child: SizedBox(height: pad.bottom + 20)),
          ],
        ),
            // The clock and the battery stay readable over whatever goes by.
            Positioned(top: 0, left: 0, right: 0, height: pad.top, child: ColoredBox(color: s.ground)),
          ],
        ),
      ),
    );
  }

  /// Who else is in a mix.
  String _names(Mix m) {
    final seen = <String>{};
    return [for (final x in m.songs) if (people(x.artist).firstOrNull case final who? when !sameArtist(who, m.name) && seen.add(who)) who].take(3).join(context.w.arabic ? '، ' : ', ');
  }

  Widget _shelf(List<Song> all, String name) => Shelf([for (final (i, x) in all.indexed) (coverOf(ref, x), x.title, x.artist, () => unawaited(playAll(ref, all, at: i, name: name)))]);

  void _toPhone() {
    ref.read(shelfProvider.notifier).to(3);
    ref.read(tabProvider.notifier).to(2);
  }
}

class ChartPage extends ConsumerWidget {
  const ChartPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, all = ref.watch(chartProvider).value ?? const <Song>[], name = w.chart(ref.watch(countryProvider));
    return Sheaf(
      title: name,
      after: 40,
      slivers: [
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 16), child: Text(name, style: tx(27, weight: 700, color: context.skin.ink)))),
        SliverToBoxAdapter(child: PlayRow(onPlay: () => playAll(ref, all, name: name), onMix: () => playAll(ref, all, name: name, shuffle: true))),
        SliverList.builder(
          itemCount: all.length,
          itemBuilder: (_, i) => SongRow(all[i], onTap: () => playOne(ref, all, i, name: name), onMore: () => openSong(context, ref, all[i])),
        ),
      ],
    );
  }
}

/// The singers everybody's listening to, to choose from.
class _Who extends ConsumerWidget {
  const _Who(this.top);
  final List<Song> top;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin, lib = ref.watch(libraryProvider), by = <String, Song>{};
    for (final x in top) {
      final who = people(x.artist).firstOrNull;
      if (who != null && !by.keys.any((k) => sameArtist(k, who))) by[who] = x;
    }
    final all = by.entries.take(24).toList(), scale = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: 96 + 12 + scale.scale(14.5) * 1.4 + 6,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: all.isEmpty ? 5 : all.length,
        itemBuilder: (_, i) {
          if (all.isEmpty) return const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: Align(alignment: Alignment.topCenter, child: Pic(null, size: 96, radius: 48, icon: Ic.singer)));
          final e = all[i], on = lib.isStar(e.key);
          return Press(
            onTap: () => ref.read(libraryProvider.notifier).star(Artist('', e.key, e.value.art)),
            label: e.key,
            on: on,
            buzz: true,
            child: Container(
              width: 108,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Stack(
                      children: [
                        AnimatedOpacity(opacity: on ? .55 : 1, duration: const Duration(milliseconds: 180), child: Pic(coverOf(ref, e.value), size: 96, radius: 48, icon: Ic.singer)),
                        PositionedDirectional(
                          end: 0,
                          bottom: 0,
                          child: AnimatedScale(
                            scale: on ? 1 : 0,
                            duration: Duration(milliseconds: reduceMotion(context) ? 1 : 260),
                            curve: Curves.easeOutBack,
                            child: Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: s.accent, shape: BoxShape.circle),
                              child: Glyph(Ic.heartOn, size: 17, color: s.onAccent),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: tx(14.5, weight: 600, color: s.ink, height: 1.35)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.it);
  final (Widget, String, VoidCallback) it;
  @override
  Widget build(BuildContext context) => Press(
    onTap: it.$3,
    label: it.$2,
    child: Container(
      height: 56,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: context.skin.raised, borderRadius: BorderRadius.circular(8)),
      child: ExcludeSemantics(
        child: Row(
          children: [
            it.$1,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Named(it.$2, lines: 2, scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2), style: tx(14.5, weight: 600, color: context.skin.ink, height: 1.25)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The two ways in for somebody who already has music somewhere.
class _Start extends StatelessWidget {
  const _Start(this.icon, this.title, this.sub, this.onTap);
  final String icon, title, sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 9),
      child: Press(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(15, 13, 12, 13),
          decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Glyph(icon, size: 25, color: s.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: tx(16, weight: 600, color: s.ink, height: 1.35)),
                    Text(sub, style: tx(14, color: s.soft)),
                  ],
                ),
              ),
              Glyph(Ic.into, size: 19, color: s.soft),
            ],
          ),
        ),
      ),
    );
  }
}
