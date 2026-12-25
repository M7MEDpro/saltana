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
import '../data/stash.dart';
import '../player/player.dart';
import 'actions.dart';
import 'lists.dart';
import 'shell.dart';

void goToSinger(BuildContext context, WidgetRef ref, Song s) => ref.read(tabProvider.notifier).open(SingerPage(name: people(s.artist).firstOrNull ?? s.artist));

String linkOf(Song s) {
  final y = s.at(From.youtube), d = s.at(From.deezer), page = s.sources.map((x) => x.page).nonNulls.firstOrNull;
  return page ?? (d != null ? 'https://www.deezer.com/track/${d.id}' : (y != null ? 'https://youtu.be/${y.id}' : ''));
}

/// Everything that can be done with a song. [from] is the playlist it's being
/// looked at in.
void openSong(BuildContext context, WidgetRef ref, Song song, {Playlist? from}) => unawaited(openSheet<void>(context, (_) => _SongSheet(song, from, ref, context)));

class _SongSheet extends ConsumerWidget {
  const _SongSheet(this.given, this.from, this.outer, this.under);
  final Song given;
  final Playlist? from;

  /// The screen underneath, which is still there once this has closed.
  final WidgetRef outer;
  final BuildContext under;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = context.w, s = context.skin, lib = ref.watch(libraryProvider), song = lib.known(given), id = song.id;
    final getting = ref.watch(downloadsProvider.select((d) => d[id])), kept = lib.copyOf(song) != null, mine = song.at(From.file) != null;
    final now = ref.watch(playerProvider.select((p) => p.song)), player = ref.read(playerProvider.notifier), notes = ref.read(noteProvider.notifier);
    final librarian = ref.read(libraryProvider.notifier), downloads = ref.read(downloadsProvider.notifier);
    final free = song.keepable;
    void done(VoidCallback f) {
      Navigator.pop(context);
      f();
    }

    Widget row(String icon, String text, VoidCallback onTap, {Color? color, String? sub}) => PlainRow(
      min: 54,
      lead: Glyph(icon, size: 23, color: color ?? s.ink),
      title: text,
      sub: sub,
      color: color,
      onTap: onTap,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 10, 10),
            child: Row(
              children: [
                Cover(song, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Named(song.title, lines: 2, style: tx(18, weight: 700, color: s.ink, height: 1.3)),
                      if (song.artist.isNotEmpty) Named(song.artist, style: tx(15, color: s.soft)),
                    ],
                  ),
                ),
                Heart(on: lib.likes(song), onTap: () => librarian.like(song)),
              ],
            ),
          ),
          Container(height: 1, color: s.line, margin: const EdgeInsets.only(bottom: 4)),
          row(Ic.mix, w.radio, () => done(() => unawaited(playRadio(outer, song)))),
          row(Ic.plus, w.addTo, () => done(() => unawaited(addToList(under, outer, [song])))),
          if (now != null && lib.idOf(now) != id) ...[
            row(Ic.after, w.playNext, () => done(() {
              player.playNext(song);
              notes.say(w.willNext);
            })),
            row(Ic.last, w.addLast, () => done(() {
              player.addLast([song]);
              notes.say(w.willLast);
            })),
          ],
          if (kept)
            row(Ic.bin, w.dropSong, () => done(() {
              ref.read(stashProvider).drop(id);
              notes.say(w.dropped);
            }))
          else if (getting != null)
            row(Ic.x, w.stopSaving, () => done(() => ref.read(stashProvider).stop(id)))
          else if (free != null)
            row(Ic.save, w.saveSong, () => done(() {
              downloads.add([song]);
              notes.say(w.saving(1));
            }))
          else if (!mine)
            row(Ic.phone, w.attach, () => done(() => unawaited(attachFile(outer, song).then((ok) => ok ? notes.say(w.attached) : null, onError: (_) => notes.say(w.goneVideo)))), sub: w.notAllowed),
          if (song.artist.isNotEmpty) row(Ic.singer, w.toSinger, () => done(() => goToSinger(under, outer, song))),
          if (!kept && !mine && song.whole == null) row(Ic.video, song.at(From.youtube) == null ? w.pickTitle : w.otherVideo, () => done(() => unawaited(askVideo(song)))),
          row(Ic.share, w.share, () => done(() => unawaited(ref.read(phoneProvider).share('${song.title}${song.artist.isEmpty ? '' : ' - ${song.artist}'}\n${linkOf(song)}'.trim())))),
          if (from != null)
            row(Ic.x, w.remove, () => done(() {
              final was = from!.songs;
              librarian.order(from!.id, [for (final x in was) if (x != id) x]);
              notes.say(w.removed, action: w.undo, onTap: () => librarian.order(from!.id, was));
            })),
          // Their one condition for giving it away.
          if (free?.license != null && free!.license != 'picked')
            PlainRow(
              min: 48,
              title: w.by(free.by ?? song.artist, free.license!),
              color: s.soft,
              onTap: free.page == null ? null : () => unawaited(ref.read(phoneProvider).open(free.page!)),
            ),
        ],
      ),
    );
  }
}

Future<void> addToList(BuildContext context, WidgetRef ref, List<Song> songs) => openSheet<void>(
  context,
  (_) => Consumer(
    builder: (c, r, _) {
      final w = c.w, s = c.skin, lib = r.watch(libraryProvider), to = r.read(libraryProvider.notifier), notes = r.read(noteProvider.notifier);
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 14),
        children: [
          Heading(w.addTo, top: 8),
          PlainRow(
            lead: Container(width: 52, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(6)), child: Glyph(Ic.plus, color: s.ink)),
            title: w.newList,
            onTap: () async {
              Navigator.pop(c);
              final name = await askName(context, title: w.newList, go: w.make);
              if (name == null) return;
              to.make(name, songs: songs);
              notes.say(w.added(name));
            },
          ),
          for (final l in lib.lists)
            PlainRow(
              lead: Mosaic(lib.of(l.songs), size: 52, art: l.art),
              title: l.name,
              sub: w.songs(l.songs.length),
              onTap: () {
                Navigator.pop(c);
                notes.say(to.addTo(l.id, songs) == 0 ? w.already(l.name) : w.added(l.name));
              },
            ),
        ],
      );
    },
  ),
);
