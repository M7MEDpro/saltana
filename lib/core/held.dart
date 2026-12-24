import 'dart:math';

import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'skin.dart';

/// The app's name with its held letter, drawn out as long as [hold] says.
/// Singers hold a letter; Arabic writing stretches one. Everything that has to
/// be waited for here is shown by this one stroke growing.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 25, this.hold = 1, this.color});
  final double size, hold;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'سلطنة',
    child: CustomPaint(painter: _Mark(size, hold, color ?? context.skin.ink), size: Size(_Mark.width(size, hold), size * 1.5)),
  );
}

class _Mark extends CustomPainter {
  _Mark(this.size, this.hold, this.color);
  final double size, hold;
  final Color color;

  static final _parts = <double, (double, double)>{};
  // Joined on the side the stroke is, so the letters keep their middle shapes.
  static TextPainter _part(String s, double size, Color c) => TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontFamily: 'Marhey', fontVariations: const [FontVariation('wght', 600)], fontWeight: FontWeight.w600, fontSize: size, color: c, height: 1.3)),
    textDirection: TextDirection.rtl,
  )..layout();

  static (double, double) _sizes(double size) => _parts[size] ??= (_part('سلط\u200D', size, const Color(0xFF000000)).width, _part('\u200Dنة', size, const Color(0xFF000000)).width);
  static double _stroke(double size, double hold) => size * (.35 + .75 * hold);
  static double width(double size, double hold) {
    final (a, b) = _sizes(size);
    return a + b + _stroke(size, hold);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final a = _part('سلط\u200D', size, color), b = _part('\u200Dنة', size, color), w = _stroke(size, hold);
    final base = a.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    b.paint(canvas, Offset.zero);
    a.paint(canvas, Offset(b.width + w, 0));
    // As thick as the font's own stretched stroke, and lapping under both ends.
    canvas.drawRect(Rect.fromLTRB(b.width - .6, base - size * .088, b.width + w + .6, base), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Mark o) => o.size != size || o.hold != hold || o.color != color;
}

/// The stroke by itself, growing and letting go for as long as it takes.
class Holding extends StatefulWidget {
  const Holding({super.key, this.width = 64, this.color});
  final double width;
  final Color? color;
  @override
  State<Holding> createState() => _HoldingState();
}

class _HoldingState extends State<Holding> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(widget.width, 4),
      painter: _Hold(_c, widget.color ?? context.skin.accent, Directionality.of(context) == TextDirection.rtl, reduceMotion(context)),
    ),
  );
}

class _Hold extends CustomPainter {
  _Hold(this.t, this.color, this.rtl, this.still) : super(repaint: t);
  final Animation<double> t;
  final Color color;
  final bool rtl, still;
  @override
  void paint(Canvas canvas, Size size) {
    final head = still ? 1.0 : span(t.value, 0, .62, Curves.easeInOutCubic), tail = still ? 0.0 : span(t.value, .45, 1, Curves.easeInOutCubic);
    if (head - tail < .005) return;
    final a = rtl ? size.width * (1 - head) : size.width * tail, b = rtl ? size.width * (1 - tail) : size.width * head;
    canvas.drawRRect(RRect.fromLTRBR(a, 0, max(b, a + 2), size.height, const Radius.circular(1)), Paint()..color = color.withValues(alpha: color.a * (still ? .5 : 1)));
  }

  @override
  bool shouldRepaint(_Hold o) => o.color != color || o.rtl != rtl;
}
