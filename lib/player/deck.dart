import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'sound.dart';

/// YouTube refused, and why: 101 and 150 when the owner doesn't let it play
/// outside YouTube, 100 when it's gone.
class DeckRefusal implements Exception {
  const DeckRefusal(this.code);
  final int code;
}

/// YouTube's own player, as it gives it out: in view, with nothing drawn over
/// it, and quiet when the app is out of sight.
class Deck implements Voice {
  static const _home = 'https://dev.m7medpro.saltana';
  WebViewController? _web;
  var _ready = Completer<void>();

  final _at = StreamController<Duration>.broadcast(), _length = StreamController<Duration?>.broadcast();
  final _going = StreamController<bool>.broadcast(), _waiting = StreamController<bool>.broadcast();
  final _ended = StreamController<void>.broadcast(), _failed = StreamController<Object>.broadcast();

  /// The view, once there's been a video to show.
  final ValueNotifier<WebViewController?> view = ValueNotifier(null);

  @override
  Stream<Duration> get at => _at.stream;
  @override
  Stream<Duration?> get length => _length.stream;
  @override
  Stream<bool> get going => _going.stream;
  @override
  Stream<bool> get waiting => _waiting.stream;
  @override
  Stream<void> get ended => _ended.stream;
  @override
  Stream<Object> get failed => _failed.stream;

  Future<WebViewController> _open() async {
    if (_web != null) return _web!;
    final w = _web = WebViewController();
    await w.setJavaScriptMode(JavaScriptMode.unrestricted);
    await w.setBackgroundColor(const Color(0xFF000000));
    if (w.platform case final AndroidWebViewController a) await a.setMediaPlaybackRequiresUserGesture(false);
    await w.addJavaScriptChannel('Deck', onMessageReceived: (m) => _hear(jsonDecode(m.message) as Map));
    await w.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (r) => !r.isMainFrame || r.url.startsWith(_home) || r.url == 'about:blank' ? NavigationDecision.navigate : NavigationDecision.prevent,
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) _broke();
        },
      ),
    );
    await w.loadHtmlString(_page, baseUrl: '$_home/');
    view.value = w;
    return w;
  }

  void _broke() {
    // The page itself never came, so the next try starts from nothing.
    final was = _ready;
    _web = null;
    _ready = Completer<void>();
    if (!was.isCompleted) was.completeError(const DeckRefusal(0));
    _failed.add(const DeckRefusal(0));
  }

  void _hear(Map m) {
    switch (m['k']) {
      case 'ready':
        if (!_ready.isCompleted) _ready.complete();
      case 't':
        _at.add(Duration(milliseconds: ((m['t'] as num) * 1000).round()));
        final d = (m['d'] as num? ?? 0).toDouble();
        if (d > 0) _length.add(Duration(milliseconds: (d * 1000).round()));
      case 's':
        final s = m['s'] as int;
        _waiting.add(s == 3);
        if (s == 1) _going.add(true);
        if (s == 2) _going.add(false);
        if (s == 0) _ended.add(null);
      case 'e':
        m['e'] == 0 ? _broke() : _failed.add(DeckRefusal(m['e'] as int));
    }
  }

  Future<void> _do(String js) async {
    final w = _web;
    if (w == null || !_ready.isCompleted) return;
    await w.runJavaScript(js);
  }

  @override
  Future<void> load(String what, {Duration from = Duration.zero, bool play = true}) async {
    if (!RegExp(r'^[\w-]{6,20}$').hasMatch(what)) throw const DeckRefusal(2);
    final ready = _ready..future.ignore();
    final w = await _open();
    try {
      await ready.future.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      return _broke();
    } on DeckRefusal {
      return;
    }
    await w.runJavaScript('p.${play ? 'load' : 'cue'}VideoById({videoId:"$what",startSeconds:${from.inMilliseconds / 1000}})');
  }

  @override
  Future<void> play() => _do('p.playVideo()');
  @override
  Future<void> pause() => _do('p.pauseVideo()');
  @override
  Future<void> seek(Duration to) => _do('p.seekTo(${to.inMilliseconds / 1000},true)');
  @override
  Future<void> stop() => _do('p.stopVideo()');
  @override
  Future<void> volume(double v) => _do('p.setVolume(${(v * 100).round()})');

  static const _page = '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p,iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style></head>
<body><div id="p"></div><script>
var p,say=function(o){Deck.postMessage(JSON.stringify(o))};
function onYouTubeIframeAPIReady(){p=new YT.Player('p',{width:'100%',height:'100%',playerVars:{playsinline:1,rel:0,controls:0,fs:0,iv_load_policy:3,origin:'$_home',widget_referrer:'$_home'},
events:{onReady:function(){say({k:'ready'});setInterval(function(){if(p.getPlayerState()==1)say({k:'t',t:p.getCurrentTime(),d:p.getDuration()})},200)},
onStateChange:function(e){say({k:'s',s:e.data});if(e.data!=-1)say({k:'t',t:p.getCurrentTime(),d:p.getDuration()})},
onError:function(e){say({k:'e',e:e.data})}}})}
var s=document.createElement('script');s.src='https://www.youtube.com/iframe_api';s.onerror=function(){say({k:'e',e:0})};document.body.appendChild(s);
</script></body></html>''';
}
