import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage.dart';

/// The icon: one letter, held until it leaves the edge.
void main() {
  testWidgets('icon', (t) async {
    await Studio.fonts();
    Future<void> draw(String name, {bool ground = true, double size = 1024, double scale = 1}) => t.runAsync(() async {
      final r = ui.PictureRecorder(), c = Canvas(r);
      if (ground) c.drawRect(Rect.fromLTWH(0, 0, size, size), Paint()..color = const Color(0xFFC2184E));
      final fs = size * .62 * scale;
      final p = TextPainter(
        text: TextSpan(text: 'ط\u200D', style: TextStyle(fontFamily: 'Marhey', fontVariations: const [FontVariation('wght', 600)], fontWeight: FontWeight.w600, fontSize: fs, color: const Color(0xFFFFFFFF), height: 1.3)),
        textDirection: TextDirection.rtl,
      )..layout();
      final x = size * .5 - p.width * .34, base = size * .5 + fs * .375;
      p.paint(c, Offset(x, base - p.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
      c.drawRect(Rect.fromLTRB(-10, base - fs * .088, x + 1, base), Paint()..color = const Color(0xFFFFFFFF));
      final png = await (await r.endRecording().toImage(size.toInt(), size.toInt())).toByteData(format: ui.ImageByteFormat.png);
      File('film/out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }).then((_) {});
    await draw('icon');
    await draw('icon_front', ground: false, size: 432, scale: .66);
  });
}
