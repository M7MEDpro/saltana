import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/bits.dart';
import '../core/motion.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/match.dart';
import '../data/settings.dart';
import '../data/song.dart';
import '../data/store.dart';
import '../player/player.dart';
import 'pick.dart';

/// For pages that cover the player as well.
final rootKey = GlobalKey<NavigatorState>();

/// A page that slides a little and fades, whichever way the language reads.
class Turn<T> extends PageRouteBuilder<T> {
  Turn(Widget page)
    : super(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (c, a, _, child) {
          final t = CurvedAnimation(parent: a, curve: easeOut, reverseCurve: Curves.easeInCubic);
          final from = Directionality.of(c) == TextDirection.rtl ? -.06 : .06;
          return FadeTransition(
            opacity: t,
            child: reduceMotion(c) ? child : SlideTransition(position: Tween(begin: Offset(from, 0), end: Offset.zero).animate(t), child: child),
          );
        },
      );
}

/// Plays straight away. If only a piece of a song is to be had, it's the piece
/// that plays, and the player offers the rest.
Future<void> playAll(WidgetRef ref, List<Song> songs, {int? at, String? name, bool shuffle = false, List<Song> or = const []}) async {
  final box = boxOf(ref), player = box.read(playerProvider.notifier), w = ref.context.w, before = box.read(playerProvider).song;
  if (await player.play(songs, at: at, name: name, shuffle: shuffle) != Stage.pick) return;
  // A tap is always answered with music.
  final missed = box.read(playerProvider).song;
  // Whoever tapped one of a singer's songs would sooner have another of them
  // than somebody else's.
  final i = missed == null ? 0 : or.indexOf(missed) + 1;
  final same = [for (final s in [...or.skip(i), ...or.take(i)]) if (s != missed && s != before && missed != null && sameArtist(s.artist, missed.artist)) s];
  if (same.isEmpty || await player.play([...same.take(24)]) != Stage.ready) await player.next();
  final now = box.read(playerProvider);
  if (now.stage == Stage.ready && now.song != missed) box.read(noteProvider.notifier).say(w.wentOn);
}

/// One song, and then others that go with it and with the listener's taste.
Future<void> playRadio(WidgetRef ref, Song s, {List<Song> or = const []}) => playAll(ref, [s], or: or);

/// The same for one tapped among others that only happen to be next to it.
/// Told not to go on by itself, or for one that's on the phone, it's the rest
/// of [all] that follows.
Future<void> playOne(WidgetRef ref, List<Song> all, int i, {String? name}) =>
    ref.read(settingsProvider).goOn && !ref.read(libraryProvider).offline(all[i]) ? playRadio(ref, all[i], or: all) : playAll(ref, all, at: i, name: name);

/// For asking after a wait, when whatever was tapped may be gone.
ProviderContainer boxOf(WidgetRef ref) => ProviderScope.containerOf(ref.context, listen: false);

Future<void> askVideo(Song s) async => rootKey.currentState?.push(Turn<void>(PickVideo(s)));

void note(WidgetRef ref, String text, {String? action, VoidCallback? onTap}) => ref.read(noteProvider.notifier).say(text, action: action, onTap: onTap);

/// The listener points at a file of theirs for a song.
Future<bool> attachFile(WidgetRef ref, Song s) async {
  final store = ref.read(storeProvider), player = ref.read(playerProvider.notifier);
  final f = await FilePicker.pickFile(type: FileType.audio);
  if (f == null) return false;
  final to = store.file('songs/${slug('own ${s.id}')}.${(f.extension ?? 'mp3').replaceAll('.', '')}');
  final out = to.openWrite();
  try {
    await out.addStream(f.readAsByteStream());
  } finally {
    await out.close();
  }
  if (to.lengthSync() == 0) return false;
  await player.settle(s, Source(From.file, to.absolute.path, url: to.absolute.path, full: true, license: 'picked'));
  return true;
}

/// Saves what may be saved out of [songs], and is plain about the rest.
void saveAll(BuildContext context, WidgetRef ref, List<Song> songs, {required VoidCallback onMine}) {
  final w = context.w, lib = ref.read(libraryProvider);
  final need = songs.where((s) => !lib.offline(s)).toList();
  final can = ref.read(downloadsProvider.notifier).add(need);
  if (need.isEmpty) return note(ref, w.allHere);
  if (can == need.length) return note(ref, w.saving(can));
  unawaited(
    openSheet<void>(
      context,
      (c) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Empty(title: w.cantSaveTitle, sub: w.cantSave(can, need.length)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: Btn(
                  w.useMine,
                  onTap: () {
                    Navigator.pop(c);
                    onMine();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Looks through the phone's own music.
Future<void> findMine(BuildContext context, WidgetRef ref) async {
  final w = context.w, phone = ref.read(phoneProvider), lib = ref.read(libraryProvider.notifier), say = ref.read(noteProvider.notifier);
  final all = await phone.songs().catchError((_) => const <Song>[]);
  if (all == null) return say.say(w.denied, action: w.openSettings, onTap: phone.settings);
  say.say(w.filesFound(lib.own(all)));
}
