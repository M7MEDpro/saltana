import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'core/bits.dart';
import 'core/skin.dart';
import 'core/words.dart';
import 'data/library.dart';
import 'data/mishaps.dart';
import 'data/settings.dart';
import 'data/store.dart';
import 'player/handler.dart';
import 'player/sound.dart';
import 'screens/actions.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    Mishaps.note(d.exception, d.stack);
  };
  PlatformDispatcher.instance.onError = (e, at) {
    debugPrint('$e\n$at');
    Mishaps.note(e, at);
    return true;
  };
  // One part that fails leaves a gap, and the rest goes on.
  if (kReleaseMode) ErrorWidget.builder = (_) => const SizedBox.shrink();
  // Older phones leave a strip of their own at the bottom unless asked.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  _credits();
  await _open();
}

Future<void> _open() async {
  try {
    await _start();
  } catch (e, at) {
    Mishaps.note(e, at);
    runApp(Shut(again: _open));
  }
}

Future<void> _start() async {
  final store = Store(Directory('${(await getApplicationSupportDirectory()).path}/saltana'));
  Mishaps.open(store);
  final container = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
  // The lock screen is worth a short wait, but not the whole app.
  await _remote(container).timeout(const Duration(seconds: 6), onTimeout: () {});
  // Whatever is still waiting to be written goes down before we're put away.
  _pause?.dispose();
  _pause = AppLifecycleListener(onPause: store.flush);
  runApp(UncontrolledProviderScope(container: container, child: const App()));
}

AppLifecycleListener? _pause;

Future<void> _remote(ProviderContainer container) async {
  try {
    await Sound.ready();
    final remote = await AudioService.init(
      builder: Remote.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'dev.m7medpro.saltana.playing',
        androidNotificationChannelName: 'سلطنة',
        androidNotificationIcon: 'drawable/ic_note',
        androidStopForegroundOnPause: true,
      ),
    );
    remote.follow(container);
  } catch (e, at) {
    Mishaps.note(e, at);
  }
}

/// All there is to see when the app can't open, with a way to try again.
class Shut extends StatelessWidget {
  const Shut({super.key, required this.again});
  final VoidCallback again;
  @override
  Widget build(BuildContext context) {
    final ar = PlatformDispatcher.instance.locale.languageCode == 'ar', w = Words(ar);
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: MediaQuery.fromView(
        view: View.of(context),
        child: Skinned(
          skin: Skin.night,
          child: Worded(
            words: w,
            child: ColoredBox(color: Skin.night.ground, child: Center(child: Empty(title: w.shutTitle, sub: w.shutSub, action: w.retry, onTap: again))),
          ),
        ),
      ),
    );
  }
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
