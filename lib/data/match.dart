import 'dart:math';

import 'song.dart';

/// Telling whether two places mean the same song, when one writes تملي معاك by
/// عمرو دياب and the other Tamally Maak by Amr Diab.

final _marks = RegExp('[\u064B-\u065F\u0670\u0640\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]');
final _arabic = RegExp('[\u0600-\u06FF]');
bool isArabic(String s) => _arabic.hasMatch(s);

const _folds = {
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي', 'ء': '', //
  'گ': 'ك', 'ک': 'ك', 'ڤ': 'ف', 'پ': 'ب', 'چ': 'ج', 'ی': 'ي',
  '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4', '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ç': 'c', 'č': 'c', 'ć': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i',
  'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'š': 's', 'ş': 's', 'ß': 'ss',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ý': 'y', 'ž': 'z', 'ğ': 'g', 'æ': 'ae', 'œ': 'oe', '&': ' ',
};

/// Takes out the marks that are there only for show.
String tidy(String s) => s.replaceAll(_marks, '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// The same few hundred names are compared over and over in one search, so
/// what was worked out about them is kept.
String Function(String) _kept(String Function(String) work) {
  final had = <String, String>{};
  return (s) {
    if (had.length > 6000) had.clear();
    return had[s] ??= work(s);
  };
}

/// Lower case, plain letters and single spaces.
final plain = _kept(_plain);
final _quotes = RegExp("['’‘`´]"), _others = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

String _plain(String s) {
  final b = StringBuffer();
  for (final c in s.replaceAll(_marks, '').toLowerCase().split('')) {
    b.write(_folds[c] ?? c);
  }
  return b
      .toString()
      .replaceAll(_quotes, '')
      .replaceAll(_others, ' ')
      .trim();
}

const _ar = {
  'ب': 'b', 'ت': 't', 'ط': 't', 'ث': 's', 'ج': 'g', 'غ': 'g', 'ح': 'h', 'خ': 'h', 'ه': 'h', 'د': 'd', 'ض': 'd', //
  'ذ': 'z', 'ز': 'z', 'ظ': 'z', 'ر': 'r', 'س': 's', 'ش': 's', 'ص': 's', 'ف': 'f', 'ق': 'k', 'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n',
};
const _la = {
  'b': 'b', 'p': 'b', 't': 't', 'g': 'g', 'j': 'g', 'h': 'h', '7': 'h', '5': 'h', 'd': 'd', 'z': 'z', 'r': 'r', 's': 's', //
  'f': 'f', 'v': 'f', 'k': 'k', 'q': 'k', 'c': 'k', '9': 's', 'l': 'l', 'm': 'm', 'n': 'n', 'x': 'ks',
};
const _articles = {'el', 'al', 'il', 'the', 'l'};

/// What's left of a name once the vowels and the ways of spelling it have been
/// taken out: عمرو and Amr both come down to "mr".
final bones = _kept(_bones);
final _hush = RegExp('sch|sh|ch'), _soft = RegExp('c(?=[eiy])'), _twice = RegExp(r'(.)\1+');

String _bones(String s) {
  final out = StringBuffer();
  for (var w in plain(s).split(' ')) {
    if (w.isEmpty || _articles.contains(w)) continue;
    if (w == 'الله' || w == 'allah') {
      out.write('l');
      continue;
    }
    final ar = isArabic(w);
    if (ar) {
      if (w.length > 3 && w.startsWith('ال')) w = w.substring(2);
      if (w.length > 2 && w.endsWith('ه')) w = w.substring(0, w.length - 1);
    } else {
      w = w
          .replaceAll(_hush, 's')
          .replaceAll('kh', 'h')
          .replaceAll('gh', 'g')
          .replaceAll('dh', 'z')
          .replaceAll('ph', 'f')
          .replaceAll('th', 't')
          .replaceAll('ck', 'k')
          .replaceAll(_soft, 's');
      if (w.length > 2 && w.endsWith('h')) w = w.substring(0, w.length - 1);
    }
    for (final c in w.split('')) {
      out.write((ar ? _ar : _la)[c] ?? '');
    }
  }
  // A letter leant on is written once or twice, as the writer likes.
  return out.toString().replaceAllMapped(_twice, (m) => m[1]!);
}

/// From 0 for nothing alike to 1 for the same.
double alike(String a, String b) {
  if (a == b) return 1;
  if (a.isEmpty || b.isEmpty) return 0;
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      next[j] = min(min(next[j - 1], row[j]) + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
    }
    row = next;
  }
  return 1 - row.last / max(a.length, b.length);
}

/// A take that isn't the one people mean by the song's name.
const _takes = {
  'live': ['live', 'حفله', 'حفل', 'لايف', 'concert', 'unplugged'],
  'cover': ['cover', 'tribute', 'karaoke', 'كاريوكي', 'originally performed', 'in the style of', 'made famous'],
  'remix': ['remix', 'ريمكس', 'mix', 'mashup', 'amapiano', 'chill house', 'bootleg', 'vs', 'trap', 'phonk', 'rework', 'edit'],
  'music': ['instrumental', 'piano', 'بيانو', 'cello', 'orchestral', 'guitar', 'fingerstyle', 'موسيقي', 'lullaby', '8 bit', 'اورج'],
  'speed': ['sped up', 'slowed', 'nightcore', 'reverb', '8d'],
  'acoustic': ['acoustic', 'اكوستيك', 'demo'],
  'ai': ['ai'],
};
final _brackets = RegExp(r'[\(\[\{][^\)\]\}]*[\)\]\}]+');
final _feat = RegExp(r'\b(feat|ft|featuring|with)\b\.?.*$', caseSensitive: false);
final _plainTakes = RegExp(
  r'\s[-–|]\s*(?:.*\b(?:remaster(?:ed)?|single|mono|stereo|radio edit|deluxe|bonus|original|version|ep|soundtrack|from)\b.*)$',
  caseSensitive: false,
);

class Name {
  Name._(this.core, this.takes, this.shown) : letters = plain(core), frame = bones(core);
  factory Name(String title) {
    final t = tidy(title);
    final all = ' ${plain(t)} ';
    final takes = {
      for (final e in _takes.entries)
        if (e.value.any((w) => all.contains(' $w '))) e.key,
    };
    if (RegExp(r'radio edit|single edit', caseSensitive: false).hasMatch(t)) takes.remove('remix');
    var core = t.replaceAll(_brackets, ' ').replaceFirst(_plainTakes, '').replaceFirst(_feat, '');
    if (plain(core).isEmpty) core = t;
    // The brackets that only say what everyone knows go from what's shown too.
    final shown = t
        .replaceAllMapped(_brackets, (m) {
          final b = plain(m[0]!);
          return RegExp(r'^(feat|ft|with|featuring|official|remaster|bonus|\d{4} remaster|from )|remaster|official|video|lyrics').hasMatch(b)
              ? ''
              : m[0]!;
        })
        .replaceFirst(_plainTakes, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return Name._(tidy(core), takes, shown.isEmpty ? t : shown);
  }

  /// The title without its brackets, what sort of take it is, and how it's shown.
  final String core;
  final Set<String> takes;
  final String shown;
  final String letters, frame;

  bool isTake(Name o) => takes.length == o.takes.length && takes.containsAll(o.takes);
}

final _names = <String, Name>{};
Name nameOf(String title) {
  if (_names.length > 4000) _names.clear();
  return _names[title] ??= Name(title);
}

final _people = <String, List<String>>{};

/// Each of the people in "Hamaki & Sherine feat. Tamer".
List<String> people(String artist) {
  if (_people.length > 4000) _people.clear();
  return _people[artist] ??= [
    for (final p in tidy(artist).split(RegExp(r'\s*(?:,|،|&|/|;|\+|\bfeat\b\.?|\bft\b\.?|\bfeaturing\b|\band\b|\bx\b|\s+و\s+)\s*', caseSensitive: false)))
      if (p.trim().isNotEmpty) p.trim(),
  ];
}

final _pairs = <(String, String), bool>{};

bool sameArtist(String a, String b) {
  if (_pairs.length > 12000) _pairs.clear();
  return _pairs[(a, b)] ??= _sameArtist(a, b);
}

bool _sameArtist(String a, String b) {
  for (final x in people(a)) {
    for (final y in people(b)) {
      final p = plain(x), q = plain(y);
      if (p == q && p.isNotEmpty) return true;
      final f = bones(x), g = bones(y);
      if (f.length < 2 || g.length < 2) continue;
      if (f == g) return true;
      if (f.length >= 4 && g.length >= 4 && alike(f, g) >= .8) return true;
      // Sherine, and Sherine Abdel-Wahab.
      final short = f.length < g.length ? f : g, long = f.length < g.length ? g : f;
      final words = (f.length < g.length ? p : q).split(' ').length;
      if (short.length >= 3 && long.startsWith(short) && words == 1) return true;
    }
  }
  return false;
}

bool sameSong(Song a, Song b) {
  if (a.isrc != null && a.isrc == b.isrc) return true;
  final n = nameOf(a.title), m = nameOf(b.title);
  if (!n.isTake(m)) return false;
  final gap = a.seconds == 0 || b.seconds == 0 ? 0 : (a.seconds - b.seconds).abs();
  if (gap > 6) return false;
  final letters = n.letters == m.letters;
  if (!letters) {
    if (gap > 4) return false;
    final short = min(n.frame.length, m.frame.length);
    if (short < 2) return false;
    final near = alike(n.frame, m.frame);
    // Two or three letters say little, so they have to agree outright.
    if (short < 4 ? near < 1 || gap > 3 : near < .78) return false;
    // Two different spellings in one alphabet need to look alike as well.
    if (isArabic(n.letters) == isArabic(m.letters) && alike(n.letters, m.letters) < .55) return false;
  }
  return sameArtist(a.artist, b.artist) ||
      a.also.any((x) => sameArtist(x.split('\t').last, b.artist)) ||
      b.also.any((x) => sameArtist(x.split('\t').last, a.artist));
}

/// One song out of two entries for it. [a] was here first and keeps its id.
Song join(Song a, Song b) {
  String pick(String x, String y, bool arabic) => isArabic(x) == arabic
      ? x
      : isArabic(y) == arabic
      ? y
      : x;
  // Arabic songs under their Arabic names, everything else as it was written.
  final arabic = isArabic(a.title) || isArabic(b.title) || a.also.any((x) => isArabic(x.split('\t').first));
  final title = pick(a.title, b.title, arabic), artist = pick(a.artist, b.artist, arabic);
  final names = {
    for (final s in [a, b]) ...['${s.title}\t${s.artist}', ...s.also],
  }..remove('$title\t$artist');
  final have = {for (final s in a.sources) s.from};
  return a.copy(
    title: title,
    artist: artist,
    album: a.album ?? b.album,
    seconds: a.seconds == 0 ? b.seconds : a.seconds,
    art: a.art ?? b.art,
    isrc: a.isrc ?? b.isrc,
    weight: max(a.weight, b.weight),
    also: names.take(6).toList(),
    sources: [
      ...a.sources,
      for (final s in b.sources)
        if (!have.contains(s.from)) s,
    ],
  );
}

/// Folds [more] into [into], keeping the order of what's already there.
List<Song> gather(List<Song> into, Iterable<Song> more) {
  final out = [...into];
  for (final s in more) {
    final i = out.indexWhere((x) => x.id == s.id || sameSong(x, s));
    i < 0 ? out.add(s) : out[i] = join(out[i], s);
  }
  return out;
}

/// How well [s] answers what was typed. [known] is everyone who sings anything
/// in the results, to catch songs named after somebody else.
double fit(String typed, Song s, {Iterable<String> known = const []}) {
  final q = plain(typed), words = q.split(' ').where((w) => w.isNotEmpty && !_articles.contains(w)).toList();
  if (words.isEmpty) return s.weight;
  final names = [
    (s.title, s.artist),
    for (final x in s.also) (x.split('\t').first, x.split('\t').last),
  ];
  final asked = nameOf(typed).takes;
  var best = 0.0;
  for (final (title, artist) in names) {
    final n = nameOf(title);
    final t = n.letters.split(' '), a = plain(artist).split(' ');
    double has(String w, List<String> l) {
      var top = 0.0;
      final f = bones(w);
      for (final x in l) {
        if (x == w) return 1;
        if (w.length >= 2 && x.startsWith(w)) top = max(top, .85);
        if (f.length >= 2) {
          final g = bones(x);
          if (g == f) top = max(top, isArabic(x) == isArabic(w) ? .7 : .9);
          if (f.length >= 3 && g.startsWith(f)) top = max(top, .6);
        }
      }
      return top;
    }

    var sum = 0.0, byArtist = 0.0, byTitle = 0.0;
    for (final w in words) {
      final x = has(w, t), y = has(w, a);
      sum += max(x, y);
      byArtist += y;
      byTitle += x;
    }
    var score = sum / words.length;
    // The whole name, not just some words of it.
    if (q == n.letters || q == plain(artist)) {
      score += .35;
    } else if (bones(q).length > 3 && (bones(q) == n.frame || bones(q) == bones(artist))) {
      score += .3;
    }
    if (words.length > 1 && byArtist > 0 && byTitle > 0 && byArtist + byTitle >= words.length * .9) score += .25;
    // "حماقي ما بلاش" is Hamaki's Mabalash, however many words that takes.
    for (var i = 1; i < words.length; i++) {
      for (final (who, what) in [(words.sublist(0, i), words.sublist(i)), (words.sublist(i), words.sublist(0, i))]) {
        if (n.frame.length > 2 && bones(what.join(' ')) == n.frame && who.every((w) => has(w, a) >= .6)) score = max(score, 1.2);
      }
    }
    best = max(best, score);
  }
  final n = nameOf(s.title);
  best += s.weight * .75;
  best -= .45 * n.takes.difference(asked).length;
  // Bands that only play other people's songs.
  if (!asked.contains('cover') && _cover.hasMatch(plain(s.artist))) best -= .5;
  // "عمرو دياب – تملي معاك" by someone who isn't him.
  final all = ' ${plain(s.title.replaceAll(_guests, ''))} ';
  final bare = all.trim();
  for (final k in known) {
    final p = plain(k);
    if (p.length > 4 && p.contains(' ') && bare != p && all.contains(' $p ') && !sameArtist(k, s.artist)) {
      best -= .7;
      break;
    }
  }
  // The same with only half of the name before the dash.
  final lead = s.title.split(RegExp(r'\s[-–—]\s'));
  if (lead.length > 1) {
    final x = bones(lead.first);
    if (x.length > 2 && !bones(s.artist).contains(x) && known.any((k) => k != typed && plain(k).split(' ').any((w) => bones(w) == x))) best -= .7;
  }
  return best;
}

final _guests = RegExp(r'\b(feat|ft|with)\b.*', caseSensitive: false);
final _cover = RegExp(r'\b(tribute|karaoke|covers?|made famous|party tyme)\b');

/// Every run of words in what was typed, but all of them, and how each sounds.
final _spoken = <String, (Set<String>, Set<String>)>{};
(Set<String>, Set<String>) _runs(String typed) {
  if (_spoken.length > 2000) _spoken.clear();
  return _spoken[typed] ??= () {
    final words = plain(typed).split(' ');
    final runs = {
      for (var i = 0; i < words.length; i++)
        for (var j = i + 1; j <= words.length; j++)
          if (j - i < words.length) words.sublist(i, j).join(' '),
    };
    return (runs, {for (final r in runs) if (bones(r).length > 1) bones(r)});
  }();
}

/// Whoever in [singers] was named among other words: Adele, in "adele hello".
Set<String> named(String typed, Iterable<String> singers) {
  final (runs, frames) = _runs(typed);
  if (runs.isEmpty) return const {};
  return {
    for (final s in singers)
      if (runs.contains(plain(s)) || (isArabic(s) != isArabic(typed) && frames.contains(bones(s)))) s,
  };
}

List<Song> rank(String typed, List<Song> all) {
  final known = {
    for (final s in all) ...[s.artist, for (final x in s.also) x.split('\t').last],
    // Typing a singer's name counts as knowing them.
    typed,
  };
  // Only someone with a following counts, or any "Hello" would do for a singer.
  final asked = named(typed, {
    for (final s in all)
      if (s.weight >= .3) ...[s.artist, for (final x in s.also) x.split('\t').last],
  });
  final score = {
    for (final s in all)
      s: fit(typed, s, known: known) -
          (asked.isEmpty || asked.any((a) => sameArtist(a, s.artist) || s.also.any((x) => sameArtist(a, x.split('\t').last)))
              ? 0
              : .5),
  };
  final top = score.values.fold(0.0, max);
  final order = {for (final (i, s) in all.indexed) s: i};
  return [
    for (final s in all)
      if (score[s]! > .3 && score[s]! > top * .3) s,
  ]..sort((a, b) {
    final c = score[b]!.compareTo(score[a]!);
    return c != 0 ? c : order[a]!.compareTo(order[b]!);
  });
}
