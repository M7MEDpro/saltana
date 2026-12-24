import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/icons.dart';
import '../core/page.dart';
import '../core/press.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/filler.dart';
import '../data/library.dart';
import '../data/match.dart';
import '../data/net.dart';
import '../data/song.dart';
import 'actions.dart';
import 'shell.dart';
import 'song_sheet.dart';

String troubleWords(Words w, Object e) => e is NetTrouble && e.kind == Trouble.offline ? w.cantReach : (e is NetTrouble && e.kind == Trouble.busy ? w.busy : w.cantOpen);

/// How much of a list is on the phone, and the way to get the rest.
class SaveList extends ConsumerWidget {
  const SaveList(this.songs, {super.key});
  final List<Song> songs;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider), all = songs.isNotEmpty && songs.every(lib.offline);
    final going = ref.watch(downloadsProvider.select((d) {
      final mine = [for (final s in songs) ?d[lib.idOf(s)]];
      return mine.isEmpty ? null : mine.fold(0.0, (a, b) => a + b.done) / mine.length;
    }));
    return Press(
      onTap: songs.isEmpty ? null : () => saveAll(context, ref, songs, onMine: () => unawaited(findMine(context, ref))),
      label: all ? context.w.allHere : context.w.download,
      child: Container(
        width: 54,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.skin.raised, borderRadius: BorderRadius.circular(12)),
        child: all || going != null ? SaveMark(kept: all, getting: going == null ? null : Getting(done: going), size: 25) : const Glyph(Ic.save, size: 23),
      ),
    );
  }
}

/// A picture, a name and a line, above a list of songs.
class ListHead extends StatelessWidget {
  const ListHead({super.key, required this.art, required this.title, required this.sub});
  final Widget art;
  final String title, sub;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
    child: Row(
      children: [
        art,
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Named(title, lines: 3, style: tx(title.length > 26 ? 21 : 27, weight: 700, color: context.skin.ink, height: 1.25))),
              const SizedBox(height: 4),
              Text(sub, style: tx(14.5, color: context.skin.soft)),
            ],
          ),
        ),
      ],
    ),
  );
}

class LikedTile extends StatelessWidget {
  const LikedTile({super.key, required this.size, this.radius = 6});
  final double size, radius;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: context.skin.accent, borderRadius: BorderRadius.circular(radius)),
    child: Glyph(Ic.heartOn, size: size * .46, color: context.skin.onAccent),
  );
}

/// One of the listener's own lists. With no [id], the songs they liked.
class ListPage extends ConsumerStatefulWidget {
  const ListPage(this.id, {super.key});
  final String? id;
  @override
  ConsumerState<ListPage> createState() => _ListPageState();
}

class _ListPageState extends ConsumerState<ListPage> {
  bool _sorting = false;

  @override
  void initState() {
    super.initState();
    final lib = ref.read(libraryProvider);
    ref.read(fillerProvider).fill(lib.of(widget.id == null ? lib.liked : lib.list(widget.id!)?.songs ?? const []));
  }

  @override
  Widget build(BuildContext context) {
    final w = context.w, s = context.skin, lib = ref.watch(libraryProvider), list = widget.id == null ? null : lib.list(widget.id!);
    // Deleted from under us, on its way out.
    if (widget.id != null && list == null) return ColoredBox(color: s.ground);
    final songs = lib.of(list?.songs ?? lib.liked), name = list?.name ?? w.liked, here = songs.where(lib.offline).length;
    final long = songs.fold(0, (a, b) => a + b.seconds);
    final sub = [
      w.songs(songs.length),
      if (here > 0 && here < songs.length) w.here(here),
      if (here > 0 && here == songs.length) w.allHere,
      if (here == 0 && long > 0) w.hours(long),
    ].join(w.arabic ? '، ' : ', ');
    return Sheaf(
      title: name,
      end: list == null
          ? null
          : _sorting
          ? Btn(w.done, tight: true, onTap: () => setState(() => _sorting = false))
          : IconTap(Ic.more, label: w.more, onTap: () => _menu(list, songs)),
      slivers: [
        SliverToBoxAdapter(
          child: ListHead(
            art: list == null ? const LikedTile(size: 112, radius: 10) : Mosaic(songs, size: 112, radius: 10, art: list.art),
            title: name,
            sub: sub,
          ),
        ),
        if (songs.isEmpty)
          SliverToBoxAdapter(
            child: list == null
                ? Empty(title: w.noLiked, icon: Ic.heart)
                : Empty(title: w.noSongs, sub: w.noSongsSub, action: w.search, onTap: () => ref.read(tabProvider.notifier).to(1)),
          )
        else ...[
          SliverToBoxAdapter(
            child: PlayRow(onPlay: () => playAll(ref, songs, name: name), onMix: () => playAll(ref, songs, name: name, shuffle: true), end: SaveList(songs)),
          ),
          if (_sorting)
            SliverReorderableList(
              itemCount: songs.length,
              onReorderItem: (a, b) {
                final ids = [for (final x in songs) x.id];
                ids.insert(b, ids.removeAt(a));
                ref.read(libraryProvider.notifier).order(list!.id, ids);
              },
              proxyDecorator: (child, _, _) => DecoratedBox(decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(12)), child: child),
              itemBuilder: (_, i) => SongRow(
                songs[i],
                key: ValueKey(songs[i].id),
                onTap: () {},
                onMore: null,
                end: ReorderableDragStartListener(
                  index: i,
                  child: SizedBox.square(dimension: 48, child: Center(child: Glyph(Ic.grip, size: 22, color: s.soft))),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: songs.length,
              itemBuilder: (_, i) => SongRow(songs[i], onTap: () => playAll(ref, songs, at: i, name: name), onMore: () => openSong(context, ref, songs[i], from: list)),
            ),
        ],
      ],
    );
  }

  void _menu(Playlist l, List<Song> songs) {
    final w = context.w, lib = ref.read(libraryProvider.notifier);
    unawaited(
      openSheet<void>(
        context,
        (c) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlainRow(
              min: 54,
              lead: const Glyph(Ic.pen, size: 23),
              title: w.rename,
              onTap: () async {
                Navigator.pop(c);
                final n = await askName(context, title: w.rename, go: w.save, was: l.name);
                if (n != null) lib.rename(l.id, n);
              },
            ),
            if (songs.length > 1)
              PlainRow(
                min: 54,
                lead: const Glyph(Ic.grip, size: 23),
                title: w.arrange,
                onTap: () {
                  Navigator.pop(c);
                  setState(() => _sorting = true);
                },
              ),
            if (l.link != null)
              PlainRow(
                min: 54,
                lead: const Glyph(Ic.share, size: 23),
                title: w.share,
                onTap: () {
                  Navigator.pop(c);
                  unawaited(ref.read(phoneProvider).share('${l.name}\n${l.link}'));
                },
              ),
            PlainRow(
              min: 54,
              lead: Glyph(Ic.bin, size: 23, color: c.skin.accent),
              title: w.deleteList,
              color: c.skin.accent,
              onTap: () {
                Navigator.pop(c);
                Navigator.pop(context);
                final undo = lib.drop(l.id);
                note(ref, w.deleted(l.name), action: w.undo, onTap: undo);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

final albumProvider = FutureProvider.autoDispose.family<List<Song>, String>((ref, id) {
  final a = _albums[id]!;
  return ref.read(placesProvider).songsOn(a);
}, retry: (_, _) => null);
final _albums = <String, Album>{};

class AlbumPage extends ConsumerWidget {
  AlbumPage(this.album, {super.key}) {
    _albums[album.id] = album;
  }
  final Album album;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, songs = ref.watch(albumProvider(album.id)), all = songs.value ?? const <Song>[];
    return Sheaf(
      title: album.title,
      slivers: [
        SliverToBoxAdapter(
          child: ListHead(
            art: Pic(pictureOf(ref, album.art), size: 112, radius: 10, fine: true),
            title: album.title,
            sub: [album.artist, ?album.year, if (all.isNotEmpty) w.songs(all.length)].join(w.arabic ? '، ' : ', '),
          ),
        ),
        ..._songs(context, ref, songs, album.title, () => ref.invalidate(albumProvider(album.id))),
      ],
    );
  }
}

List<Widget> _songs(BuildContext context, WidgetRef ref, AsyncValue<List<Song>> songs, String name, VoidCallback again) {
  final w = context.w, all = songs.value;
  if (all == null) {
    return [
      SliverToBoxAdapter(
        child: songs.hasError ? Empty(title: troubleWords(w, songs.error!), action: w.retry, onTap: again) : const Waiting(top: 60),
      ),
    ];
  }
  if (all.isEmpty) return [SliverToBoxAdapter(child: Empty(title: w.noSongs))];
  return [
    SliverToBoxAdapter(
      child: PlayRow(onPlay: () => playAll(ref, all, name: name), onMix: () => playAll(ref, all, name: name, shuffle: true), end: SaveList(all)),
    ),
    SliverList.builder(
      itemCount: all.length,
      itemBuilder: (_, i) => Settle(
        i: i,
        child: SongRow(all[i], onTap: () => playAll(ref, all, at: i, name: name), onMore: () => openSong(context, ref, all[i])),
      ),
    ),
  ];
}

typedef Singer = ({Artist? who, List<Song> songs, List<Album> records});

/// Found by name, so it can be asked for from any song at all.
final singerProvider = FutureProvider.autoDispose.family<Singer, String>((ref, name) async {
  final p = ref.read(placesProvider);
  final who = _singers[name] ?? (await p.artists(name)).where((a) => sameArtist(a.name, name)).firstOrNull;
  if (who == null) return (who: null, songs: const <Song>[], records: const <Album>[]);
  final (songs, records) = await (p.top(who.id), p.records(who).catchError((_) => const <Album>[])).wait;
  return (who: who, songs: songs, records: records);
}, retry: (_, _) => null);
final _singers = <String, Artist>{};

class SingerPage extends ConsumerStatefulWidget {
  SingerPage({super.key, required this.name, Artist? who}) {
    if (who != null) _singers[name] = who;
  }
  final String name;
  @override
  ConsumerState<SingerPage> createState() => _SingerPageState();
}

class _SingerPageState extends ConsumerState<SingerPage> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final w = context.w, s = context.skin, name = widget.name;
    final got = ref.watch(singerProvider(name)), lib = ref.watch(libraryProvider);
    // What's here already counts, and is all there is without a net.
    final mine = [for (final x in lib.songs.values) if ((lib.likes(x) || lib.offline(x)) && people(x.artist).any((p) => sameArtist(p, name))) x];
    final top = got.value?.songs ?? const <Song>[], songs = gather([...top], mine), who = got.value?.who ?? _singers[name];
    final records = got.value?.records ?? const <Album>[];
    return Sheaf(
      title: name,
      after: 150,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
            child: Column(
              children: [
                Pic(pictureOf(ref, who?.art), size: 148, radius: 74, fine: true, icon: Ic.singer),
                const SizedBox(height: 14),
                Semantics(header: true, child: Text(name, textAlign: TextAlign.center, style: tx(28, weight: 700, color: s.ink, height: 1.25))),
              ],
            ),
          ),
        ),
        if (songs.isEmpty)
          ..._songs(context, ref, got.whenData((_) => const []), name, () => ref.invalidate(singerProvider(name)))
        else ...[
          SliverToBoxAdapter(
            child: PlayRow(onPlay: () => playAll(ref, songs, name: name), onMix: () => playAll(ref, songs, name: name, shuffle: true), end: SaveList(songs)),
          ),
          SliverToBoxAdapter(child: Heading(w.top, top: 6)),
          SliverList.builder(
            itemCount: _all ? songs.length : songs.length.clamp(0, 6),
            itemBuilder: (_, i) => Settle(
              i: i,
              child: SongRow(songs[i], sub: songs[i].album ?? songs[i].artist, onTap: () => playAll(ref, songs, at: i, name: name), onMore: () => openSong(context, ref, songs[i])),
            ),
          ),
          if (songs.length > 6 && !_all)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Btn(w.songs(songs.length), tight: true, onTap: () => setState(() => _all = true)),
              ),
            ),
          if (got.isLoading) const SliverToBoxAdapter(child: Waiting(top: 30)),
          if (records.isNotEmpty) ...[
            SliverToBoxAdapter(child: Heading(w.albums)),
            SliverToBoxAdapter(
              child: Shelf([for (final a in records) (pictureOf(ref, a.art), a.title, a.year ?? '', () => ref.read(tabProvider.notifier).open(AlbumPage(a)))]),
            ),
          ],
        ],
      ],
    );
  }
}

/// Covers side by side, to push along.
class Shelf extends StatelessWidget {
  const Shelf(this.all, {super.key, this.size = 136});
  final List<(ImageProvider?, String, String, VoidCallback)> all;
  final double size;
  @override
  Widget build(BuildContext context) {
    final s = context.skin, scale = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: size + 12 + scale.scale(15) * 1.4 + scale.scale(13.5) * 1.4 + 6,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: all.length,
        itemBuilder: (_, i) {
          final (art, title, sub, onTap) = all[i];
          return Press(
            onTap: onTap,
            child: Container(
              width: size + 12,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Pic(art, size: size, radius: 8, fine: true),
                  const SizedBox(height: 7),
                  Named(title, style: tx(15, weight: 600, color: s.ink, height: 1.35)),
                  Named(sub, style: tx(13.5, color: s.soft, height: 1.35)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
