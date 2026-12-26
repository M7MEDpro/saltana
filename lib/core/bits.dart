import 'dart:math';

import 'package:flutter/material.dart' show showModalBottomSheet;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/downloads.dart';
import '../data/library.dart';
import '../data/song.dart';
import '../player/handler.dart';
import '../player/player.dart';
import 'art.dart';
import 'held.dart';
import 'icons.dart';
import 'motion.dart';
import 'press.dart';
import 'skin.dart';
import 'words.dart';

/// An icon with room round it for a thumb.
class IconTap extends StatelessWidget {
  const IconTap(this.icon, {super.key, required this.label, required this.onTap, this.size = 24, this.color, this.box = 48, this.on, this.buzz = false});
  final String icon, label;
  final VoidCallback? onTap;
  final double size, box;
  final Color? color;
  final bool? on;
  final bool buzz;
  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    scale: .86,
    on: on,
    buzz: buzz,
    child: SizedBox.square(
      dimension: box,
      child: Center(child: Glyph(icon, size: size, color: color ?? context.skin.ink)),
    ),
  );
}

class Btn extends StatelessWidget {
  const Btn(this.label, {super.key, required this.onTap, this.icon, this.strong = false, this.fill, this.ink, this.tight = false});
  final String label;
  final String? icon;
  final VoidCallback? onTap;
  final bool strong, tight;
  final Color? fill, ink;
  @override
  Widget build(BuildContext context) {
    final s = context.skin, c = ink ?? (strong ? s.ground : s.ink);
    return Press(
      onTap: onTap,
      label: label,
      child: AnimatedOpacity(
        opacity: onTap == null ? .45 : 1,
        duration: const Duration(milliseconds: 160),
        child: Container(
          constraints: BoxConstraints(minHeight: tight ? 44 : 50),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: fill ?? (strong ? s.ink : s.raised), borderRadius: BorderRadius.circular(12)),
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Glyph(icon!, size: 20, color: c), const SizedBox(width: 8)],
                // One word is made smaller sooner than broken in two.
                Flexible(
                  child: label.contains(' ')
                      ? Text(label, style: tx(16, weight: 600, color: c), textAlign: TextAlign.center)
                      : FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: tx(16, weight: 600, color: c))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Chips extends StatelessWidget {
  const Chips(this.names, {super.key, required this.at, required this.onPick});
  final List<String> names;
  final int at;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final (i, n) in names.indexed)
            Padding(
              padding: EdgeInsetsDirectional.only(end: i == names.length - 1 ? 0 : 8),
              child: Press(
                onTap: () => onPick(i),
                label: n,
                on: i == at,
                // Taller to touch than to look at.
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: easeOut,
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                    decoration: BoxDecoration(color: i == at ? s.ink : s.raised, borderRadius: BorderRadius.circular(20)),
                    child: ExcludeSemantics(child: Text(n, style: tx(14.5, weight: 500, color: i == at ? s.ground : s.ink))),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fills from its middle outwards when it's meant.
class Heart extends StatelessWidget {
  const Heart({super.key, required this.on, required this.onTap, this.size = 26, this.color});
  final bool on;
  final VoidCallback onTap;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: context.w.like,
    on: on,
    buzz: true,
    scale: .8,
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: on ? 1 : 0),
          duration: Duration(milliseconds: reduceMotion(context) ? 1 : (on ? 420 : 160)),
          builder: (_, t, _) => Stack(
            alignment: Alignment.center,
            children: [
              Opacity(opacity: (1 - t * 2).clamp(0, 1), child: Glyph(Ic.heart, size: size, color: color)),
              if (t > 0)
                Transform.scale(
                  scale: on ? Curves.easeOutBack.transform(t) : t,
                  child: Glyph(Ic.heartOn, size: size, color: context.skin.accent),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Two bars that lean into a triangle.
class PlayGlyph extends StatelessWidget {
  const PlayGlyph({super.key, required this.on, required this.size, required this.color});
  final bool on;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: Duration(milliseconds: reduceMotion(context) ? 1 : 240),
    curve: easeOut,
    builder: (_, t, _) => CustomPaint(size: Size.square(size), painter: _PlayPaint(t, color)),
  );
}

class _PlayPaint extends CustomPainter {
  _PlayPaint(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.6
      ..style = PaintingStyle.fill;
    // The triangle cut down the middle, each half becoming a bar.
    Path quad(List<Offset> a, List<Offset> b) => Path()..addPolygon([for (var i = 0; i < 4; i++) Offset.lerp(a[i], b[i], t)!], true);
    final l = quad(const [Offset(7.8, 5.2), Offset(12.9, 8.6), Offset(12.9, 15.4), Offset(7.8, 18.8)], const [Offset(6.8, 5.3), Offset(9.4, 5.3), Offset(9.4, 18.7), Offset(6.8, 18.7)]);
    final r = quad(const [Offset(12.8, 8.5), Offset(18, 12), Offset(18, 12), Offset(12.8, 15.5)], const [Offset(14.600, 5.3), Offset(17.2, 5.3), Offset(17.2, 18.7), Offset(14.600, 18.7)]);
    for (final q in [l, r]) {
      canvas
        ..drawPath(q, p..style = PaintingStyle.fill)
        ..drawPath(q, p..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(_PlayPaint o) => o.t != t || o.color != color;
}

/// Three strokes keeping time beside the song that's on.
class Beat extends StatefulWidget {
  const Beat({super.key, required this.on, this.color, this.size = 16});
  final bool on;
  final Color? color;
  final double size;
  @override
  State<Beat> createState() => _BeatState();
}

class _BeatState extends State<Beat> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(Beat o) {
    super.didUpdateWidget(o);
    _run();
  }

  void _run() => widget.on && !reduceMotion(context) ? (_c.isAnimating ? null : _c.repeat()) : _c.stop();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(widget.size), painter: _BeatPaint(_c, widget.color ?? context.skin.accent));
}

class _BeatPaint extends CustomPainter {
  _BeatPaint(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = color, w = s.width * .2;
    for (var i = 0; i < 3; i++) {
      final a = t.value * 2 * pi;
      final h = s.height * (.55 + .28 * sin(a * (i + 1) + i * 1.7) + .15 * sin(a * 3 + i));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * (s.width - w) / 2, s.height - h, w, h), const Radius.circular(1)), p);
    }
  }

  @override
  bool shouldRepaint(_BeatPaint o) => o.color != color;
}

/// How far a song has got to being on the phone, down to the tick when it is.
class SaveMark extends StatelessWidget {
  const SaveMark({super.key, required this.kept, this.getting, this.size = 17, this.color});
  final bool kept;
  final Getting? getting;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: kept ? 1.0 : (getting?.done ?? 0) * .999),
    duration: const Duration(milliseconds: 300),
    builder: (_, t, _) => CustomPaint(size: Size.square(size), painter: _SavePaint(kept ? 1 : t, kept, color ?? context.skin.accent, context.skin.ground, context.skin.line)),
  );
}

class _SavePaint extends CustomPainter {
  _SavePaint(this.t, this.kept, this.color, this.hole, this.line);
  final double t;
  final bool kept;
  final Color color, hole, line;
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.width * .44, p = Paint()..color = color;
    if (kept) {
      canvas.drawCircle(c, r, p);
      canvas.scale(s.width / 24);
      canvas.drawPath(shapeOf('M8.300 12.200l2.600 2.600 4.900-5.300'), Paint()
        ..color = hole
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.300
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);
      return;
    }
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .13
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r * .92, Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .13);
    if (t > 0) canvas.drawArc(Rect.fromCircle(center: c, radius: r * .92), -pi / 2, 2 * pi * t, false, p);
  }

  @override
  bool shouldRepaint(_SavePaint o) => o.t != t || o.kept != kept || o.color != color || o.hole != hole;
}

/// One song in any list.
class SongRow extends ConsumerWidget {
  const SongRow(this.song, {super.key, required this.onTap, required this.onMore, this.number, this.sub, this.faded = false, this.look = false, this.end});
  final Song song;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final int? number;
  final String? sub;

  /// Can't be played as things are.
  final bool faded;

  /// Finds out by itself whether it can be played, and says so when not.
  final bool look;
  final Widget? end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin, w = context.w, faded = this.faded || look && ref.watch(hasProvider(song)).value == false;
    final now = ref.watch(playerProvider.select((p) => (isNow(ref.read(libraryProvider), p, song), p.on)));
    final (kept, id) = ref.watch(libraryProvider.select((l) => (l.offline(song), l.idOf(song))));
    final getting = ref.watch(downloadsProvider.select((d) => d[id]));
    final wait = switch (getting?.wait) {
      null => null,
      Wait.turn => w.inLine,
      Wait.wifi => w.wifi,
      Wait.net => w.waitNet,
      Wait.room => w.noRoom,
      Wait.gone => w.goneSong,
    };
    final line = wait ?? sub ?? song.artist;
    return Semantics(
      container: true,
      child: Press(
        onTap: onTap,
        onHold: onMore,
        scale: .985,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsetsDirectional.only(start: 20, end: 6, top: 6, bottom: 6),
          child: Row(
            children: [
              if (number != null)
                SizedBox(
                  width: 34,
                  child: Text('$number', maxLines: 1, softWrap: false, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2), style: tx(16, weight: 600, color: s.soft, even: true)),
                ),
              AnimatedOpacity(
                opacity: faded ? .45 : 1,
                duration: const Duration(milliseconds: 200),
                child: Cover(song, size: 52),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: AnimatedOpacity(
                  opacity: faded ? .5 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (now.$1) ...[Beat(on: now.$2, size: 13), const SizedBox(width: 7)],
                          Flexible(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 200),
                              style: tx(16, weight: 600, color: now.$1 ? s.accent : s.ink, height: 1.35),
                              child: Named(song.title, style: null),
                            ),
                          ),
                        ],
                      ),
                      if (line.isNotEmpty || kept)
                        Row(
                          children: [
                            if (kept || getting != null) ...[SaveMark(kept: kept, getting: getting, size: 16), const SizedBox(width: 5)],
                            Flexible(child: Named(line, style: tx(14, color: s.soft))),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              if (end != null) end! else if (onMore != null) IconTap(Ic.more, label: '${w.more}: ${song.title}', onTap: onMore, size: 21, color: s.soft),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something with a picture, a name and a line under it.
class PlainRow extends StatelessWidget {
  const PlainRow({super.key, this.lead, required this.title, this.sub, this.mark, required this.onTap, this.onMore, this.end, this.color, this.min = 68});
  final Widget? lead, mark, end;
  final String title;
  final String? sub;
  final VoidCallback? onTap, onMore;
  final Color? color;
  final double min;
  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Press(
      onTap: onTap,
      onHold: onMore,
      scale: .985,
      child: Container(
        constraints: BoxConstraints(minHeight: min),
        padding: EdgeInsetsDirectional.only(start: 20, end: end != null || onMore != null ? 6 : 20, top: 6, bottom: 6),
        child: Row(
          children: [
            if (lead != null) ...[lead!, const SizedBox(width: 13)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Named(title, lines: 2, style: tx(16, weight: 600, color: color ?? s.ink, height: 1.35)),
                  if (sub != null)
                    Row(
                      children: [
                        if (mark != null) ...[mark!, const SizedBox(width: 5)],
                        Flexible(child: Named(sub!, lines: 2, style: tx(14, color: s.soft))),
                      ],
                    ),
                ],
              ),
            ),
            if (end != null) end! else if (onMore != null) IconTap(Ic.more, label: '${context.w.more}: $title', onTap: onMore, size: 21, color: s.soft),
          ],
        ),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.top = 24});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, top, 20, 6),
    child: Semantics(header: true, child: Text(text, style: tx(19, weight: 700, color: context.skin.ink))),
  );
}

/// What a screen says when it has nothing, and what to do about it.
class Empty extends StatelessWidget {
  const Empty({super.key, required this.title, this.sub, this.action, this.onTap, this.icon});
  final String title;
  final String? sub, action, icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 40, 36, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Glyph(icon!, size: 40, color: s.soft, weight: 1.4), const SizedBox(height: 14)],
          Text(title, textAlign: TextAlign.center, style: tx(18, weight: 600, color: s.ink)),
          if (sub != null) ...[const SizedBox(height: 5), Text(sub!, textAlign: TextAlign.center, style: tx(15, color: s.soft))],
          if (action != null) ...[const SizedBox(height: 18), Btn(action!, onTap: onTap, strong: true)],
        ],
      ),
    );
  }
}

/// While the first answer is on its way.
class Waiting extends StatelessWidget {
  const Waiting({super.key, this.top = 90});
  final double top;
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(top: top), child: const Center(child: Holding()));
}

/// Settles into place as it arrives, a beat after the one above it.
class Settle extends StatefulWidget {
  const Settle({super.key, this.i = 0, required this.child});
  final int i;
  final Widget child;
  @override
  State<Settle> createState() => _SettleState();
}

class _SettleState extends State<Settle> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: 340 + 28 * min(widget.i, 9)));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value > 0 || _c.isAnimating) return;
    reduceMotion(context) || widget.i > 9 ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final wait = 28 * min(widget.i, 9) / _c.duration!.inMilliseconds, t = span(_c.value, wait, 1, easeOut);
      return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child));
    },
    child: widget.child,
  );
}

// ---- sheets and notes

Future<T?> openSheet<T>(BuildContext context, WidgetBuilder build) {
  final s = context.skin.raised.a < 1 ? Skin.night : context.skin, words = context.w;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: const Color(0x00000000),
    barrierColor: const Color(0x80000000),
    barrierLabel: words.close,
    sheetAnimationStyle: const AnimationStyle(duration: Duration(milliseconds: 320), reverseDuration: Duration(milliseconds: 200), curve: easeOut, reverseCurve: Curves.easeInCubic),
    builder: (c) => Skinned(
      skin: s,
      child: Builder(
        builder: (c) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .88),
            decoration: BoxDecoration(color: s.ground, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(margin: const EdgeInsets.only(top: 9, bottom: 5), width: 38, height: 4, decoration: BoxDecoration(color: s.line, borderRadius: BorderRadius.circular(2))),
                  Flexible(child: build(c)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

@immutable
class Note {
  const Note(this.text, {this.action, this.onTap});
  final String text;
  final String? action;
  final VoidCallback? onTap;
}

final noteProvider = NotifierProvider<Notes, Note?>(Notes.new);

class Notes extends Notifier<Note?> {
  @override
  Note? build() => null;
  void say(String text, {String? action, VoidCallback? onTap}) => state = Note(text, action: action, onTap: onTap);
  void hush(Note n) {
    if (identical(state, n)) state = null;
  }
}
