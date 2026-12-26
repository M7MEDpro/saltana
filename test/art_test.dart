import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saltana/core/art.dart';

import 'fakes.dart';

/// A picture that comes only while [up].
class Shaky extends ImageProvider<Shaky> {
  Shaky(this.picture);
  final ui.Image picture;
  bool up = false;
  int asked = 0;
  @override
  Future<Shaky> obtainKey(ImageConfiguration c) => SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(Shaky key, ImageDecoderCallback decode) {
    asked++;
    return OneFrameImageStreamCompleter(up ? Future.value(ImageInfo(image: picture.clone())) : Future.error(StateError('no net')));
  }
}

void main() {
  Future<(Shaky, World)> show(WidgetTester t) async {
    final pic = Shaky((await t.runAsync(() => createTestImage(width: 4, height: 4)))!), w = World();
    await t.pumpWidget(
      ProviderScope(
        overrides: w.overrides,
        child: Directionality(textDirection: TextDirection.ltr, child: Center(child: Pic(pic, size: 40, fine: true))),
      ),
    );
    await t.pump();
    await t.pump();
    return (pic, w);
  }

  bool there(WidgetTester t) => t.widgetList<RawImage>(find.byType(RawImage)).any((i) => i.image != null);

  testWidgets('a cover that did not come is there once the net is back', (t) async {
    final (pic, w) = await show(t);
    expect((there(t), pic.asked), (false, 1));
    pic.up = true;
    w.phone.net!(true);
    // Told nothing new, so it waits its turn.
    await t.pump();
    expect(pic.asked, 1);
    w.phone.net!(false);
    await t.pump();
    w.phone.net!(true);
    await t.pump();
    await t.pump();
    expect((there(t), pic.asked), (true, 2));
  });

  testWidgets('and is asked for again by itself, but not for ever', (t) async {
    final (pic, _) = await show(t);
    for (final s in [3, 10, 30, 60, 60]) {
      await t.pump(Duration(seconds: s));
      await t.pump();
      await t.pump();
    }
    expect((there(t), pic.asked), (false, 4));
  });

  test('one that never answers is given up on', () async {
    final slow = Patient(MockClient((_) => Completer<http.Response>().future), wait: const Duration(milliseconds: 20));
    await expectLater(slow.get(Uri.parse('https://x/1.jpg')), throwsA(isA<TimeoutException>()));
  });
}
