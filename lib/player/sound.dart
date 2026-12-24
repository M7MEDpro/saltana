import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// Whatever makes the noise. The player drives a file and a video the same
/// way and listens to them the same way.
abstract class Voice {
  /// Where it's got to, a few times a second.
  Stream<Duration> get at;
  Stream<Duration?> get length;

  /// True and false as it starts and stops, for whatever reason.
  Stream<bool> get going;

  /// True while it's waiting for the net.
  Stream<bool> get waiting;
  Stream<void> get ended;
  Stream<Object> get failed;

  Future<void> load(String what, {Duration from = Duration.zero, bool play = true});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> stop();
  Future<void> volume(double v);
}

/// Files and streams, heard with the screen off.
class Sound implements Voice {
  Sound() {
    _p.playbackEventStream.listen((_) {}, onError: (Object e) => _failed.add(e));
    _p.processingStateStream.distinct().listen((s) {
      if (s == ProcessingState.completed) _ended.add(null);
    });
  }
  // A long read ahead rides out a tunnel or a lift.
  final _p = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(minBufferDuration: Duration(seconds: 60), maxBufferDuration: Duration(minutes: 4)),
    ),
  );
  final _ended = StreamController<void>.broadcast(), _failed = StreamController<Object>.broadcast();

  static Future<void> ready() async => (await AudioSession.instance).configure(const AudioSessionConfiguration.music());

  @override
  Stream<Duration> get at => _p.createPositionStream(minPeriod: const Duration(milliseconds: 100), maxPeriod: const Duration(milliseconds: 200));
  @override
  Stream<Duration?> get length => _p.durationStream;
  @override
  Stream<bool> get going => _p.playingStream;
  @override
  Stream<bool> get waiting => _p.processingStateStream.map((s) => s == ProcessingState.loading || s == ProcessingState.buffering).distinct();
  @override
  Stream<void> get ended => _ended.stream;
  @override
  Stream<Object> get failed => _failed.stream;

  @override
  Future<void> load(String what, {Duration from = Duration.zero, bool play = true}) async {
    try {
      await _p.setAudioSource(AudioSource.uri(what.startsWith('/') ? Uri.file(what) : Uri.parse(what)), initialPosition: from);
    } on PlayerInterruptedException {
      // Something else was asked for before this one was ready.
      return;
    }
    // Finishes only when the song does, so it isn't waited for.
    if (play) unawaited(_p.play());
  }

  @override
  Future<void> play() async => unawaited(_p.play());
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration to) => _p.seek(to);
  @override
  Future<void> stop() => _p.stop();
  @override
  Future<void> volume(double v) => _p.setVolume(v);
}
