import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/downloads.dart';
import '../data/library.dart';
import '../data/song.dart';
import 'icons.dart';
import 'skin.dart';

/// Turns a cover's address into a picture. Swapped out where there's no net.
ImageProvider Function(String url) pictures = (url) => CachedNetworkImageProvider(url, cacheManager: _shelf);

/// Ten covers are fetched at a time, so ten that never answer would hold up
/// all the rest. After a while each gives its place to another.
final _shelf = CacheManager(Config(DefaultCacheManager.key, maxNrOfCacheObjects: 600, fileService: HttpFileService(httpClient: Patient(http.Client()))));

class Patient extends http.BaseClient {
  Patient(this._to, {this.wait = const Duration(seconds: 12)});
  final http.Client _to;
  final Duration wait;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    final a = await _to.send(r).timeout(wait);
    return http.StreamedResponse(
      a.stream.timeout(wait),
      a.statusCode,
      contentLength: a.contentLength,
      request: a.request,
      headers: a.headers,
      isRedirect: a.isRedirect,
      persistentConnection: a.persistentConnection,
      reasonPhrase: a.reasonPhrase,
    );
  }
}

final _phoneArt = <String, Future<Uint8List?>>{};

@immutable
class PhoneArt extends ImageProvider<PhoneArt> {
  const PhoneArt(this.uri, this.load);
  final String uri;
  final Future<Uint8List?> Function(String) load;
  @override
  Future<PhoneArt> obtainKey(ImageConfiguration c) => SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(PhoneArt key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
    codec: () async {
      final b = await (_phoneArt[uri] ??= load(uri));
      if (b == null || b.isEmpty) throw StateError('no picture');
      return decode(await ui.ImmutableBuffer.fromUint8List(b));
    }(),
    scale: 1,
  );
  @override
  bool operator ==(Object other) => other is PhoneArt && other.uri == uri;
  @override
  int get hashCode => uri.hashCode;
}

/// The cover of a song, from the phone when there's a copy of it here.
ImageProvider? coverOf(WidgetRef ref, Song s, {bool small = false}) {
  final k = ref.watch(libraryProvider.select((l) => l.copyOf(s)?.art)), art = ref.watch(libraryProvider.select((l) => l.known(s).art)) ?? s.art;
  if (k != null) return FileImage(ref.read(storeProvider).file('songs/$k'));
  return pictureOf(ref, small && art != null ? smaller(art) : art);
}

/// The same cover at the size a list shows it, which is a quarter of the
/// weight.
String smaller(String art) => art.replaceFirst(RegExp(r'(?<=/)500x500(?=(-|bb))'), '264x264');

ImageProvider? pictureOf(WidgetRef ref, String? art) {
  if (art == null) return null;
  if (art.startsWith('phone:')) return PhoneArt(art.substring(6), ref.read(phoneProvider).art);
  return pictures(art);
}

class Cover extends ConsumerWidget {
  const Cover(this.song, {super.key, required this.size, this.radius = 6, this.fine = false});
  final Song song;
  final double size, radius;
  final bool fine;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Pic(coverOf(ref, song, small: !fine), under: fine ? coverOf(ref, song, small: true) : null, size: size, radius: radius, fine: fine);
}

class Pic extends StatelessWidget {
  const Pic(this.image, {super.key, required this.size, this.radius = 6, this.fine = false, this.icon = Ic.note, this.under});
  final ImageProvider? image;

  /// What's likely here already, to look at until [image] is.
  final ImageProvider? under;
  final double size, radius;

  /// Full size, for when it's the main thing on the screen.
  final bool fine;
  final String icon;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final blank = ColoredBox(
      color: skin.raised,
      child: Center(child: Glyph(icon, size: min(size * .42, 64), color: skin.soft.withValues(alpha: .6), weight: 1.6)),
    );
    final under = this.under == null || this.under == image
        ? blank
        : Image(image: this.under!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => blank);
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.square(
          dimension: size,
          child: image == null
              ? blank
              : _Again(
                  image: fine ? image! : ResizeImage(image!, width: px, policy: ResizeImagePolicy.fit),
                  under: under,
                  // What's on the phone won't be any different the next time.
                  far: image is! FileImage && image is! PhoneArt,
                ),
        ),
      ),
    );
  }
}

/// A picture that's asked for again when it doesn't come: a few times by
/// itself, and once more when the net is back.
class _Again extends ConsumerStatefulWidget {
  const _Again({required this.image, required this.under, required this.far});
  final ImageProvider image;
  final Widget under;
  final bool far;
  @override
  ConsumerState<_Again> createState() => _AgainState();
}

class _AgainState extends ConsumerState<_Again> {
  static const _waits = [3, 10, 30];
  int _round = 0, _tries = 0;
  bool _lost = false;
  Timer? _next;

  @override
  void didUpdateWidget(_Again old) {
    super.didUpdateWidget(old);
    if (old.image == widget.image) return;
    _next?.cancel();
    _next = null;
    _lost = false;
    _tries = 0;
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _missed() {
    if (_lost || !widget.far) return;
    _lost = true;
    // The failure is remembered in place of the picture until it's let go of.
    unawaited(widget.image.evict());
    if (_tries < _waits.length) _next = Timer(Duration(seconds: _waits[_tries++]), _ask);
  }

  void _ask() {
    _next?.cancel();
    _next = null;
    if (!mounted) return;
    setState(() {
      _lost = false;
      _round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(onlineProvider, (_, on) {
      if (!on || !_lost) return;
      _tries = 0;
      _ask();
    });
    return Image(
      key: ValueKey(_round),
      image: widget.image,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) {
        _missed();
        return widget.under;
      },
      frameBuilder: (_, child, frame, now) => now
          ? child
          : Stack(
              fit: StackFit.expand,
              children: [
                widget.under,
                AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 220), child: child),
              ],
            ),
    );
  }
}

/// A playlist's face: its first four covers.
class Mosaic extends ConsumerWidget {
  const Mosaic(this.songs, {super.key, required this.size, this.radius = 6, this.art});
  final List<Song> songs;
  final double size, radius;
  final String? art;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (art != null) return Pic(pictureOf(ref, art), size: size, radius: radius, fine: size > 100);
    final seen = <String>{};
    final four = [for (final s in songs) if (s.art != null && seen.add(s.art!)) s].take(4).toList();
    if (four.length < 4) return four.isEmpty ? Pic(null, size: size, radius: radius) : Cover(four.first, size: size, radius: radius);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: Wrap(children: [for (final s in four) Cover(s, size: size / 2, radius: 0)]),
      ),
    );
  }
}

/// The colour a cover lends the player: its own hue, always deep enough for
/// white words to be read on.
@immutable
class Juice {
  const Juice(this.top, this.bottom);
  final Color top, bottom;
  static const plain = Juice(Color(0xFF3D3742), Color(0xFF1F1B22));

  factory Juice.hue(double h, double s) {
    Color at(double l) => HSLColor.fromAHSL(1, h, s, l).toColor();
    // Yellow and green look far lighter than blue at the same lightness.
    var l = .30;
    while (l > .12 && at(l).computeLuminance() > .062) {
      l -= .01;
    }
    return Juice(at(l), at(l * .56));
  }
}

final _juices = <Object, Juice>{};

Future<Juice> juiceOf(ImageProvider image) async {
  final small = ResizeImage(image, width: 28, height: 28), key = await small.obtainKey(ImageConfiguration.empty);
  if (_juices[key] case final j?) return j;
  final done = Completer<ui.Image>();
  final stream = small.resolve(ImageConfiguration.empty);
  late final ImageStreamListener l;
  l = ImageStreamListener((i, _) {
    if (!done.isCompleted) done.complete(i.image.clone());
    stream.removeListener(l);
    i.dispose();
  }, onError: (e, _) {
    if (!done.isCompleted) done.completeError(e);
    unawaited(small.evict());
    stream.removeListener(l);
  });
  stream.addListener(l);
  final img = await done.future, data = await img.toByteData();
  img.dispose();
  return _juices[key] = data == null ? Juice.plain : squeeze(data.buffer.asUint8List());
}

/// The hue most of the picture's colour is, counting strong colours for more.
Juice squeeze(Uint8List rgba) {
  final weight = List.filled(24, 0.0), sat = List.filled(24, 0.0);
  var all = 0.0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    final c = HSLColor.fromColor(Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]));
    // Near black and near white have a hue on paper only.
    final chroma = c.saturation * (1 - (2 * c.lightness - 1).abs());
    if (chroma < .08) continue;
    final b = (c.hue / 15).floor() % 24;
    weight[b] += chroma;
    sat[b] += chroma * c.saturation;
    all += chroma;
  }
  if (all < rgba.length / 4 * .02) return Juice.plain;
  var best = 0;
  double near(int b) => weight[b] + .5 * (weight[(b + 1) % 24] + weight[(b + 23) % 24]);
  for (var b = 1; b < 24; b++) {
    if (near(b) > near(best)) best = b;
  }
  return Juice.hue(best * 15 + 7.5, (sat[best] / max(weight[best], .001)).clamp(.18, .52));
}

/// The colour for whatever is playing.
final juiceProvider = NotifierProvider<JuiceKeeper, Juice>(JuiceKeeper.new);

class JuiceKeeper extends Notifier<Juice> {
  Object? _for;
  @override
  Juice build() => Juice.plain;

  Future<void> from(ImageProvider? image) async {
    if (image == _for) return;
    _for = image;
    if (image == null) {
      state = Juice.plain;
      return;
    }
    try {
      final j = await juiceOf(image);
      if (_for == image && ref.mounted) state = j;
    } catch (_) {
      if (_for == image && ref.mounted) state = Juice.plain;
    }
  }
}
