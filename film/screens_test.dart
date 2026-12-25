import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/library.dart';
import 'package:saltana/data/song.dart';
import 'package:saltana/player/player.dart';
import 'package:saltana/screens/lists.dart';
import 'package:saltana/screens/shell.dart';

import 'stage.dart';

/// The pictures that are published, of songs that don't exist:
/// flutter test --dart-define=MADE=true film/screens_test.dart
void main() {
  setUpAll(Studio.fonts);

  testWidgets('published', skip: !made, (t) async {
    final a = Studio(t, lang: 'en');
    await a.open();
    final p = a.c.read(playerProvider.notifier), lib = a.c.read(libraryProvider), list = lib.lists.first;
    await p.play(lib.of(list.songs).map((x) => x.having(const Source(From.audius, 'z', url: 'https://x/z.mp3', full: true))).toList(), at: 5, name: 'Late night');
    a.world.sound.tick(37, 262);
    await a.calm();
    await a.calm();
    await a.calm();
    await a.shot('p_home', scale: 2);
    a.c.read(tabProvider.notifier).to(2);
    await a.calm();
    a.c.read(tabProvider.notifier).open(ListPage(list.id));
    await a.calm();
    await a.calm();
    await a.calm();
    await a.shot('p_list', scale: 2);
    a.c.read(stageProvider.notifier).open();
    await a.calm();
    await a.calm();
    await a.calm();
    await a.shot('p_now', scale: 2);
    a.c.read(stageProvider.notifier).words(true);
    await a.calm();
    a.world.sound.tick(35, 262);
    await a.calm();
    await a.calm();
    await a.calm();
    await a.shot('p_lyrics', scale: 2);
    await a.close();
  });
}
