import 'package:flutter/material.dart' show ReorderableListView, ReorderableDragStartListener, Dismissible, DismissDirection;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/bits.dart';
import '../core/icons.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../player/player.dart';
import 'actions.dart';

void openQueue(BuildContext context, WidgetRef ref) => openSheet<void>(context, (_) => const _Queue());

class _Queue extends ConsumerWidget {
  const _Queue();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider), to = ref.read(playerProvider.notifier), w = context.w, s = context.skin;
    final now = p.song;
    if (now == null) return const SizedBox();
    final next = p.queue.sublist(p.at + 1);
    // The same song can be in there twice, so its place among its twins is
    // part of who it is.
    final count = <String, int>{};
    final keys = [for (final x in next) '${x.id} ${count[x.id] = (count[x.id] ?? 0) + 1}'];
    return ReorderableListView.builder(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 16),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Heading(w.nowPlaying, top: 8),
          SongRow(now, onTap: () => to.toggle(), onMore: null),
          Heading(w.queue, top: 12),
          if (next.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), child: Text(w.queueEmpty, style: tx(15, color: s.soft))),
        ],
      ),
      itemCount: next.length,
      onReorderItem: (a, b) => to.move(p.at + 1 + a, p.at + 1 + b),
      proxyDecorator: (child, _, a) => Skinned(
        skin: s,
        child: DecoratedBox(decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(12)), child: child),
      ),
      itemBuilder: (_, i) => Dismissible(
        key: ValueKey(keys[i]),
        direction: DismissDirection.endToStart,
        background: ColoredBox(
          color: s.raised,
          child: Align(alignment: AlignmentDirectional.centerEnd, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Glyph(Ic.bin, color: s.soft))),
        ),
        onDismissed: (_) => to.remove(p.at + 1 + i),
        child: SongRow(
          next[i],
          onTap: () async {
            final box = boxOf(ref);
            if (await to.jump(p.at + 1 + i) == Stage.pick) await askVideo(box.read(playerProvider).song!);
          },
          onMore: null,
          end: ReorderableDragStartListener(
            index: i,
            child: SizedBox.square(dimension: 48, child: Center(child: Glyph(Ic.grip, size: 22, color: s.soft))),
          ),
        ),
      ),
    );
  }
}

void openSleep(BuildContext context, WidgetRef ref) => openSheet<void>(
  context,
  (_) => Consumer(
    builder: (c, ref, _) {
      final w = c.w, p = ref.watch(playerProvider), to = ref.read(playerProvider.notifier);
      void done(VoidCallback f) {
        f();
        Navigator.pop(c);
      }

      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Heading(w.sleep, top: 8),
            if (p.sleep case final t?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(w.sleepAt('${t.hour % 12 == 0 ? 12 : t.hour % 12}:${'${t.minute}'.padLeft(2, '0')}'), style: tx(15, color: c.skin.soft)),
              ),
            for (final n in const [15, 30, 45, 60]) PlainRow(min: 54, title: w.minutes(n), onTap: () => done(() => to.sleepIn(Duration(minutes: n)))),
            PlainRow(min: 54, title: w.endOfSong, onTap: () => done(() => to.sleepIn(null, after: true)), end: p.sleepAfter ? const Padding(padding: EdgeInsetsDirectional.only(end: 14), child: Glyph(Ic.tick)) : null),
            if (p.sleep != null || p.sleepAfter) PlainRow(min: 54, title: w.sleepOff, color: c.skin.accent, onTap: () => done(() => to.sleepIn(null))),
            const SizedBox(height: 10),
          ],
        ),
      );
    },
  ),
);
