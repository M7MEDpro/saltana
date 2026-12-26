import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../version.dart';
import 'downloads.dart';
import 'library.dart';

/// A version newer than this one, when there is one. There's no store to tell
/// the listener, so the app looks for itself, once a day at most.
final newerProvider = AsyncNotifierProvider<Newer, String?>(Newer.new, retry: (_, _) => null);

class Newer extends AsyncNotifier<String?> {
  Map _was = const {};

  @override
  Future<String?> build() async {
    final store = ref.read(storeProvider), day = DateTime.now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    if (store.read('newer') case final Map m) _was = m;
    if (_was['day'] != day) {
      try {
        final to = await ref.read(netProvider).sends(Uri.parse('$home/releases/latest'));
        final v = RegExp(r'/tag/v?(\d+(?:\.\d+)*)$').firstMatch(to ?? '')?.group(1);
        if (!ref.mounted) return null;
        if (v != null) _write({..._was, 'day': day, 'v': v});
      } catch (_) {
        // It'll be asked again the next time the app is opened.
      }
    }
    final v = _was['v'];
    return v is String && v != _was['no'] && isNewer(v, version) ? v : null;
  }

  void _write(Map m) {
    _was = m;
    ref.read(storeProvider).write('newer', () => m);
  }

  /// Not that one, thank you. The next will be told of again.
  void hush() {
    final v = state.value;
    if (v == null) return;
    _write({..._was, 'no': v});
    state = const AsyncData(null);
  }
}

bool isNewer(String a, String b) {
  List<int> parts(String v) => [for (final p in v.split('.')) int.tryParse(p) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final m = i < x.length ? x[i] : 0, n = i < y.length ? y[i] : 0;
    if (m != n) return m > n;
  }
  return false;
}
