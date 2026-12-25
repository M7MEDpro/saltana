import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/song.dart';
import '../player/player.dart';
import 'lists.dart';
import 'shell.dart';

/// A reason to play music, and the names people give their lists for it.
class Mood {
  const Mood(this.ar, this.en, this.hue, this.asked, {this.askedEn, this.kind, this.keyed = false});
  final String ar, en;
  final double hue;
  final List<String> asked;
  final List<String>? askedEn;

  /// Filled with free songs of this kind instead, which play with the phone
  /// locked too.
  final String? kind;

  /// Hardly any of it is found without a key, so it's only shown with one.
  final bool keyed;
  String name(Words w) => w.arabic ? ar : en;
  List<String> names(Words w) => w.arabic ? asked : askedEn ?? asked;
}

const moods = [
  Mood('جديد', 'New', 88, ['اغاني عربيه جديده', 'جديد عربي'], askedEn: ['new music', 'new hits']),
  Mood('رومانسي', 'Romantic', 338, ['رومانسي', 'اغاني حب'], askedEn: ['romantic', 'love songs']),
  Mood('حزين', 'Sad', 216, ['اغاني حزينه', 'حزين'], askedEn: ['sad songs']),
  Mood('راب', 'Rap', 265, ['راب مصري', 'راب عربي'], askedEn: ['rap', 'hip hop hits']),
  Mood('مهرجانات', 'Mahraganat', 18, ['مهرجانات']),
  Mood('أفراح', 'Party', 310, ['افراح', 'اغاني شعبي'], askedEn: ['party', 'dance hits']),
  Mood('تسعينات', 'Nineties', 40, ['اغاني التسعينات', 'تسعينات'], askedEn: ['90s hits', '90s']),
  Mood('أندرجراوند', 'Indie', 288, ['اندرجراوند', 'Egyptian indie'], askedEn: ['indie hits', 'indie']),
  Mood('تمرين', 'Workout', 4, ['Arabic workout', 'gym'], askedEn: ['workout', 'gym']),
  Mood('مذاكرة', 'Study', 168, [], kind: 'Lo-Fi'),
  Mood('أجنبي', 'Pop', 196, ['pop hits']),
  Mood('سفر وطريق', 'Road trip', 130, ['road trip', 'driving']),
  Mood('طرب', 'Tarab', 60, ['طرب', 'زمن الفن الجميل'], keyed: true),
  Mood('خليجي', 'Khaleeji', 240, ['خليجي'], keyed: true),
];

/// Only what plays at a tap, and it grows while the rest is looked for. It's
/// kept for a few days, so that it's there at once the next time.
final moodProvider = StreamProvider.family<List<Song>, (String, bool)>((ref, k) async* {
  final m = moods.firstWhere((m) => m.ar == k.$1), places = ref.read(placesProvider), video = ref.read(videoPlaceProvider), store = ref.read(storeProvider);
  final file = 'mood_${m.en}_${k.$2 ? 'ar' : 'en'}', was = store.read(file), day = DateTime.now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  if (was is Map && was['v'] == 1 && day - (was['day'] as int) < 3) {
    yield [for (final s in was['songs'] as List) Song.of(s as Map)];
    return;
  }
  var got = const <Song>[];
  if (m.kind case final kind?) {
    yield got = await places.kind(kind);
  } else {
    final all = (await places.mood(m.names(Words(k.$2)))).map(ref.read(libraryProvider).known).toList();
    await for (final l in video.whole(all)) {
      got = l;
      if (l.length > 3) yield l;
    }
    if (got.length < 4) yield all;
  }
  if (got.length > 3) store.write(file, () => {'v': 1, 'day': day, 'songs': [for (final s in got) s.toJson()]});
}, retry: (_, _) => null);

/// All of them, two by two.
class Moods extends ConsumerWidget {
  const Moods({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, big = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final keyed = ref.watch(videoPlaceProvider).key != null, shown = [for (final m in moods) if (keyed || !m.keyed) m];
    Widget one(Mood m) {
      final j = Juice.hue(m.hue, .46);
      return Expanded(
        child: Press(
          onTap: () => ref.read(tabProvider.notifier).open(MoodPage(m)),
          label: m.name(w),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(color: j.top, borderRadius: BorderRadius.circular(12)),
            child: ExcludeSemantics(child: Text(m.name(w), textScaler: big, style: tx(17, weight: 600, color: const Color(0xFFFFFFFF), height: 1.3))),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(children: [one(shown[i]), const SizedBox(width: 9), one(shown[i + 1])]),
            ),
        ],
      ),
    );
  }
}

class MoodPage extends ConsumerWidget {
  const MoodPage(this.mood, {super.key});
  final Mood mood;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, k = (mood.ar, w.arabic);
    return SongsPage(title: mood.name(w), songs: ref.watch(moodProvider(k)), again: () => ref.invalidate(moodProvider(k)));
  }
}
