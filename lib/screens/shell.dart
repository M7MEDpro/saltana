import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/icons.dart';
import '../core/motion.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/stash.dart';
import '../player/player.dart';
import 'actions.dart';
import 'bring.dart';
import 'home.dart';
import 'library.dart';
import 'now.dart';
import 'search.dart';

final tabProvider = NotifierProvider<Tabs, int>(Tabs.new);

class Tabs extends Notifier<int> {
  final keys = List.generate(3, (_) => GlobalKey<NavigatorState>());
  @override
  int build() => 0;

  void to(int i) {
    // Tapping the tab you're on goes back to its beginning.
    if (i == state) keys[i].currentState?.popUntil((r) => r.isFirst);
    state = i;
  }

  /// Opens a page in the tab that's showing, with the player out of the way.
  void open(Widget page) {
    ref.read(stageProvider.notifier).close();
    keys[state].currentState?.push(Turn<void>(page));
  }
}

/// Whether the player is open, and its lyrics.
final stageProvider = NotifierProvider<Opened, ({bool full, bool words})>(Opened.new);

class Opened extends Notifier<({bool full, bool words})> {
  @override
  ({bool full, bool words}) build() => (full: false, words: false);
  void open() => state = (full: true, words: state.words);
  void close() => state = (full: false, words: false);
  void words(bool on) => state = (full: true, words: on);
}

const tabsHeight = 62.0, dockHeight = 60.0, videoDock = 200.0;

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> with WidgetsBindingObserver {
  final _seen = {0};
  Timer? _fill;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _shared());
    // What's kept for offline follows what's played, once things are quiet.
    ref.listenManual(libraryProvider.select((l) => (l.liked, l.counts)), (_, _) => _stash());
    _stash();
    // Opened with no net, the first page fills up once there is one.
    ref.listenManual(onlineProvider, (_, on) {
      if (on && ref.read(chartProvider).hasError) ref.invalidate(chartProvider);
    });
  }

  void _stash() {
    _fill?.cancel();
    _fill = Timer(const Duration(seconds: 15), () => unawaited(ref.read(stashProvider).run()));
  }

  /// Sharing a playlist from Spotify to here opens it here.
  Future<void> _shared() async {
    final text = await ref.read(phoneProvider).shared().catchError((_) => null);
    if (text != null && text.trim().isNotEmpty && mounted) openLink(ref, text.trim());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fill?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) ref.read(playerProvider.notifier).away(true);
    if (s == AppLifecycleState.resumed) {
      ref.read(playerProvider.notifier).away(false);
      unawaited(_shared());
      _stash();
    }
  }

  void _back() {
    final open = ref.read(stageProvider), tab = ref.read(tabProvider), tabs = ref.read(tabProvider.notifier);
    if (open.words) return ref.read(stageProvider.notifier).words(false);
    if (open.full) return ref.read(stageProvider.notifier).close();
    if (tabs.keys[tab].currentState?.canPop() ?? false) return tabs.keys[tab].currentState!.pop();
    if (tab != 0) return tabs.to(0);
    unawaited(SystemNavigator.pop());
  }

  @override
  Widget build(BuildContext context) {
    final skin = context.skin, w = context.w, tab = ref.watch(tabProvider), tabs = ref.read(tabProvider.notifier);
    _seen.add(tab);
    final song = ref.watch(playerProvider.select((p) => p.song)), video = ref.watch(playerProvider.select((p) => p.video));
    final open = ref.watch(stageProvider), bottom = MediaQuery.viewPaddingOf(context).bottom;
    final dock = song == null ? 0.0 : (video ? videoDock : dockHeight) + 12;
    // The keyboard slides over the player; nothing under it is taken apart.
    final under = max(tabsHeight + bottom + dock, MediaQuery.viewInsetsOf(context).bottom);
    if (song != null) {
      final cover = coverOf(ref, song);
      Future.microtask(() => ref.read(juiceProvider.notifier).from(cover));
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) => did ? null : _back(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: barsFor(open.full || skin.dark),
        child: ColoredBox(
          color: skin.ground,
          child: Stack(
            children: [
              // Lists run on underneath, and end clear of everything.
              Positioned.fill(
                child: ExcludeSemantics(
                  excluding: open.full,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(padding: MediaQuery.paddingOf(context).copyWith(bottom: under)),
                    child: IndexedStack(
                      index: tab,
                      children: [
                        for (final (i, page) in const [Home(), Search(), LibraryPage()].indexed)
                          _seen.contains(i) ? HeroControllerScope.none(child: Navigator(key: tabs.keys[i], onGenerateRoute: (_) => Turn<void>(page))) : const SizedBox(),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: tabsHeight + bottom,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: skin.ground,
                    border: Border(top: BorderSide(color: skin.line)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottom),
                    child: Row(
                      children: [
                        for (final (i, (icon, on, name)) in [(Ic.home, Ic.homeOn, w.home), (Ic.find, Ic.find, w.search), (Ic.shelf, Ic.shelf, w.library)].indexed)
                          Expanded(
                            child: Press(
                              onTap: () => tabs.to(i),
                              label: name,
                              on: i == tab,
                              scale: .92,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Glyph(i == tab ? on : icon, size: 25, color: i == tab ? skin.ink : skin.soft, weight: i == tab ? 2.5 : 1.9),
                                  const SizedBox(height: 2),
                                  ExcludeSemantics(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                                      style: tx(12, weight: i == tab ? 600 : 500, color: i == tab ? skin.ink : skin.soft, height: 1.3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (song != null) Positioned.fill(key: const ValueKey('now'), child: NowPlaying(bottom: tabsHeight + bottom + 6)),
              Positioned(
                key: const ValueKey('note'),
                left: 12,
                right: 12,
                bottom: open.full ? bottom + 16 : under + 4,
                child: const _NoteBar(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteBar extends ConsumerStatefulWidget {
  const _NoteBar();
  @override
  ConsumerState<_NoteBar> createState() => _NoteBarState();
}

class _NoteBarState extends ConsumerState<_NoteBar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), reverseDuration: const Duration(milliseconds: 160));
  Note? _shown;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _c.value = 0;
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(noteProvider, (_, n) {
      _t?.cancel();
      if (n == null) {
        _c.reverse();
        return;
      }
      setState(() => _shown = n);
      _c.forward(from: 0);
      // Longer when there's something to do about it.
      _t = Timer(Duration(seconds: n.action == null ? 3 : 6), () => ref.read(noteProvider.notifier).hush(n));
    });
    final n = _shown, s = context.skin;
    if (n == null) return const SizedBox();
    final back = s.dark ? const Color(0xFFF4F1F6) : const Color(0xFF1D1A20), ink = s.dark ? const Color(0xFF1D1A20) : const Color(0xFFFFFFFF);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = easeOut.transform(_c.value);
        return IgnorePointer(
          ignoring: t < .5,
          child: Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child)),
        );
      },
      child: Semantics(
        liveRegion: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
          decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Expanded(
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: Text(n.text, style: tx(15, weight: 500, color: ink))),
              ),
              if (n.action != null)
                Press(
                  onTap: () {
                    n.onTap?.call();
                    ref.read(noteProvider.notifier).hush(n);
                  },
                  label: n.action,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                    child: ExcludeSemantics(
                      child: Text(n.action!, style: tx(15, weight: 700, color: s.dark ? const Color(0xFFB01145) : const Color(0xFFFF9DB5))),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
