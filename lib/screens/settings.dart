import 'dart:async';

import 'package:flutter/material.dart' show LicensePage, MaterialPageRoute;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/bits.dart';
import '../core/page.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/mishaps.dart';
import '../data/settings.dart';
import '../data/stash.dart';
import '../version.dart';
import 'actions.dart';
import 'lyrics.dart' show Toggle;
import 'shell.dart';

/// Megabytes to choose from for the songs kept for offline.
const rooms = [0, 250, 500, 1024, 2048, 5120];

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, set = ref.watch(settingsProvider), to = ref.read(settingsProvider.notifier), phone = ref.read(phoneProvider);
    final bytes = ref.watch(libraryProvider.select((l) => l.bytes)), stashed = ref.watch(libraryProvider.select(Stash.used));
    return Sheaf(
      title: w.settings,
      after: 30,
      slivers: [
        SliverList.list(
          children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(w.settings, style: tx(27, weight: 700, color: s.ink))),
            Heading(w.look, top: 18),
            Chips([w.lookPhone, w.light, w.dark], at: set.look.index, onPick: (i) => to.set(set.copy(look: Look.values[i]))),
            Heading(w.language),
            Chips(
              [w.lookPhone, 'العربية', 'English'],
              at: set.lang == null ? 0 : (set.lang == 'ar' ? 1 : 2),
              onPick: (i) => to.set(set.copy(lang: () => const [null, 'ar', 'en'][i])),
            ),
            Heading(w.offline),
            Chips(
              [for (final n in rooms) w.room(n)],
              at: rooms.indexOf(set.room),
              onPick: (i) {
                to.set(set.copy(room: rooms[i]));
                unawaited(ref.read(stashProvider).run());
              },
            ),
            Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: Text(w.offlineSub, style: tx(14, color: s.soft, height: 1.5))),
            if (set.room > 0) PlainRow(min: 48, title: w.filled, onTap: null, end: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: Text(w.size(stashed), style: tx(15.5, color: s.soft)))),
            Heading(w.saves),
            PlainRow(
              min: 54,
              title: w.wifiOnly,
              onTap: () {
                to.set(set.copy(wifiOnly: !set.wifiOnly));
                ref.read(downloadsProvider.notifier).go();
              },
              end: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: Toggle(on: set.wifiOnly)),
            ),
            PlainRow(min: 54, title: w.space, onTap: null, end: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: Text(w.size(bytes), style: tx(15.5, color: s.soft)))),
            Heading(w.playing),
            PlainRow(
              min: 54,
              title: w.goOn,
              sub: w.goOnSub,
              onTap: () => to.set(set.copy(goOn: !set.goOn)),
              end: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: Toggle(on: set.goOn)),
            ),
            Heading(w.about),
            PlainRow(min: 54, title: w.advanced, onTap: () => ref.read(tabProvider.notifier).open(_Text(w.keyTitle, w.keyWhy, const _Key()))),
            PlainRow(min: 54, title: w.credits, onTap: () => ref.read(tabProvider.notifier).open(_Text(w.credits, w.aboutText))),
            PlainRow(min: 54, title: w.privacy, onTap: () => ref.read(tabProvider.notifier).open(_Text(w.privacy, w.privacyText))),
            PlainRow(
              min: 54,
              title: w.licences,
              onTap: () => unawaited(rootKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => const LicensePage(applicationName: 'سلطنة')))),
            ),
            PlainRow(min: 54, title: w.openSettings, onTap: () => unawaited(phone.settings())),
            PlainRow(min: 54, title: w.report, sub: w.reportSub, onTap: () => unawaited(phone.share('$home/issues\n\n${Mishaps.report}'))),
            PlainRow(min: 48, title: w.versionName, onTap: null, end: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: Text(version, style: tx(15.5, color: s.soft)))),
          ],
        ),
      ],
    );
  }
}

/// A page with something to read on it.
class _Text extends StatelessWidget {
  const _Text(this.title, this.text, [this.under]);
  final String title, text;
  final Widget? under;
  @override
  Widget build(BuildContext context) => Sheaf(
    title: title,
    after: 30,
    slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tx(25, weight: 700, color: context.skin.ink)),
              const SizedBox(height: 8),
              Text(text, style: tx(15.5, color: context.skin.soft, height: 1.6)),
            ],
          ),
        ),
      ),
      if (under != null) SliverToBoxAdapter(child: under),
    ],
  );
}

class _Key extends ConsumerStatefulWidget {
  const _Key();
  @override
  ConsumerState<_Key> createState() => _KeyState();
}

class _KeyState extends ConsumerState<_Key> {
  late final _t = TextEditingController(text: ref.read(settingsProvider).key ?? '');
  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _save() {
    final w = context.w, k = _t.text.trim(), to = ref.read(settingsProvider.notifier);
    FocusManager.instance.primaryFocus?.unfocus();
    if (k.isNotEmpty && !RegExp(r'^[\w-]{30,}$').hasMatch(k)) return note(ref, w.keyBad);
    to.set(ref.read(settingsProvider).copy(key: () => k.isEmpty ? null : k));
    note(ref, k.isEmpty ? w.removed : w.keySaved);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(
          _t,
          hint: 'AIza',
          plain: true,
          onDone: (_) => _save(),
          end: Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Btn(context.w.save, tight: true, fill: context.skin.ground.withValues(alpha: 0), ink: context.skin.accent, onTap: _save),
          ),
        ),
        const SizedBox(height: 10),
        Btn(context.w.keyHow, tight: true, onTap: () => ref.read(phoneProvider).open('https://developers.google.com/youtube/v3/getting-started')),
      ],
    ),
  );
}
