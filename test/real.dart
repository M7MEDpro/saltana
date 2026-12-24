import 'dart:convert';
import 'dart:io';

import 'package:saltana/data/match.dart';
import 'package:saltana/data/read.dart';
import 'package:saltana/data/song.dart';

/// Answers that were really given, on 24 December 2026.
const searches = [
  ('tamally', 'تملي معاك عمرو دياب'),
  ('tamally_en', 'tamally maak amr diab'),
  ('mounir', 'محمد منير'),
  ('cairokee', 'cairokee'),
  ('sherine', 'شيرين'),
  ('yellow', 'coldplay yellow'),
  ('umm', 'ام كلثوم الف ليلة'),
  ('hamaki', 'حماقي'),
  ('adele', 'adele hello'),
  ('wegz', 'ويجز'),
  ('bohemian', 'bohemian rhapsody'),
  ('lofi', 'lofi'),
];

List<Map> _get(String f, String key) {
  final j = jsonDecode(File('test/real/$f.json').readAsStringSync()) as Map;
  return ((j[key] as List?) ?? const []).cast<Map>();
}

List<Song> deezer(String k) => [for (final t in _get('$k.deezer', 'data')) ?deezerSong(t)];
List<Song> itunes(String k) => [for (final (i, t) in _get('$k.itunes', 'results').indexed) ?itunesSong(t, i)];
List<Song> audius(String k) => [for (final t in _get('$k.audius', 'data')) ?audiusSong(t)];
int raw(String k) => deezer(k).length + itunes(k).length + audius(k).length;
List<Song> answers(String k) => gather(gather(gather(const [], deezer(k)), itunes(k)), audius(k));
