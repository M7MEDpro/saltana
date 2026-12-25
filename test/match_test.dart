import 'package:flutter_test/flutter_test.dart';
import 'package:saltana/data/match.dart';
import 'package:saltana/data/places.dart';
import 'package:saltana/data/song.dart';

import 'real.dart';

Song s(String t, String a, [int n = 200]) => Song(id: '$t$a$n', title: t, artist: a, seconds: n);

void main() {
  group('one song under many names', () {
    test('across alphabets', () {
      expect(sameSong(s('تملى معاك', 'عمرو دياب', 271), s('Tamly Maak', 'Amr Diab', 269)), isTrue);
      expect(sameSong(s('العالم الله', 'عمرو دياب', 246), s('El Alem Allah', 'Amr Diab', 244)), isTrue);
      expect(sameSong(s('بتمنى أنساك', 'شيرين', 173), s('Btmanna Ansak', 'Sherine', 172)), isTrue);
      expect(sameArtist('كولدبلاي', 'Coldplay'), isTrue);
      expect(sameArtist('كايروكى', 'Cairokee'), isTrue);
      expect(sameArtist('محمد حماقى', 'Mohamed Hamaki'), isTrue);
      expect(sameArtist('أم كلثوم', 'Umm Kulthum'), isTrue);
    });
    test('different songs stay apart', () {
      expect(sameSong(s('Yellow', 'Coldplay', 266), s('Yellow (Live)', 'Coldplay', 266)), isFalse);
      expect(sameSong(s('Hello', 'Adele', 295), s('Hello', 'Lionel Richie', 295)), isFalse);
      expect(sameSong(s('Hello', 'Adele', 295), s('Hello', 'Adele', 360)), isFalse);
      expect(sameSong(s('نور العين', 'عمرو دياب'), s('نور عيني', 'محمد منير')), isFalse);
      expect(sameSong(s('حبيبي', 'عمرو دياب'), s('حبيبتي', 'عمرو دياب')), isFalse);
      expect(sameSong(s('يا أنا يا لأ', 'عمرو دياب'), s('أنا عايش', 'عمرو دياب')), isFalse);
    });
    test('says nothing of names with no letters it knows', () {
      expect(sameSong(s('宇多田', 'ヒカル'), s('東京', '事変')), isFalse);
      expect(sameSong(s('', ''), s('', '')), isFalse);
    });
    test('brackets everyone knows are dropped, the others are kept', () {
      expect(nameOf('Yellow (Remastered 2011)').shown, 'Yellow');
      expect(nameOf('Get Lucky (feat. Pharrell Williams)').shown, 'Get Lucky');
      expect(nameOf('Hey Jude - Remastered 2015').shown, 'Hey Jude');
      expect(nameOf('Yellow (Live in Sydney)').shown, 'Yellow (Live in Sydney)');
      expect(nameOf('(Everything I Do) I Do It for You').letters, 'i do it for you');
      expect(nameOf('(...)').core, isNotEmpty);
    });
  });

  group('real searches', () {
    for (final (k, title, artist) in [
      ('tamally', 'تملى معاك', 'عمرو دياب'),
      ('tamally_en', 'تملى معاك', 'عمرو دياب'),
      ('yellow', 'Yellow', 'Coldplay'),
      ('umm', 'الف ليله وليله', 'ام كلثوم'),
      ('adele', 'Hello', 'أديل'),
      ('bohemian', 'Bohemian Rhapsody', 'Queen'),
    ]) {
      test(k, () {
        final q = searches.firstWhere((x) => x.$1 == k).$2;
        var all = answers(k);
        all = [for (final x in all) if (!lifted(x, all)) x];
        final r = rank(q, all);
        expect((r.first.title, r.first.artist), (title, artist));
        // The real one is there once.
        expect(r.where((x) => sameSong(x, r.first)).length, 1);
      });
    }
    test('nobody else may hand out her song', () {
      final all = answers('adele');
      for (final x in all.where((x) => x.at(From.audius) != null && plain(x.title).contains('adele hello'))) {
        expect(lifted(x, all), isTrue, reason: '${x.title} by ${x.artist}');
      }
    });
    test('a singer search gives that singer', () {
      for (final (k, who) in [('mounir', 'محمد منير'), ('cairokee', 'Cairokee'), ('wegz', 'Wegz'), ('hamaki', 'Mohamed Hamaki')]) {
        final r = rank(searches.firstWhere((x) => x.$1 == k).$2, answers(k)).take(8);
        expect(r.every((x) => sameArtist(x.artist, who)), isTrue, reason: '$k ${r.map((x) => x.artist)}');
      }
    });
  });

  test('a singer and a song that is one word in one place and two in another', () {
    Song s(String t, String a, int w) => Song(id: '$t$a', title: t, artist: a, sources: const [], weight: w / 100);
    final out = rank('حماقي ما بلاش', [s("حماقي – ما بلاش", "Melo'Dine", 50), s('ما بلاش (Hijazi Remix)', 'Mohamed Hamaki', 48), s('Mabalash', 'Mohamed Hamaki', 46), s('بتدارى', 'Mohamed Hamaki', 42)]);
    expect((out.first.title, out.first.artist), ('Mabalash', 'Mohamed Hamaki'));
  });
}
