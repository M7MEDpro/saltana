import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/icons.dart';
import '../core/page.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/match.dart';
import '../data/song.dart';
import 'actions.dart';
import 'bring.dart';
import 'lists.dart';
import 'shell.dart';
import 'song_sheet.dart';

/// Which part of the library is showing.
final shelfProvider = NotifierProvider<ShelfAt, int>(ShelfAt.new);

class ShelfAt extends Notifier<int> {
  @override
  int build() => 0;
  void to(int i) => state = i;
}

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, pad = MediaQuery.paddingOf(context), at = ref.watch(shelfProvider), lib = ref.watch(libraryProvider);
    final open = ref.read(tabProvider.notifier).open;
    return ColoredBox(
      color: s.ground,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(start: 20, end: 8, top: pad.top + 6, bottom: 2),
            child: Row(
              children: [
                Expanded(child: Semantics(header: true, child: Text(w.library, style: tx(27, weight: 700, color: s.ink)))),
                IconTap(Ic.plus, label: w.newList, size: 26, onTap: () => _add(context, ref)),
              ],
            ),
          ),
          SizedBox(width: double.infinity, child: Chips([w.lists, w.songsTab, w.singers, w.onPhone], at: at, onPick: ref.read(shelfProvider.notifier).to)),
          const SizedBox(height: 4),
          Expanded(
            child: CustomScrollView(
              key: PageStorageKey(at),
              slivers: [
                ...switch (at) {
                  0 => _lists(context, ref, lib, open),
                  1 => _songs(context, ref, lib),
                  2 => _singers(context, ref, lib, open),
                  _ => _phone(context, ref, lib),
                },
                SliverToBoxAdapter(child: SizedBox(height: pad.bottom + 20)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _lists(BuildContext context, WidgetRef ref, Library lib, void Function(Widget) open) {
    final w = context.w;
    return [
      SliverToBoxAdapter(
        child: PlainRow(lead: const LikedTile(size: 52), title: w.liked, sub: lib.liked.isEmpty ? w.noLiked : w.songs(lib.liked.length), onTap: () => open(const ListPage(null))),
      ),
      if (lib.most.length > 4) SliverToBoxAdapter(child: PlainRow(lead: _mark(context, Ic.again), title: w.mostYours, sub: w.songs(lib.most.length), onTap: () => open(const PastPage(most: true)))),
      if (lib.recent.isNotEmpty) SliverToBoxAdapter(child: PlainRow(lead: _mark(context, Ic.clock), title: w.recent, sub: w.songs(lib.recent.length), onTap: () => open(const PastPage()))),
      if (lib.lists.isEmpty)
        SliverToBoxAdapter(
          child: Empty(title: w.noLists, sub: w.noListsSub, action: w.bring, onTap: () => open(const BringPage())),
        )
      else
        SliverList.builder(
          itemCount: lib.lists.length,
          itemBuilder: (_, i) {
            final l = lib.lists[i], songs = lib.of(l.songs), here = songs.where(lib.offline).length;
            return PlainRow(
              lead: Mosaic(songs, size: 52, art: l.art),
              title: l.name,
              mark: here == songs.length && here > 0 ? const SaveMark(kept: true, size: 16) : null,
              sub: [w.songs(songs.length), if (here > 0) here == songs.length ? w.allHere : w.here(here)].join(w.arabic ? '، ' : ', '),
              onTap: () => open(ListPage(l.id)),
            );
          },
        ),
    ];
  }

  Widget _mark(BuildContext context, String icon) => Container(
    width: 52,
    height: 52,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: context.skin.raised, borderRadius: BorderRadius.circular(6)),
    child: Glyph(icon, size: 24),
  );

  List<Song> _all(Library lib) => lib.of({...lib.liked, for (final l in lib.lists) ...l.songs, for (final s in lib.songs.values) if (lib.offline(s)) s.id});

  List<Widget> _songs(BuildContext context, WidgetRef ref, Library lib) {
    final w = context.w, all = _all(lib);
    if (all.isEmpty) return [SliverToBoxAdapter(child: Empty(title: w.noSongs, sub: w.noLiked, icon: Ic.note))];
    return [
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
      SliverToBoxAdapter(child: PlayRow(onPlay: () => playAll(ref, all, name: w.library), onMix: () => playAll(ref, all, name: w.library, shuffle: true))),
      SliverList.builder(
        itemCount: all.length,
        itemBuilder: (_, i) => SongRow(all[i], onTap: () => playAll(ref, all, at: i, name: w.library), onMore: () => openSong(context, ref, all[i])),
      ),
    ];
  }

  List<Widget> _singers(BuildContext context, WidgetRef ref, Library lib, void Function(Widget) open) {
    final w = context.w, by = <String, List<Song>>{};
    for (final s in _all(lib)) {
      final who = people(s.artist).firstOrNull;
      if (who == null || who.isEmpty) continue;
      final same = by.keys.where((k) => k == who || sameArtist(k, who)).firstOrNull ?? who;
      by.putIfAbsent(same, () => []).add(s);
    }
    final all = [for (final e in by.entries) if (!lib.isStar(e.key)) e]..sort((a, b) => b.value.length.compareTo(a.value.length));
    if (all.isEmpty && lib.stars.isEmpty) return [SliverToBoxAdapter(child: Empty(title: w.noSingers, icon: Ic.singer))];
    return [
      SliverList.builder(
        itemCount: lib.stars.length,
        itemBuilder: (_, i) {
          final a = lib.stars[i];
          return PlainRow(
            lead: Pic(pictureOf(ref, a.art), size: 52, radius: 26, icon: Ic.singer),
            title: a.name,
            sub: w.singer,
            onTap: () => open(SingerPage(name: a.name, who: a.id.isEmpty ? null : a)),
            end: Heart(on: true, onTap: () => ref.read(libraryProvider.notifier).star(a)),
          );
        },
      ),
      SliverList.builder(
        itemCount: all.length,
        itemBuilder: (_, i) => PlainRow(
          lead: Cover(all[i].value.firstWhere((s) => s.art != null, orElse: () => all[i].value.first), size: 52, radius: 26),
          title: all[i].key,
          sub: w.songs(all[i].value.length),
          onTap: () => open(SingerPage(name: all[i].key)),
        ),
      ),
    ];
  }

  List<Widget> _phone(BuildContext context, WidgetRef ref, Library lib) {
    final w = context.w, s = context.skin, going = ref.watch(downloadsProvider);
    final coming = lib.of(going.keys), all = [for (final x in lib.songs.values.toList().reversed) if (lib.offline(x)) x];
    return [
      SliverToBoxAdapter(
        child: PlainRow(
          lead: Container(width: 52, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(6)), child: const Glyph(Ic.phone, size: 24)),
          title: w.findFiles,
          onTap: () => unawaited(findMine(context, ref)),
        ),
      ),
      if (coming.isNotEmpty) ...[
        SliverToBoxAdapter(child: Heading(w.saving(coming.length), top: 10)),
        SliverList.builder(
          itemCount: coming.length,
          itemBuilder: (_, i) => SongRow(coming[i], onTap: () => playAll(ref, coming, at: i), onMore: () => openSong(context, ref, coming[i])),
        ),
      ],
      if (all.isEmpty && coming.isEmpty)
        SliverToBoxAdapter(child: Empty(title: w.noPhone, sub: w.noPhoneSub, icon: Ic.save))
      else if (all.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: Heading([w.songs(all.length), if (lib.bytes > 0) w.size(lib.bytes)].join(w.arabic ? '، ' : ', '), top: 10),
        ),
        SliverToBoxAdapter(child: PlayRow(onPlay: () => playAll(ref, all, name: w.onPhone), onMix: () => playAll(ref, all, name: w.onPhone, shuffle: true))),
        SliverList.builder(
          itemCount: all.length,
          itemBuilder: (_, i) => SongRow(all[i], onTap: () => playAll(ref, all, at: i, name: w.onPhone), onMore: () => openSong(context, ref, all[i])),
        ),
      ],
    ];
  }

  void _add(BuildContext context, WidgetRef ref) {
    final w = context.w;
    unawaited(
      openSheet<void>(
        context,
        (c) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlainRow(
              min: 58,
              lead: const Glyph(Ic.plus),
              title: w.newList,
              onTap: () async {
                final lib = ref.read(libraryProvider.notifier), tabs = ref.read(tabProvider.notifier);
                Navigator.pop(c);
                final name = await askName(context, title: w.newList, go: w.make);
                if (name == null) return;
                final l = lib.make(name);
                tabs.open(ListPage(l.id));
              },
            ),
            PlainRow(
              min: 58,
              lead: const Glyph(Ic.link),
              title: w.bring,
              sub: w.bringSub,
              onTap: () {
                Navigator.pop(c);
                ref.read(tabProvider.notifier).open(const BringPage());
              },
            ),
            PlainRow(
              min: 58,
              lead: const Glyph(Ic.phone),
              title: w.findFiles,
              onTap: () {
                Navigator.pop(c);
                ref.read(shelfProvider.notifier).to(3);
                unawaited(findMine(context, ref));
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// What's been played: the latest, or the most.
class PastPage extends ConsumerWidget {
  const PastPage({super.key, this.most = false});
  final bool most;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, lib = ref.watch(libraryProvider);
    return SongsPage(
      title: most ? w.mostYours : w.recent,
      songs: AsyncData(most ? lib.most.take(100).toList() : lib.of(lib.recent)),
      lead: Container(
        width: 112,
        height: 112,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(10)),
        child: Glyph(most ? Ic.again : Ic.clock, size: 46),
      ),
    );
  }
}
