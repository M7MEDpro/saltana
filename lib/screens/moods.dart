import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/song.dart';
import 'lists.dart';
import 'shell.dart';

/// A reason to play music, and the names people give their lists for it.
class Mood {
  const Mood(this.ar, this.en, this.hue, this.asked, [this.askedEn]);
  final String ar, en;
  final double hue;
  final List<String> asked;
  final List<String>? askedEn;
  String name(Words w) => w.arabic ? ar : en;
  List<String> names(Words w) => w.arabic ? asked : askedEn ?? asked;
}

const moods = [
  Mood('رومانسي', 'Romantic', 338, ['رومانسي', 'اغاني حب'], ['romantic', 'love songs']),
  Mood('حزين', 'Sad', 216, ['اغاني حزينه', 'حزين'], ['sad songs']),
  Mood('راب', 'Rap', 265, ['راب مصري', 'راب عربي'], ['rap', 'hip hop hits']),
  Mood('مهرجانات', 'Mahraganat', 18, ['مهرجانات']),
  Mood('طرب', 'Tarab', 40, ['طرب', 'زمن الفن الجميل']),
  Mood('أفراح', 'Party', 310, ['افراح', 'اغاني شعبي'], ['party', 'dance hits']),
  Mood('تمرين', 'Workout', 4, ['Arabic workout', 'gym'], ['workout', 'gym']),
  Mood('مذاكرة', 'Study', 168, ['lofi study']),
  Mood('أجنبي', 'Pop', 196, ['pop hits']),
  Mood('سفر وطريق', 'Road trip', 130, ['road trip', 'driving']),
];

final moodProvider = FutureProvider.family<List<Song>, (String, bool)>((ref, k) => ref.read(placesProvider).mood(moods.firstWhere((m) => m.ar == k.$1).names(Words(k.$2))), retry: (_, _) => null);

/// All of them, two by two.
class Moods extends ConsumerWidget {
  const Moods({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, big = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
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
          for (var i = 0; i < moods.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(children: [one(moods[i]), const SizedBox(width: 9), one(moods[i + 1])]),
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
