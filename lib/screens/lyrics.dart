import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/bits.dart';
import '../core/held.dart';
import '../core/icons.dart';
import '../core/motion.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/lyrics.dart';
import '../data/net.dart';
import '../data/settings.dart';
import '../data/song.dart';
import '../player/player.dart';
import 'now.dart';
import 'shell.dart';

/// Lyrics made for the record don't fit a video that opens with a story, so
/// they can be nudged, and stay nudged.
/// A short piece starts nobody knows how far in, so nothing is pointed at.
Duration _heard(WidgetRef ref, String id) => ref.read(playerProvider).short ? const Duration(seconds: -1) : ref.read(clockProvider).at.value + Duration(milliseconds: ref.read(libraryProvider).shift[id] ?? 0);

String? _why(Words w, AsyncValue<Lyrics?> l) => switch (l) {
  AsyncError(:final error) => error is NetTrouble && error.kind == Trouble.offline ? w.lyricsOffline : w.busy,
  AsyncData(:final value) when value == null => w.noLyrics,
  AsyncData(:final value) when value!.silent => w.noWords,
  _ => null,
};

/// Something from the net has just started playing, so there's a net again.
void _askAgain(WidgetRef ref, String id) => ref.listen(playerProvider.select((p) => p.stage == Stage.ready && !p.waiting), (_, on) {
  if (on && ref.read(lyricsProvider(id)) is AsyncError) ref.invalidate(lyricsProvider(id));
});

/// Just the line being sung.
class LineNow extends ConsumerWidget {
  const LineNow({super.key, required this.song});
  final Song song;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(libraryProvider.select((l) => l.idOf(song))), l = ref.watch(lyricsProvider(id)), s = context.skin;
    _askAgain(ref, id);
    if (l.isLoading) return const Align(alignment: AlignmentDirectional.centerStart, child: Holding(width: 54, color: Color(0xC7FFFFFF)));
    final why = _why(context.w, l);
    if (why != null) return Align(alignment: AlignmentDirectional.centerStart, child: Text(why, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(16, color: s.soft)));
    final all = l.value!;
    return ValueListenableBuilder(
      valueListenable: ref.watch(clockProvider).at,
      builder: (context, _, _) {
        final i = all.synced ? all.at(_heard(ref, id)) : 0;
        var words = i < 0 ? '' : all.lines[i].words;
        final ahead = words.isEmpty;
        // Before it starts, and between verses, what's coming.
        if (ahead) words = all.lines.skip(i + 1).map((x) => x.words).firstWhere((x) => x.isNotEmpty, orElse: () => '');
        return AnimatedSwitcher(
          duration: Duration(milliseconds: reduceMotion(context) ? 1 : 260),
          switchInCurve: easeOut,
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .5), end: Offset.zero).animate(a), child: c)),
          layoutBuilder: (a, b) => Stack(alignment: AlignmentDirectional.centerStart, children: [...b, ?a]),
          child: SizedBox(
            key: ValueKey((i, words)),
            width: double.infinity,
            child: Text(words, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: wayOf(words, Directionality.of(context)), style: tx(19, weight: 600, color: ahead ? s.soft : s.ink, height: 1.45)),
          ),
        );
      },
    );
  }
}

class LyricsPage extends ConsumerStatefulWidget {
  const LyricsPage({super.key, required this.song, required this.top, required this.skip, required this.bottom, required this.ground});
  final Song song;
  final double top, bottom;

  /// Room left for a video, under the names.
  final double skip;
  final Color ground;
  @override
  ConsumerState<LyricsPage> createState() => _LyricsPageState();
}

class _LyricsPageState extends ConsumerState<LyricsPage> {
  final _scroll = ScrollController();
  var _keys = <GlobalKey>[];
  final _now = ValueNotifier(-1);
  final _loose = ValueNotifier(false);
  Lyrics? _all;

  /// Which way the song reads, whatever the app is set to.
  TextDirection get _way => wayOf(_all?.lines.map((l) => l.words).join(' ') ?? '', TextDirection.ltr);
  String _id = '';
  late final _clock = ref.read(clockProvider);

  @override
  void initState() {
    super.initState();
    _clock.at.addListener(_tick);
  }

  @override
  void dispose() {
    _clock.at.removeListener(_tick);
    _scroll.dispose();
    _now.dispose();
    _loose.dispose();
    super.dispose();
  }

  void _tick() {
    final l = _all;
    if (l == null || !l.synced) return;
    final i = l.at(_heard(ref, _id));
    if (i == _now.value) return;
    _now.value = i;
    if (!_loose.value) _follow();
  }

  /// Brings the current line to a third of the way down.
  void _follow({bool jump = false}) {
    if (!_scroll.hasClients || _keys.isEmpty) return;
    final i = _now.value.clamp(0, _keys.length - 1), box = _keys[i].currentContext?.findRenderObject();
    if (box == null) return;
    final to = RenderAbstractViewport.of(box).getOffsetToReveal(box, .28).offset.clamp(0.0, _scroll.position.maxScrollExtent);
    if (jump || reduceMotion(context)) return _scroll.jumpTo(to);
    unawaited(_scroll.animateTo(to, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic));
  }

  @override
  Widget build(BuildContext context) {
    final w = context.w, s = context.skin, id = ref.watch(libraryProvider.select((l) => l.idOf(widget.song)));
    final l = ref.watch(lyricsProvider(id)), big = ref.watch(settingsProvider.select((s) => s.big)), stage = ref.read(stageProvider.notifier);
    _askAgain(ref, id);
    final shift = ref.watch(libraryProvider.select((l) => l.shift[id] ?? 0));
    if (_id != id || !identical(_all, l.value)) {
      _id = id;
      _all = l.value;
      _keys = [for (final _ in _all?.lines ?? const <Line>[]) GlobalKey()];
      _now.value = _all == null || !_all!.synced ? -1 : _all!.at(_heard(ref, id));
      _loose.value = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _follow(jump: true) : null);
    }
    final all = _all, why = l.isLoading ? null : _why(w, l);
    return Column(
      children: [
        SizedBox(height: widget.top),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: (d) => d.velocity.pixelsPerSecond.dy > 200 ? stage.words(false) : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: EdgeInsetsDirectional.only(start: widget.skip > 0 ? 22 : 80, end: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Named(widget.song.title, style: tx(16, weight: 600, color: s.ink, height: 1.35)),
                      Named(widget.song.artist, style: tx(14, color: s.soft)),
                    ],
                  ),
                ),
                if (all != null && all.lines.isNotEmpty) IconTap(Ic.tune, label: w.settings, size: 22, onTap: () => _tune(context, id, all.synced)),
                IconTap(Ic.down, label: w.close, onTap: () => stage.words(false), size: 27),
              ],
            ),
          ),
        ),
        SizedBox(height: widget.skip),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: l.isLoading
                    ? const Center(child: Holding(color: Color(0xFFFFFFFF)))
                    : why != null
                    ? Center(
                        child: Empty(
                          title: why,
                          action: l.hasError ? w.retry : null,
                          onTap: () => ref.invalidate(lyricsProvider(id)),
                        ),
                      )
                    : NotificationListener<UserScrollNotification>(
                        onNotification: (n) {
                          if (all.synced && n.direction != ScrollDirection.idle) _loose.value = true;
                          return false;
                        },
                        // The edges melt away rather than cutting words in half.
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (r) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                            stops: [0, .06, .9, 1],
                          ).createShader(r),
                          child: SingleChildScrollView(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(24, 28, 24, 200),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!all!.synced) Padding(padding: const EdgeInsets.only(bottom: 18), child: Text(w.untimed, style: tx(14, color: s.soft))),
                                for (final (i, line) in all.lines.indexed) _line(all, i, line, big, shift),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: ValueListenableBuilder(
                  valueListenable: _loose,
                  builder: (_, loose, child) => IgnorePointer(
                    ignoring: !loose,
                    child: AnimatedOpacity(opacity: loose ? 1 : 0, duration: const Duration(milliseconds: 180), child: child),
                  ),
                  child: Center(
                    child: Btn(
                      w.follow,
                      tight: true,
                      fill: s.ink,
                      ink: const Color(0xFF1D1A20),
                      onTap: () {
                        _loose.value = false;
                        _follow();
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(28, 0, 28, widget.bottom + 12),
          child: Column(
            children: [
              const SeekBar(times: false),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.flip(flipX: true, child: IconTap(Ic.next, label: w.before, onTap: ref.read(playerProvider.notifier).back, size: 32, box: 56)),
                    const SizedBox(width: 26),
                    const PlayBig(size: 60),
                    const SizedBox(width: 26),
                    IconTap(Ic.next, label: w.next, onTap: ref.read(playerProvider.notifier).next, size: 32, box: 56),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _line(Lyrics all, int i, Line line, bool big, int shift) {
    final s = context.skin, size = big ? 32.0 : 26.0;
    if (!all.synced) {
      return Padding(
        key: _keys[i],
        padding: EdgeInsets.only(bottom: line.words.isEmpty ? 14 : 8),
        child: Text(line.words, textDirection: wayOf(line.words, Directionality.of(context)), style: tx(size - 5, weight: 500, color: s.ink, height: 1.5)),
      );
    }
    final until = i + 1 < all.lines.length ? all.lines[i + 1].at : line.at + const Duration(seconds: 6), long = until - line.at;
    // A breath between lines needs no space of its own; a solo does.
    if (line.words.isEmpty && long < const Duration(seconds: 5)) return SizedBox(key: _keys[i], width: double.infinity, height: 1);
    return ValueListenableBuilder(
      key: _keys[i],
      valueListenable: _now,
      builder: (context, now, _) {
        final on = i == now;
        if (line.words.isEmpty) return _Solo(way: _way, on: on, from: line.at - Duration(milliseconds: shift), long: long, height: size);
        final way = wayOf(line.words, Directionality.of(context));
        return Press(
          onTap: () {
            _loose.value = false;
            ref.read(playerProvider.notifier).seek(line.at - Duration(milliseconds: shift));
          },
          label: line.words,
          on: on,
          scale: .98,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: AnimatedScale(
              scale: on ? 1 : .88,
              alignment: way == TextDirection.rtl ? Alignment.centerRight : Alignment.centerLeft,
              duration: Duration(milliseconds: reduceMotion(context) ? 1 : 420),
              curve: Curves.easeOutCubic,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 260),
                style: tx(size, weight: 700, color: on ? s.ink : _quiet, height: 1.4),
                child: ExcludeSemantics(child: Text(line.words, textDirection: way, textAlign: TextAlign.start)),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Mixed, not see-through: joined letters overlap and would show it.
  Color get _quiet => Color.lerp(widget.ground, const Color(0xFFFFFFFF), .56)!;

  void _tune(BuildContext context, String id, bool synced) => openSheet<void>(
    context,
    (_) => Consumer(
      builder: (c, ref, _) {
        final w = c.w, s = c.skin, lib = ref.read(libraryProvider.notifier), shift = ref.watch(libraryProvider.select((l) => l.shift[id] ?? 0)), set = ref.watch(settingsProvider);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlainRow(title: w.bigger, onTap: () => ref.read(settingsProvider.notifier).set(set.copy(big: !set.big)), end: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: Toggle(on: set.big))),
            if (synced) ...[
              PlainRow(title: w.sooner, onTap: () => lib.nudge(id, 500)),
              PlainRow(title: w.later, onTap: () => lib.nudge(id, -500)),
              Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 18), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(w.shifted(shift / 1000), style: tx(14, color: s.soft)))),
            ],
          ],
        );
      },
    ),
  );
}

/// Nobody is singing: the held stroke draws out until somebody does.
class _Solo extends ConsumerWidget {
  const _Solo({required this.way, required this.on, required this.from, required this.long, required this.height});
  final bool on;
  final TextDirection way;
  final Duration from, long;
  final double height;
  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    height: height + 14,
    width: double.infinity,
    child: Align(
      alignment: way == TextDirection.rtl ? Alignment.centerRight : Alignment.centerLeft,
      child: ValueListenableBuilder(
        valueListenable: ref.watch(clockProvider).at,
        builder: (_, at, _) {
          final t = on ? ((at - from).inMilliseconds / long.inMilliseconds).clamp(.04, 1.0) : .04;
          return FractionallySizedBox(
            widthFactor: .04 + .56 * t,
            child: AnimatedContainer(duration: const Duration(milliseconds: 200), height: 4, color: Color.fromRGBO(255, 255, 255, on ? 1 : .4)),
          );
        },
      ),
    ),
  );
}

class Toggle extends StatelessWidget {
  const Toggle({super.key, required this.on});
  final bool on;
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: on,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: easeOut,
      width: 50,
      height: 30,
      padding: const EdgeInsets.all(3),
      alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      decoration: BoxDecoration(color: on ? context.skin.accent : context.skin.soft.withValues(alpha: .5), borderRadius: BorderRadius.circular(15)),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: Color(0xFFFFFFFF), shape: BoxShape.circle),
        child: SizedBox.square(dimension: 24),
      ),
    ),
  );
}
