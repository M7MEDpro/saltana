import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Every colour outside the player, where the cover brings its own.
@immutable
class Skin {
  const Skin({required this.dark, required this.ground, required this.raised, required this.ink, required this.soft, required this.accent, required this.line, required this.onAccent});
  final bool dark;
  final Color ground, raised, ink, soft, accent, line, onAccent;

  static const day = Skin(
    dark: false,
    ground: Color(0xFFFFFFFF),
    raised: Color(0xFFF4F2F5),
    ink: Color(0xFF1D1A20),
    soft: Color(0xFF6A6470),
    accent: Color(0xFFC2184E),
    line: Color(0xFFE9E6EB),
    onAccent: Color(0xFFFFFFFF),
  );
  static const night = Skin(
    dark: true,
    ground: Color(0xFF19161C),
    raised: Color(0xFF26222A),
    ink: Color(0xFFF4F1F6),
    soft: Color(0xFFA8A1AE),
    accent: Color(0xFFFF7396),
    line: Color(0xFF322D37),
    onAccent: Color(0xFF2B0411),
  );

  /// The same, with the quiet words mixed from the colour they're on. Letters
  /// that join overlap, and see-through ones show it.
  static Skin on(Color c) => Skin(dark: true, ground: stage.ground, raised: stage.raised, ink: stage.ink, soft: Color.lerp(c, const Color(0xFFFFFFFF), .76)!, accent: stage.accent, line: stage.line, onAccent: stage.onAccent);

  /// On top of a cover's own colour, which is always deep.
  static const stage = Skin(
    dark: true,
    ground: Color(0xFF1B2226),
    raised: Color(0x1FFFFFFF),
    ink: Color(0xFFFFFFFF),
    soft: Color(0xC7FFFFFF),
    accent: Color(0xFFFF9DB5),
    line: Color(0x33FFFFFF),
    onAccent: Color(0xFF2B0411),
  );
}

class Skinned extends InheritedWidget {
  const Skinned({super.key, required this.skin, required super.child});
  final Skin skin;
  @override
  bool updateShouldNotify(Skinned o) => o.skin != skin;
}

extension SkinOf on BuildContext {
  Skin get skin => dependOnInheritedWidgetOfExactType<Skinned>()?.skin ?? Skin.day;
}

TextStyle tx(double size, {int weight = 400, Color? color, double height = 1.4, bool even = false}) => TextStyle(
  fontFamily: 'Plex',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  leadingDistribution: TextLeadingDistribution.even,
  fontFeatures: even ? const [FontFeature.tabularFigures()] : null,
  decoration: TextDecoration.none,
);

SystemUiOverlayStyle barsFor(bool dark) => SystemUiOverlayStyle(
  statusBarColor: const Color(0x00000000),
  systemNavigationBarColor: const Color(0x00000000),
  systemNavigationBarDividerColor: const Color(0x00000000),
  systemNavigationBarContrastEnforced: false,
  systemStatusBarContrastEnforced: false,
  statusBarBrightness: dark ? Brightness.dark : Brightness.light,
  statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
);
