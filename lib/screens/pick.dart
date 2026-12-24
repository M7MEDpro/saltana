import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/held.dart';
import '../core/icons.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/settings.dart';
import '../data/song.dart';
import '../player/player.dart';
import 'actions.dart';
import 'settings.dart';
import 'shell.dart';

final _video = RegExp(r'youtube\.com/(?:watch\?(?:.*&)?v=|shorts/)([\w-]{11})');

/// The video an address is for, if it's for one.
String? videoIn(String? url) => url == null ? null : _video.firstMatch(url)?[1];

/// YouTube's own search, opened on the song. Whichever video is tapped is the
/// one it plays from then on.
class PickVideo extends ConsumerStatefulWidget {
  const PickVideo(this.song, {super.key});
  final Song song;
  @override
  ConsumerState<PickVideo> createState() => _PickVideoState();
}

class _PickVideoState extends ConsumerState<PickVideo> {
  WebViewController? _web;
  bool _ready = false, _failed = false, _done = false;

  @override
  void initState() {
    super.initState();
    if (WebViewPlatform.instance == null) return;
    final web = _web = WebViewController();
    unawaited(() async {
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.setNavigationDelegate(
        NavigationDelegate(
          // Its links to its own app would leave this one behind.
          onNavigationRequest: (r) {
            if (videoIn(r.url) case final id?) {
              _pick(id);
              return NavigationDecision.prevent;
            }
            return r.url.startsWith('http') ? NavigationDecision.navigate : NavigationDecision.prevent;
          },
          onUrlChange: (c) {
            if (videoIn(c.url) case final id?) _pick(id);
          },
          onPageFinished: (_) => mounted ? setState(() => _ready = true) : null,
          onWebResourceError: (e) => (e.isForMainFrame ?? false) && mounted && !_done ? setState(() => _failed = true) : null,
        ),
      );
      _load();
    }());
  }

  void _load() {
    setState(() => _failed = _ready = false);
    unawaited(_web?.loadRequest(Uri.https('m.youtube.com', '/results', {'search_query': '${widget.song.title} ${widget.song.artist}'.trim()})));
  }

  void _pick(String id) {
    if (_done || !mounted) return;
    _done = true;
    final player = ref.read(playerProvider.notifier);
    // It would go on playing in here otherwise.
    unawaited(_web?.loadRequest(Uri.parse('about:blank')));
    Navigator.pop(context);
    unawaited(player.settle(widget.song, Source(From.youtube, id)));
    // Said once, by when it has become a chore.
    final set = ref.read(settingsProvider), w = context.w, tabs = ref.read(tabProvider.notifier), stage = ref.read(stageProvider.notifier);
    ref.read(settingsProvider.notifier).set(set.copy(picks: set.picks + 1));
    if (set.picks + 1 != 4 || set.key != null) return;
    note(ref, w.keyTired, action: w.keyShow, onTap: () {
      stage.close();
      tabs.open(const SettingsPage());
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = context.w, s = context.skin, pad = MediaQuery.viewPaddingOf(context), song = widget.song;
    return ColoredBox(
      color: s.ground,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(start: 20, end: 8, top: pad.top + 8, bottom: 10),
            child: Row(
              children: [
                Cover(song, size: 48),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.pickTitle, style: tx(18, weight: 700, color: s.ink, height: 1.35)),
                      Text(w.pickWhy, style: tx(14, color: s.soft)),
                    ],
                  ),
                ),
                IconTap(Ic.x, label: w.close, size: 22, onTap: () => Navigator.pop(context)),
              ],
            ),
          ),
          Expanded(
            child: _failed
                ? Center(child: Empty(title: w.offlineTitle, sub: w.cantReach, action: w.retry, onTap: _load))
                : Stack(
                    children: [
                      if (_web != null) Positioned.fill(child: WebViewWidget(controller: _web!)),
                      if (!_ready) Positioned.fill(child: ColoredBox(color: s.ground, child: const Center(child: Holding()))),
                    ],
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              color: s.ground,
              border: Border(top: BorderSide(color: s.line)),
            ),
            padding: EdgeInsets.fromLTRB(20, 10, 20, pad.bottom + 10),
            child: Row(
              children: [
                Expanded(
                  child: Btn(
                    w.taste,
                    tight: true,
                    onTap: () async {
                      final say = ref.read(noteProvider.notifier);
                      if (!await ref.read(playerProvider.notifier).taste(song)) say.say(w.noTaste);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Btn(
                    w.attach,
                    tight: true,
                    onTap: () async {
                      final say = ref.read(noteProvider.notifier), ok = await attachFile(ref, song).catchError((_) => false);
                      if (!ok || !context.mounted) return;
                      Navigator.pop(context);
                      say.say(w.attached);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
