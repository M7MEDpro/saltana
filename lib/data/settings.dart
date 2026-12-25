import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'library.dart';

enum Look { phone, light, dark }

@immutable
class Settings {
  const Settings({this.lang, this.look = Look.phone, this.key, this.wifiOnly = true, this.big = false, this.typed = const [], this.goOn = true, this.room = 250});

  /// 'ar', 'en', or the phone's own when null.
  final String? lang;
  final Look look;

  /// The listener's own YouTube key.
  final String? key;

  /// Only save songs when it costs nothing.
  final bool wifiOnly;

  /// Bigger lyrics.
  final bool big;

  /// Whether songs like the last one follow when a list runs out.
  final bool goOn;

  /// Megabytes the app may fill by itself with songs for when there's no net.
  final int room;

  /// The last things searched for.
  final List<String> typed;

  Settings copy({String? Function()? lang, Look? look, String? Function()? key, bool? wifiOnly, bool? big, bool? goOn, int? room, List<String>? typed}) => Settings(
    lang: lang == null ? this.lang : lang(),
    look: look ?? this.look,
    key: key == null ? this.key : key(),
    wifiOnly: wifiOnly ?? this.wifiOnly,
    big: big ?? this.big,
    goOn: goOn ?? this.goOn,
    room: room ?? this.room,
    typed: typed ?? this.typed,
  );
}

final settingsProvider = NotifierProvider<SettingsKeeper, Settings>(SettingsKeeper.new);

class SettingsKeeper extends Notifier<Settings> {
  @override
  Settings build() {
    final j = ref.read(storeProvider).read('settings');
    if (j is! Map) return const Settings();
    return Settings(
      lang: j['lang'] as String?,
      look: Look.values.asNameMap()[j['look']] ?? Look.phone,
      key: j['key'] as String?,
      wifiOnly: j['wifiOnly'] != false,
      big: j['big'] == true,
      goOn: j['goOn'] != false,
      room: j['room'] as int? ?? 250,
      typed: [...?(j['typed'] as List?)?.whereType<String>()],
    );
  }

  void set(Settings s) {
    state = s;
    ref.read(storeProvider).write('settings', () => {
      'lang': ?s.lang,
      'look': s.look.name,
      'key': ?s.key,
      'wifiOnly': s.wifiOnly,
      'big': s.big,
      'goOn': s.goOn,
      'room': s.room,
      'typed': s.typed,
    });
  }

  void typed(String q) => set(state.copy(typed: [q, ...state.typed.where((x) => x != q)].take(12).toList()));
}
