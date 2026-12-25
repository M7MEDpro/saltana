// The player's two shapes, to look at.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/player/player.dart';
import 'package:saltana/screens/settings.dart';
import 'package:saltana/screens/shell.dart';

import 'stage.dart';

void main() {
  setUpAll(Studio.fonts);
  testWidgets('shots', (t) async {
    final a = Studio(t, size: const Size(411, 891));
    await a.open();
    await a.c.read(playerProvider.notifier).play([s('ansak', video: 'abcdefghijk'), s('daft')]);
    await a.calm();
    Future<void> shot(String n) => t.runAsync(() async {
      final r = t.renderObjectList<RenderRepaintBoundary>(find.byType(RepaintBoundary)).first;
      final i = await r.toImage(pixelRatio: 1.5), b = await i.toByteData(format: ui.ImageByteFormat.png);
      File('film/out/$n.png').writeAsBytesSync(b!.buffer.asUint8List());
    });
    await shot('p1');
    a.c.read(stageProvider.notifier).open();
    await a.calm();
    await shot('p2');
    a.c.read(stageProvider.notifier).words(true);
    await a.calm();
    await shot('p3');
    a.c.read(stageProvider.notifier).close();
    await a.c.read(playerProvider.notifier).pause();
    a.c.read(tabProvider.notifier).open(const SettingsPage());
    await a.calm();
    await shot('p4');
    await a.close();
  });
}
