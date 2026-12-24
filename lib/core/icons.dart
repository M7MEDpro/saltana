import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'skin.dart';

/// Drawn for this app on a 24 grid, one weight throughout. A leading "f"
/// means the shape is filled, not drawn; a leading "m" that it turns round
/// where reading starts at the right.
abstract final class Ic {
  static const home = 'M4 11.5 12 4.5l8 7V20h-5.5v-5h-5v5H4z';
  static const homeOn = 'fM3.2 11 12 3.3l8.8 7.7v10h-7v-6h-3.6v6h-7z';
  static const find = 'M17.1 10.8a6.3 6.3 0 1 1-12.6 0a6.3 6.3 0 1 1 12.6 0zM20 20l-4.6-4.6';
  static const shelf = 'mM5 4.5v15M10 4.500v15M14.5 5.2l4.800 14';
  static const more = 'fM13.700 5.500a1.700 1.700 0 1 1-3.400 0a1.700 1.700 0 1 1 3.400 0zM13.700 12a1.700 1.700 0 1 1-3.400 0a1.700 1.700 0 1 1 3.400 0zM13.700 18.500a1.700 1.700 0 1 1-3.400 0a1.700 1.700 0 1 1 3.400 0z';
  static const play = 'fM7 4.600v14.800c0 .8.9 1.300 1.600.8l11-7.400c.6-.4.6-1.200 0-1.600l-11-7.400C7.900 3.300 7 3.800 7 4.600z';
  static const next = 'fM5 5.300v13.400c0 .7.8 1.100 1.400.7l9.600-6.700c.5-.35.5-1.050 0-1.400L6.400 4.600C5.800 4.200 5 4.600 5 5.300zM17.200 5.700a1.300 1.300 0 0 1 2.600 0v12.600a1.300 1.300 0 0 1-2.600 0z';
  static const heart = 'M12 20S4 15 4 9.300A4.300 4.300 0 0 1 12 7a4.300 4.300 0 0 1 8 2.300C20 15 12 20 12 20z';
  static const heartOn = 'fM12 20.800S3.200 15.500 3.200 9.300A5 5 0 0 1 12 6a5 5 0 0 1 8.800 3.300C20.800 15.500 12 20.800 12 20.800z';
  static const down = 'M5 9l7 7 7-7';
  static const into = 'mM9 5l7 7-7 7';
  static const backTo = 'mM15 5l-7 7 7 7';
  static const mix = 'M4 7h3.500l8 10H20M4 17h3.500l2.200-2.800M13.300 9.800 15.500 7H20M17.500 4.500 20 7l-2.500 2.500M17.500 14.500 20 17l-2.500 2.500';
  static const again = 'M5 11V9.500A2.500 2.500 0 0 1 7.500 7H19M16.500 4.500 19 7l-2.500 2.500M19 13v1.500a2.500 2.500 0 0 1-2.500 2.500H5M7.500 19.500 5 17l2.500-2.500';
  static const queue = 'mM4 6.500h16M4 12h16M4 17.500h9';
  static const moon = 'M19 14.500A7.500 7.500 0 0 1 9.500 5 7.500 7.500 0 1 0 19 14.500z';
  static const tune = 'M4 7h9.200M17.800 7H20M4 17h2.200M10.800 17H20M17.800 7a2.300 2.300 0 1 1-4.600 0a2.300 2.300 0 1 1 4.600 0zM10.800 17a2.300 2.300 0 1 1-4.600 0a2.300 2.300 0 1 1 4.600 0z';
  static const x = 'M6.500 6.500l11 11M17.500 6.500l-11 11';
  static const plus = 'M12 5v14M5 12h14';
  static const save = 'M12 4.500v10M7.800 10.600l4.200 4.200 4.200-4.200M5 19.500h14';
  static const tick = 'M5.500 12.500l4.300 4.300 8.700-9.300';
  static const link = 'M10 14a4 4 0 0 0 5.700 0l3-3A4 4 0 0 0 13 5.300l-1 1M14 10a4 4 0 0 0-5.700 0l-3 3A4 4 0 0 0 11 18.700l1-1';
  static const phone = 'M8.500 3.500h7a1.800 1.800 0 0 1 1.800 1.800v13.400a1.800 1.800 0 0 1-1.800 1.800h-7a1.800 1.800 0 0 1-1.800-1.800V5.300a1.800 1.800 0 0 1 1.800-1.800zM11 17.500h2';
  static const note = 'M9.500 17.500V6l9-2v11.500M9.500 17.500a2.500 2.500 0 1 1-5 0a2.500 2.500 0 1 1 5 0zM18.500 15.500a2.500 2.500 0 1 1-5 0a2.500 2.500 0 1 1 5 0z';
  static const singer = 'M15.500 8a3.500 3.500 0 1 1-7 0a3.500 3.500 0 1 1 7 0zM5 20c.5-4 3.300-6 7-6s6.500 2 7 6';
  static const bin = 'M5 7h14M10 7V4.800h4V7M7 7l.8 12.500h8.400L17 7';
  static const pen = 'M5 19l.8-3.800L16 5l3 3L8.800 18.200z';
  static const share = 'M12 15V4.500M8 8l4-4 4 4M6 12v7.500h12V12';
  static const video = 'M5 6h14a1.500 1.500 0 0 1 1.500 1.500v9A1.500 1.500 0 0 1 19 18H5a1.500 1.500 0 0 1-1.500-1.500v-9A1.500 1.500 0 0 1 5 6zM10.300 9.300v5.400l4.500-2.700z';
  static const after = 'mM4 6.500h16M4 11h8M4 15.500h8M15 11.500v7l5.500-3.500z';
  static const last = 'mM4 6.500h16M4 11.500h16M4 16.500h8M17.500 14v6M14.500 17h6';
  static const grip = 'M5 9.500h14M5 14.500h14';
  static const cloud = 'M4 4l16 16M7.500 9.500A4 4 0 0 0 7 17.500h9M10 7a5 5 0 0 1 7.300 3.500 3.600 3.600 0 0 1 2.200 5.800';
  static const redo = 'M19 12a7 7 0 1 1-2.200-5.100L19 9M19 4.500V9h-4.500';
  static const clock = 'M20 12a8 8 0 1 1-16 0a8 8 0 1 1 16 0zM12 7.500V12l3 2';
  static const words = 'M4 6h16M4 10.500h10M4 15h13M4 19.500h7';
}

class Glyph extends StatelessWidget {
  const Glyph(this.shape, {super.key, this.size = 24, this.color, this.weight = 1.9});
  final String shape;
  final double size, weight;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final turned = shape.startsWith('m') && Directionality.of(context) == TextDirection.rtl;
    return CustomPaint(size: Size.square(size), painter: _Glyph(shape, color ?? context.skin.ink, weight, turned));
  }
}

class _Glyph extends CustomPainter {
  _Glyph(this.shape, this.color, this.weight, this.turned);
  final String shape;
  final Color color;
  final double weight;
  final bool turned;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    if (turned) canvas.transform((Matrix4.translationValues(24, 0, 0)..scaleByDouble(-1, 1, 1, 1)).storage);
    final p = Paint()..color = color;
    if (!shape.startsWith('f')) {
      p
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = weight
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(shapeOf(shape), p);
  }

  @override
  bool shouldRepaint(_Glyph o) => o.shape != shape || o.color != color || o.weight != weight || o.turned != turned;
}

final _shapes = <String, Path>{};
final _bit = RegExp(r'[MmLlHhVvCcSsAaZz]|-?(?:\d+\.?\d*|\.\d+)');

/// Reads the part of SVG's path language the icons are written in.
Path shapeOf(String s) => _shapes[s] ??= () {
  final p = Path(), bits = _bit.allMatches(RegExp('^[fm](?=M)').hasMatch(s) ? s.substring(1) : s).map((m) => m[0]!).toList();
  var i = 0, x = 0.0, y = 0.0, cx = 0.0, cy = 0.0, sx = 0.0, sy = 0.0;
  var cmd = 'M';
  double n() => double.parse(bits[i++]);
  while (i < bits.length) {
    if (RegExp('[A-Za-z]').hasMatch(bits[i])) cmd = bits[i++];
    final rel = cmd == cmd.toLowerCase(), ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (cmd.toUpperCase()) {
      case 'M':
        x = ox + n();
        y = oy + n();
        p.moveTo(x, y);
        (sx, sy) = (x, y);
        cmd = rel ? 'l' : 'L';
      case 'L':
        x = ox + n();
        y = oy + n();
        p.lineTo(x, y);
      case 'H':
        p.lineTo(x = ox + n(), y);
      case 'V':
        p.lineTo(x, y = oy + n());
      case 'C':
        final a = ox + n(), b = oy + n();
        cx = ox + n();
        cy = oy + n();
        x = ox + n();
        y = oy + n();
        p.cubicTo(a, b, cx, cy, x, y);
        continue;
      case 'S':
        final a = 2 * x - cx, b = 2 * y - cy;
        cx = ox + n();
        cy = oy + n();
        x = ox + n();
        y = oy + n();
        p.cubicTo(a, b, cx, cy, x, y);
        continue;
      case 'A':
        final rx = n(), ry = n(), turn = n(), large = n() == 1, sweep = n() == 1;
        x = ox + n();
        y = oy + n();
        p.arcToPoint(Offset(x, y), radius: Radius.elliptical(rx, ry), rotation: turn, largeArc: large, clockwise: sweep);
      case 'Z':
        p.close();
        (x, y) = (sx, sy);
    }
    (cx, cy) = (x, y);
  }
  return p;
}();
