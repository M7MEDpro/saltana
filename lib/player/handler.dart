import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/library.dart';
import '../data/song.dart';
import 'player.dart';

/// The lock screen, the headset button and the car, all kept in step with the
/// player.
class Remote extends BaseAudioHandler with SeekHandler {
  ProviderContainer? _c;
  Player get _p => _c!.read(playerProvider.notifier);

  void follow(ProviderContainer c) {
    _c = c;
    c
      ..listen(playerProvider, (_, p) => _show(p), fireImmediately: true)
      ..listen(libraryProvider, (a, b) {
        if (a?.liked != b.liked) _show(c.read(playerProvider));
      });
    final clock = c.read(clockProvider);
    clock.of.addListener(() => _show(c.read(playerProvider)));
    // It works the time out for itself between one word from us and the next.
    var said = Duration.zero;
    clock.at.addListener(() {
      final t = clock.at.value;
      if ((t - said).abs() < const Duration(seconds: 5) && t >= said) return;
      said = t;
      _show(c.read(playerProvider));
    });
  }

  void _show(Playing p) {
    final s = p.song, clock = _c!.read(clockProvider);
    // A video is only for the screen, so it has no business on the lock screen.
    if (s == null || p.how == How.video || p.stage != Stage.ready && p.stage != Stage.finding) {
      playbackState.add(PlaybackState());
      return;
    }
    final lib = _c!.read(libraryProvider), art = lib.copyOf(s)?.art;
    final of = clock.of.value;
    final item = MediaItem(
      id: s.id,
      title: s.title,
      artist: s.artist,
      album: s.album,
      duration: of == Duration.zero ? null : of,
      artUri: art != null
          ? _c!.read(storeProvider).file('songs/$art').absolute.uri
          : s.art != null && s.art!.startsWith('http')
          ? Uri.parse(s.art!)
          : null,
      rating: Rating.newHeartRating(lib.likes(s)),
    );
    if (mediaItem.value != item || mediaItem.value?.duration != item.duration) mediaItem.add(item);
    playbackState.add(
      PlaybackState(
        controls: [MediaControl.skipToPrevious, p.on ? MediaControl.pause : MediaControl.play, MediaControl.skipToNext],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: p.busy ? AudioProcessingState.buffering : AudioProcessingState.ready,
        playing: p.on,
        updatePosition: clock.at.value,
      ),
    );
  }

  @override
  Future<void> play() => _p.resume();
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> skipToNext() => _p.next();
  @override
  Future<void> skipToPrevious() => _p.back();
  @override
  Future<void> seek(Duration position) => _p.seek(position);
  @override
  Future<void> stop() async {
    await _p.pause();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    // Swiped away while quiet: nothing to stay around for.
    if (!_c!.read(playerProvider).on) await stop();
  }
}

/// For [Song]s from the same screen that are the same song.
bool isNow(Library lib, Playing p, Song s) => p.song != null && lib.idOf(p.song!) == lib.idOf(s);
