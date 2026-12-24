import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'core/skin.dart';
import 'core/words.dart';
import 'data/library.dart';
import 'data/settings.dart';
import 'data/store.dart';
import 'player/handler.dart';
import 'player/sound.dart';
import 'screens/actions.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Older phones leave a strip of their own at the bottom unless asked.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  _credits();
  final store = Store(Directory('${(await getApplicationSupportDirectory()).path}/saltana'));
  final remote = await AudioService.init(
    builder: Remote.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'dev.m7medpro.saltana.playing',
      androidNotificationChannelName: 'سلطنة',
      androidNotificationIcon: 'drawable/ic_note',
      androidStopForegroundOnPause: true,
    ),
  );
  await Sound.ready();
  final container = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
  remote.follow(container);
  // Whatever is still waiting to be written goes down before we're put away.
  AppLifecycleListener(onPause: store.flush);
  runApp(UncontrolledProviderScope(container: container, child: const App()));
}

void _credits() {
  for (final (name, file) in const [('Marhey', 'Marhey-OFL'), ('IBM Plex Sans Arabic', 'Plex-OFL')]) {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/fonts/$file.txt'));
    });
  }
}

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (lang, look) = ref.watch(settingsProvider.select((s) => (s.lang, s.look)));
    return MaterialApp(
      title: 'سلطنة',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootKey,
      locale: lang == null ? null : Locale(lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _theme(Skin.day),
      darkTheme: _theme(Skin.night),
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][look.index],
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => Skinned(
        skin: Theme.of(context).brightness == Brightness.dark ? Skin.night : Skin.day,
        child: Worded(
          words: Words(Localizations.localeOf(context).languageCode == 'ar'),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
      home: const Shell(),
    );
  }

  ThemeData _theme(Skin s) => ThemeData(
    brightness: s.dark ? Brightness.dark : Brightness.light,
    fontFamily: 'Plex',
    scaffoldBackgroundColor: s.ground,
    colorScheme: ColorScheme.fromSeed(seedColor: s.accent, brightness: s.dark ? Brightness.dark : Brightness.light, primary: s.accent, surface: s.ground, onSurface: s.ink),
    textSelectionTheme: TextSelectionThemeData(cursorColor: s.accent, selectionColor: s.accent.withValues(alpha: .28), selectionHandleColor: s.accent),
    splashFactory: NoSplash.splashFactory,
  );
}
