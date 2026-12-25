import 'dart:async';
import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/held.dart';
import '../core/icons.dart';
import '../core/motion.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/song.dart';
import '../data/stash.dart';
import '../player/deck.dart';
import '../player/player.dart';
import 'lyrics.dart';
import 'queue.dart';
import 'shell.dart';
import 'song_sheet.dart';

/// What's playing: a strip above the tabs that grows into the whole screen.
/// The cover, or the video, is the same one all the way through.
class NowPlaying extends ConsumerStatefulWidget {
  const NowPlaying({super.key, required this.bottom});

  /// How far up from the bottom of the screen the strip sits.
  final double bottom;
  @override
  ConsumerState<NowPlaying> createState() => _NowPlayingState();
}

class _NowPlayingState extends ConsumerState<NowPlaying> with TickerProviderStateMixin {
  late final _t = AnimationController.unbounded(vsync: this, value: ref.read(stageProvider).full ? 1 : 0);
  late final _l = AnimationController.unbounded(vsync: this, value: ref.read(stageProvider).words ? 1 : 0);

  /// Where the cover has been pushed to sideways.
  late final _x = AnimationController.unbounded(vsync: this, value: 0);
  double _low = 380;

  /// Whether the last song came with a video. While the next is being found the
  /// screen stays as it was, rather than changing shape twice.
  bool _seen = false;
  bool _dragging = false;

  @override
  void dispose() {
    _t.dispose();
    _l.dispose();
    _x.dispose();
    super.dispose();
  }

  void _go(AnimationController c, bool on, {double velocity = 0}) {
    if (reduceMotion(context)) {
      c.value = on ? 1 : 0;
    } else {
      c.springTo(on ? 1 : 0, spring: Springs.glide, velocity: velocity == 0 ? null : velocity);
    }
  }

  void _drop(DragEndDetails d, double travel) {
    _dragging = false;
    final v = -d.velocity.pixelsPerSecond.dy, open = v.abs() > 500 ? v > 0 : _t.value > .5;
    final was = ref.read(stageProvider).full;
    open ? ref.read(stageProvider.notifier).open() : ref.read(stageProvider.notifier).close();
    _go(_t, open, velocity: v / travel);
    if (open != was) HapticFeedback.selectionClick();
  }

  void _slid(DragEndDetails d, double w) {
    final p = ref.read(playerProvider), v = d.velocity.pixelsPerSecond.dx;
    final way = _x.value < -w * .28 || v < -700 ? 1 : (_x.value > w * .28 || v > 700 ? -1 : 0), to = p.at + way;
    if (way == 0 || to < 0 || to >= p.queue.length) {
      _x.springTo(0, velocity: v);
      return;
    }
    HapticFeedback.selectionClick();
    _x.animateTo(-way * w, duration: const Duration(milliseconds: 170), curve: easeOut).whenComplete(() {
      if (!mounted) return;
      _x.value = 0;
      unawaited(ref.read(playerProvider.notifier).jump(to));
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(stageProvider, (a, b) {
      if (a?.full != b.full && !_dragging) _go(_t, b.full);
      if (a?.words != b.words) _go(_l, b.words);
    });
    final p = ref.watch(playerProvider), song = p.song;
    if (song == null) return const SizedBox();
    final juice = ref.watch(juiceProvider), open = ref.watch(stageProvider), pad = MediaQuery.viewPaddingOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final deck = ref.watch(deckProvider);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: TweenAnimationBuilder<Juice>(
        tween: _JuiceTween(end: juice),
        duration: const Duration(milliseconds: 500),
        builder: (_, j, _) => Skinned(
          skin: Skin.on(j.top),
          child: LayoutBuilder(
            builder: (context, box) {
              if (p.stage != Stage.finding) _seen = p.video;
              final W = box.maxWidth, H = box.maxHeight, video = _seen;
              // Where there's room the cover is what's looked at, and the video is
              // the smallest YouTube lets it be, below.
              final beside = video && H - pad.vertical >= 720 && W < H;
              final dh = video ? videoDock : dockHeight, dock = Rect.fromLTWH(10, H - widget.bottom - dh, W - 20, dh), full = Rect.fromLTWH(0, 0, W, H);
              const head = 52.0;
              final headTop = pad.top + 2, areaTop = headTop + head, area = max(110.0, H - areaTop - _low);
              final size = min(W - 56, area - 16).clamp(96.0, 460.0);
              final vh = beside ? 200.0 : max(200.0, W * 9 / 16), vw = beside ? 200.0 : W, travel = H - dh - widget.bottom;
              // Where the picture is in each of its three places.
              final small = video ? Rect.fromLTWH(rtl ? dock.right - 200 : dock.left, dock.top, 200, 200) : Rect.fromLTWH(rtl ? dock.right - 52 : dock.left + 8, dock.top + 8, 44, 44);
              final cover = Rect.fromLTWH((W - size) / 2, areaTop + (area - size) / 2, size, size);
              final large = beside ? Rect.fromLTWH(rtl ? W - 220 : 20, H - pad.bottom - 214, 200, 200) : video ? Rect.fromLTWH(0, areaTop + max(0, (area - vh) / 2), W, vh) : cover;
              final word = video ? Rect.fromLTWH((W - vw) / 2, areaTop + 8, vw, vh) : Rect.fromLTWH(rtl ? W - 22 - 46 : 22, headTop + 6, 46, 46);

              return _pull(
                travel,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_t, _l, _x]),
                  builder: (context, _) {
                    final t = _t.value.clamp(0.0, 1.0), l = _l.value.clamp(0.0, 1.0) * t;
                    final r = Rect.lerp(dock, full, t)!, pic = Rect.lerp(Rect.lerp(small, large, t), word, l)!;
                    final inner = span(t, .3, .9), out = 1 - span(t, 0, .25);
                    return Stack(
                      children: [
                        Positioned.fromRect(
                          key: const ValueKey('ground'),
                          rect: r,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: open.full ? null : ref.read(stageProvider.notifier).open,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(lerpDouble(video ? 2 : 12, 0, t)!),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [j.top, Color.lerp(j.top, j.bottom, t)!]),
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ),
                        if (out > 0)
                          Positioned.fromRect(
                            key: const ValueKey('dock'),
                            rect: dock.shift(Offset(0, r.top - dock.top)),
                            child: IgnorePointer(
                              ignoring: t > .1,
                              child: Opacity(opacity: out, child: video ? _VideoDock(song) : _Dock(song)),
                            ),
                          ),
                        if (inner > 0)
                          Positioned.fill(
                            key: const ValueKey('full'),
                            child: IgnorePointer(
                              ignoring: t < .6,
                              child: Opacity(
                                opacity: inner,
                                child: Stack(
                                  children: [
                                    if (l < 1)
                                      Positioned.fill(
                                        key: const ValueKey('round'),
                                        child: IgnorePointer(
                                          ignoring: l > .2,
                                          child: ExcludeSemantics(
                                            excluding: l > .2,
                                            child: Opacity(
                                              opacity: 1 - span(l, 0, .5),
                                              child: _Full(top: headTop, bottom: pad.bottom, beside: beside, roomy: H - pad.vertical > (video ? 700 : 660), onLow: (h) => (h - _low).abs() > 1 ? setState(() => _low = h) : null),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (l > 0)
                                      Positioned.fill(
                                        key: const ValueKey('words'),
                                        child: IgnorePointer(
                                          ignoring: l < .5,
                                          child: Opacity(
                                            opacity: span(l, .3, 1),
                                            child: LyricsPage(song: song, top: headTop, skip: video ? vh + 8 : 0, bottom: pad.bottom, ground: j.bottom),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if (beside && inner > 0 && l < 1)
                          Positioned.fill(
                            key: const ValueKey('hero'),
                            child: IgnorePointer(
                              ignoring: t < .6 || l > .2,
                              child: Opacity(
                                opacity: inner * (1 - span(l, 0, .5)),
                                child: Stack(children: _covers(p, cover, W, t, 0, open.full && !open.words)),
                              ),
                            ),
                          ),
                        if (!video) ..._covers(p, pic, W, t, l, open.full && !open.words) else if (deck is Deck) _screen(deck, pic, t > .5 ? Size(vw, vh) : const Size(200, 200)),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Up and down, from anywhere on it. One for the whole of it, since its
  /// parts come and go while the finger is still down.
  Widget _pull(double travel, {required Widget child}) {
    final live = !ref.read(stageProvider).words;
    return GestureDetector(
      onVerticalDragStart: live ? (_) => _dragging = true : null,
      onVerticalDragUpdate: live ? (d) => _t.value = (_t.value - d.delta.dy / travel).clamp(0, 1) : null,
      onVerticalDragEnd: live ? (d) => _drop(d, travel) : null,
      onVerticalDragCancel: () {
        if (!_dragging) return;
        _dragging = false;
        _go(_t, ref.read(stageProvider).full);
      },
      child: child,
    );
  }

  /// The one that's on, and its neighbours while it's being pushed aside.
  List<Widget> _covers(Playing p, Rect pic, double w, double t, double l, bool live) => [
    for (final (i, off) in [(p.at, 0.0), if (_x.value < 0) (p.at + 1, w), if (_x.value > 0) (p.at - 1, -w)])
      if (i >= 0 && i < p.queue.length)
        Positioned.fromRect(
          key: ValueKey(('cover', i)),
          rect: pic.shift(Offset(_x.value + off, 0)),
          child: GestureDetector(
            onTap: live ? null : (ref.read(stageProvider).words ? () => ref.read(stageProvider.notifier).words(false) : ref.read(stageProvider.notifier).open),
            onHorizontalDragUpdate: live
                ? (d) {
                    final edge = p.at == 0 && _x.value > 0 || p.at == p.queue.length - 1 && _x.value < 0;
                    _x.value += d.delta.dx * (edge ? .3 : 1);
                  }
                : null,
            onHorizontalDragEnd: live ? (d) => _slid(d, w) : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(lerpDouble(lerpDouble(6, 12, t), 7, l)!),
              child: FittedBox(
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: i == p.at && _x.value == 0 && t < .5 ? 260 : 1),
                  child: Cover(p.queue[i], key: ValueKey(p.queue[i].id), size: 400, radius: 0, fine: true),
                ),
              ),
            ),
          ),
        ),
  ];

  Widget _screen(Deck deck, Rect pic, Size real) => Positioned.fromRect(
    key: const ValueKey('video'),
    rect: pic,
    child: ValueListenableBuilder(
      valueListenable: deck.view,
      builder: (_, web, _) => web == null
          ? const ColoredBox(color: Color(0xFF000000))
          : FittedBox(
              fit: BoxFit.fill,
              child: SizedBox.fromSize(
                size: real,
                child: WebViewWidget(key: ObjectKey(web), controller: web),
              ),
            ),
    ),
  );
}

class _JuiceTween extends Tween<Juice> {
  _JuiceTween({super.end});
  @override
  Juice lerp(double t) => Juice(Color.lerp(begin!.top, end!.top, t)!, Color.lerp(begin!.bottom, end!.bottom, t)!);
}

/// Title and singer, in the strip.
class _Names extends StatelessWidget {
  const _Names(this.song, {this.lines = 1, this.why});
  final Song song;
  final int lines;

  /// Said in the singer's place when it can't play.
  final String? why;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Named(
        song.title,
        lines: lines,
        style: tx(15, weight: 600, color: context.skin.ink, height: 1.35),
      ),
      if ((why ?? song.artist).isNotEmpty) Named(why ?? song.artist, style: tx(13, color: context.skin.soft, height: 1.35)),
    ],
  );
}

class _PlayTap extends ConsumerWidget {
  const _PlayTap({this.size = 27});
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (on, busy, stage) = ref.watch(playerProvider.select((p) => (p.on, p.busy, p.stage)));
    return Press(
      onTap: () => pressPlay(ref),
      label: on ? context.w.pause : context.w.play,
      scale: .86,
      buzz: true,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: busy && on || stage == Stage.finding ? Holding(width: size, color: context.skin.ink) : PlayGlyph(on: on, size: size, color: context.skin.ink),
        ),
      ),
    );
  }
}

/// The one play button, wherever it's drawn.
Future<void> pressPlay(WidgetRef ref) async {
  final p = ref.read(playerProvider);
  if (p.stage == Stage.pick) return ref.read(playerProvider.notifier).next();
  await ref.read(playerProvider.notifier).toggle();
}

String? whyNot(Words w, Why? why) => switch (why) {
  Why.offline => w.needsNetShort,
  Why.screen => w.needsScreenShort,
  Why.refused => w.refusedShort,
  Why.gone => w.goneShort,
  null => null,
};

class _Dock extends ConsumerWidget {
  const _Dock(this.song);
  final Song song;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likes = ref.watch(libraryProvider.select((l) => l.likes(song))), clock = ref.watch(clockProvider);
    final stage = ref.watch(playerProvider.select((p) => p.stage));
    final w = context.w;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 63, end: 4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: ref.read(stageProvider.notifier).open,
                    child: Semantics(
                      button: true,
                      label: context.w.nowPlaying,
                      child: SizedBox(
                        height: 60,
                        child: Align(alignment: AlignmentDirectional.centerStart, child: _Names(song, why: stage == Stage.stuck ? whyNot(w, ref.read(playerProvider).why) : (stage == Stage.pick ? w.pickShort : null))),
                      ),
                    ),
                  ),
                ),
                // On a narrow phone the song's name needs the room more.
                if (stage != Stage.pick && MediaQuery.sizeOf(context).width > 370) Heart(on: likes, size: 24, onTap: () => ref.read(libraryProvider.notifier).like(song)),
                // Play and next stand as they do on every player.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.ltr,
                  children: [
                    if (stage != Stage.pick) const _PlayTap(),
                    IconTap(Ic.next, label: w.next, onTap: ref.read(playerProvider.notifier).next, size: 26),
                  ],
                ),
              ],
            ),
          ),
        ),
        // Inside the strip's edge, or white on a white page would look like a
        // bite taken out of it.
        Positioned(
          left: 10,
          right: 10,
          bottom: 2,
          height: 2.5,
          child: ListenableBuilder(
            listenable: Listenable.merge([clock.at, clock.of]),
            builder: (context, _) => DecoratedBox(
              decoration: BoxDecoration(color: context.skin.line, borderRadius: BorderRadius.circular(2)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: clock.part,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: context.skin.ink, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Beside a video, which has to stay in sight and uncovered.
class _VideoDock extends ConsumerWidget {
  const _VideoDock(this.song);
  final Song song;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likes = ref.watch(libraryProvider.select((l) => l.likes(song))), p = ref.read(playerProvider.notifier), w = context.w;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 200),
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: ref.read(stageProvider.notifier).open,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Align(alignment: AlignmentDirectional.topStart, child: _Names(song, lines: 2)),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Heart(on: likes, size: 23, onTap: () => ref.read(libraryProvider.notifier).like(song)),
              Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: TextDirection.ltr,
                children: [
                  const _PlayTap(size: 30),
                  IconTap(Ic.next, label: w.next, onTap: p.next, size: 26),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

/// Everything round the cover when the player fills the screen.
class _Full extends ConsumerWidget {
  const _Full({required this.top, required this.bottom, required this.roomy, required this.beside, required this.onLow});
  final double top, bottom;

  /// [beside] leaves room at the bottom for a small video.
  final bool roomy, beside;
  final ValueChanged<double> onLow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider), w = context.w, s = context.skin, stage = ref.read(stageProvider.notifier);
    final song = p.song!, likes = ref.watch(libraryProvider.select((l) => l.likes(song)));
    return Stack(
      children: [
        Positioned(
          top: top,
          left: 10,
          right: 10,
          height: 52,
          child: Row(
            children: [
              IconTap(Ic.down, label: w.close, onTap: stage.close, size: 27),
              Expanded(
                child: Text(
                  p.name ?? w.nowPlaying,
                  textAlign: TextAlign.center,
                  textDirection: wayOf(p.name ?? w.nowPlaying, Directionality.of(context)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tx(14.5, weight: 500, color: s.ink),
                ),
              ),
              IconTap(Ic.more, label: w.more, onTap: () => openSong(context, ref, song), size: 24),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _Tall(
            onHeight: onLow,
            child: Padding(
              padding: EdgeInsets.only(bottom: beside ? bottom + 14 : roomy ? 0 : bottom + 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 28, end: 18, top: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            layoutBuilder: (a, b) => Stack(alignment: AlignmentDirectional.centerStart, children: [...b, ?a]),
                            child: Column(
                              key: ValueKey(song.id),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Named(song.title, lines: 2, style: tx(24, weight: 700, color: s.ink, height: 1.3)),
                                if (song.artist.isNotEmpty)
                                  Press(
                                    onTap: () => goToSinger(context, ref, song),
                                    label: '${w.toSinger}: ${song.artist}',
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: ExcludeSemantics(
                                        child: Named(song.artist, style: tx(17, color: s.soft)),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Heart(on: likes, size: 29, onTap: () => ref.read(libraryProvider.notifier).like(song)),
                      ],
                    ),
                  ),
                  if (p.stage == Stage.pick || p.stage == Stage.stuck) _Needs(p) else const Padding(padding: EdgeInsets.fromLTRB(28, 6, 28, 0), child: SeekBar()),
                  const _Controls(),
                  if (beside)
                    const _Beside()
                  else ...[
                    _Quiet(words: !roomy),
                    if (roomy) _WordsCard(song: song, bottom: bottom),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Reports how tall it came out, so the cover can have the rest.
class _Tall extends SingleChildRenderObjectWidget {
  const _Tall({required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;
  @override
  RenderObject createRenderObject(BuildContext context) => _TallBox(onHeight);
  @override
  void updateRenderObject(BuildContext context, _TallBox r) => r.onHeight = onHeight;
}

class _TallBox extends RenderProxyBox {
  _TallBox(this.onHeight);
  ValueChanged<double> onHeight;
  double? _said;
  @override
  void performLayout() {
    super.performLayout();
    if (size.height == _said) return;
    _said = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(_said!);
    });
  }
}

/// Time runs left to right in every language, as it does on every player.
class SeekBar extends ConsumerStatefulWidget {
  const SeekBar({super.key, this.times = true});
  final bool times;
  @override
  ConsumerState<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<SeekBar> {
  double? _held;

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(clockProvider), p = ref.read(playerProvider.notifier), s = context.skin, w = context.w;
    final busy = ref.watch(playerProvider.select((p) => p.busy && p.on));
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListenableBuilder(
        listenable: Listenable.merge([clock.at, clock.of]),
        builder: (context, _) {
          final of = clock.of.value, part = _held ?? clock.part, at = _held == null ? clock.at.value : of * _held!;
          String words(Duration d) => clockTime(d);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                slider: true,
                label: w.place,
                value: words(at),
                increasedValue: words(at + const Duration(seconds: 10)),
                decreasedValue: words(at - const Duration(seconds: 10) < Duration.zero ? Duration.zero : at - const Duration(seconds: 10)),
                onIncrease: () => p.seek(at + const Duration(seconds: 10)),
                onDecrease: () => p.seek(at - const Duration(seconds: 10)),
                child: LayoutBuilder(
                  builder: (context, box) {
                    double where(Offset o) => (o.dx / box.maxWidth).clamp(0, 1);
                    void drop() {
                      if (_held == null) return;
                      p.seek(of * _held!);
                      HapticFeedback.selectionClick();
                      setState(() => _held = null);
                    }

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: of == Duration.zero ? null : (d) => p.seek(of * where(d.localPosition)),
                      onHorizontalDragStart: of == Duration.zero ? null : (d) => setState(() => _held = where(d.localPosition)),
                      onHorizontalDragUpdate: of == Duration.zero ? null : (d) => setState(() => _held = where(d.localPosition)),
                      onHorizontalDragEnd: (_) => drop(),
                      onHorizontalDragCancel: () => setState(() => _held = null),
                      child: SizedBox(
                        height: 36,
                        width: double.infinity,
                        child: busy && _held == null
                            ? Center(
                                child: Holding(width: box.maxWidth, color: s.ink),
                              )
                            : TweenAnimationBuilder<double>(
                                tween: Tween(end: _held == null ? 0 : 1),
                                duration: const Duration(milliseconds: 160),
                                builder: (_, h, _) => CustomPaint(painter: _Bar(part, h, s.ink, s.line)),
                              ),
                      ),
                    );
                  },
                ),
              ),
              if (widget.times)
                ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(words(at), style: tx(13.5, color: s.soft, even: true)),
                      Text(of == Duration.zero ? '' : words(of), style: tx(13.5, color: s.soft, even: true)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Bar extends CustomPainter {
  _Bar(this.at, this.held, this.color, this.line);
  final double at, held;
  final Color color, line;
  @override
  void paint(Canvas canvas, Size s) {
    final h = 5 + 3 * held, y = s.height / 2, x = s.width * at;
    RRect bar(double to) => RRect.fromLTRBR(0, y - h / 2, to, y + h / 2, Radius.circular(h / 2));
    canvas
      ..drawRRect(bar(s.width), Paint()..color = line)
      ..drawRRect(bar(max(h, x)), Paint()..color = color)
      ..drawCircle(Offset(x.clamp(8, s.width - 8), y), 8 + 3 * held, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Bar o) => o.at != at || o.held != held || o.color != color;
}

class _Controls extends ConsumerWidget {
  const _Controls();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider), to = ref.read(playerProvider.notifier), w = context.w, s = context.skin;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Lit(
              on: p.shuffled,
              child: IconTap(Ic.mix, label: p.shuffled ? w.unmix : w.mix, on: p.shuffled, onTap: to.shuffle, size: 25, color: p.shuffled ? s.accent : s.ink),
            ),
            Transform.flip(
              flipX: true,
              child: IconTap(Ic.next, label: w.before, onTap: to.back, size: 37, box: 58),
            ),
            const PlayBig(),
            IconTap(Ic.next, label: w.next, onTap: to.next, size: 37, box: 58),
            _Lit(
              on: p.again != Again.no,
              one: p.again == Again.one,
              child: IconTap(Ic.again, label: [w.againOff, w.againAll, w.againOne][p.again.index], on: p.again != Again.no, onTap: to.again, size: 25, color: p.again == Again.no ? s.ink : s.accent),
            ),
          ],
        ),
      ),
    );
  }
}

/// A dot under something that's on, so colour isn't the only sign of it.
class _Lit extends StatelessWidget {
  const _Lit({required this.on, required this.child, this.one = false});
  final bool on, one;
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.bottomCenter,
    children: [
      child,
      if (on)
        Positioned(
          bottom: one ? 0 : 3,
          child: one
              ? ExcludeSemantics(
                  child: Text('1', style: tx(11, weight: 700, color: context.skin.accent, height: 1.2)),
                )
              : DecoratedBox(
                  decoration: BoxDecoration(color: context.skin.accent, shape: BoxShape.circle),
                  child: const SizedBox.square(dimension: 5),
                ),
        ),
    ],
  );
}

class PlayBig extends ConsumerWidget {
  const PlayBig({super.key, this.size = 74});
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (on, busy) = ref.watch(playerProvider.select((p) => (p.on, p.busy && p.on)));
    final ink = ref.watch(juiceProvider).bottom;
    return Press(
      onTap: () => pressPlay(ref),
      label: on ? context.w.pause : context.w.play,
      scale: .93,
      buzz: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: Color(0xFFFFFFFF), shape: BoxShape.circle),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: busy ? Holding(key: const ValueKey(1), width: size * .4, color: ink) : PlayGlyph(key: const ValueKey(0), on: on, size: size * .48, color: ink),
        ),
      ),
    );
  }
}

/// What's wanted now and then, by name, with a small video next to it.
class _Beside extends ConsumerWidget {
  const _Beside();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, asleep = ref.watch(playerProvider.select((p) => p.sleep != null || p.sleepAfter));
    Widget row(String icon, String label, VoidCallback onTap, {bool on = false}) => Expanded(
      child: Press(
        onTap: onTap,
        label: label,
        child: ExcludeSemantics(
          child: Row(
            children: [
              Glyph(icon, size: 23, color: on ? s.accent : s.soft),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(15.5, weight: 500, color: on ? s.accent : s.ink)),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      height: 200,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsetsDirectional.only(start: 240, end: 20),
      child: Column(
        children: [
          row(Ic.words, w.lyrics, () => ref.read(stageProvider.notifier).words(true)),
          row(Ic.queue, w.queue, () => openQueue(context, ref)),
          row(Ic.moon, w.sleep, () => openSleep(context, ref), on: asleep),
        ],
      ),
    );
  }
}

/// The things wanted now and then.
class _Quiet extends ConsumerWidget {
  const _Quiet({required this.words});

  /// Whether there's no room for the lyrics' own card.
  final bool words;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, p = ref.watch(playerProvider), song = p.song!;
    final lib = ref.watch(libraryProvider), id = lib.idOf(song), known = lib.known(song);
    final getting = ref.watch(downloadsProvider.select((d) => d[id])), kept = lib.offline(song);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconTap(Ic.moon, label: w.sleep, onTap: () => openSleep(context, ref), size: 23, on: p.sleep != null || p.sleepAfter, color: p.sleep != null || p.sleepAfter ? s.accent : s.soft),
          if (words) IconTap(Ic.words, label: w.lyrics, onTap: () => ref.read(stageProvider.notifier).words(true), size: 23, color: s.soft),
          if (kept || getting != null || known.keepable != null)
            Press(
              onTap: kept ? null : () => getting != null ? ref.read(stashProvider).stop(id) : ref.read(downloadsProvider.notifier).add([song]),
              label: kept
                  ? w.onPhone
                  : getting != null
                  ? w.stopSaving
                  : w.saveSong,
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: kept || getting != null ? SaveMark(kept: kept, getting: getting, size: 23) : Glyph(Ic.save, size: 23, color: s.soft),
                ),
              ),
            ),
          IconTap(Ic.queue, label: w.queue, onTap: () => openQueue(context, ref), size: 24, color: s.soft),
        ],
      ),
    );
  }
}

/// In the bar's place when a song can't simply be played: why, and what to do.
class _Needs extends ConsumerWidget {
  const _Needs(this.p);
  final Playing p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, to = ref.read(playerProvider.notifier);
    final (String text, String? go) = p.stage == Stage.pick
        ? (w.pickNeeds, null)
        : switch (p.why!) {
            Why.offline => (w.needsNet, w.retry),
            Why.screen => (w.needsScreen, w.play),
            Why.refused => (w.refused, null),
            Why.gone => (w.goneVideo, null),
          };
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 10, 28, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: tx(15, color: s.ink)),
          const SizedBox(height: 10),
          Row(
            children: [
              if (go != null) ...[
                Expanded(
                  child: Btn(go, onTap: () => unawaited(pressPlay(ref)), tight: true, fill: s.ink, ink: const Color(0xFF1D1A20)),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Btn(w.next, tight: true, onTap: to.next, fill: go == null ? s.ink : null, ink: go == null ? const Color(0xFF1D1A20) : null),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The line being sung, and the way in to the rest.
class _WordsCard extends ConsumerWidget {
  const _WordsCard({required this.song, required this.bottom});
  final Song song;
  final double bottom;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin, w = context.w;
    return Press(
      onTap: () => ref.read(stageProvider.notifier).words(true),
      label: w.lyrics,
      scale: .985,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        padding: EdgeInsets.fromLTRB(18, 13, 18, bottom + 14),
        width: double.infinity,
        decoration: BoxDecoration(
          color: s.raised,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(w.lyrics, style: tx(13.5, weight: 500, color: s.soft)),
            const SizedBox(height: 3),
            ExcludeSemantics(
              child: SizedBox(
                height: 28 * MediaQuery.textScalerOf(context).scale(1),
                child: LineNow(song: song),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
