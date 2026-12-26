import 'package:flutter/services.dart';

import 'match.dart';
import 'song.dart';

/// The few things only the phone itself can tell or do.
class Phone {
  const Phone();
  static const _to = MethodChannel('saltana/phone');

  /// Every song on the phone, or null when it wouldn't let us look.
  Future<List<Song>?> songs() async {
    final List<Map>? all;
    try {
      all = await _to.invokeListMethod<Map>('songs');
    } on PlatformException catch (e) {
      if (e.code == 'denied') return null;
      rethrow;
    }
    return [for (final m in all ?? const []) fileSong(m)];
  }

  Future<Uint8List?> art(String uri) => _to.invokeMethod<Uint8List>('art', uri);
  Future<bool> metered() async => await _to.invokeMethod<bool>('metered') ?? false;

  /// Whether there's a net to be on, told now and each time it changes.
  void onNet(void Function(bool) tell) {
    _to.setMethodCallHandler((c) async => c.method == 'net' ? tell(c.arguments as bool) : null);
    _to.invokeMethod<bool>('net').then((on) => tell(on ?? true), onError: (_) {});
  }

  Future<void> open(String url) => _to.invokeMethod('open', url);
  Future<void> share(String text) => _to.invokeMethod('share', text);

  /// A link shared to us from another app, once.
  Future<String?> shared() => _to.invokeMethod<String>('shared');
  Future<void> settings() => _to.invokeMethod('settings');
}

Song fileSong(Map m) {
  final name = '${m['name'] ?? ''}'.replaceFirst(RegExp(r'\.\w{2,4}$'), '').replaceAll('_', ' ');
  var title = tidy('${m['title'] ?? ''}'), artist = tidy('${m['artist'] ?? ''}');
  if (title.isEmpty) title = tidy(name);
  if (artist == '<unknown>') artist = '';
  // Files from here and there are named "singer - song" and tagged with nothing.
  if (artist.isEmpty) {
    final p = title.split(RegExp(r'\s+[-–—]\s+'));
    if (p.length > 1) (artist, title) = (p[0], p[1]);
  }
  final uri = m['uri'] as String;
  return Song(
    id: 'file:$uri',
    title: title,
    artist: artist,
    album: m['album'] as String?,
    seconds: ((m['ms'] as int? ?? 0) / 1000).round(),
    art: 'phone:$uri',
    sources: [Source(From.file, uri, url: uri, full: true)],
  );
}
