import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/icons.dart';
import '../core/page.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/filler.dart';
import '../data/library.dart';
import '../data/links.dart';
import '../data/net.dart';
import '../data/settings.dart';
import '../data/song.dart';
import 'actions.dart';
import 'lists.dart';
import 'shell.dart';
import 'song_sheet.dart';

/// A list from somewhere else, by its link or by its songs' names.
class BringPage extends ConsumerStatefulWidget {
  const BringPage({super.key, this.text});
  final String? text;
  @override
  ConsumerState<BringPage> createState() => _BringPageState();
}

class _BringPageState extends ConsumerState<BringPage> {
  late final _t = TextEditingController(text: widget.text ?? '');
  Brought? _got;
  String? _wrong, _link;
  bool _busy = false;
  int _ticket = 0;

  @override
  void initState() {
    super.initState();
    if (widget.text != null) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_fetch()));
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final w = context.w, text = _t.text.trim(), link = readLink(text), mine = ++_ticket;
    if (text.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (link == null) {
      final l = text.contains('http') ? const <Song>[] : readList(text);
      // One line on its own is more likely a slip than a list.
      setState(() {
        _wrong = l.length < 2 ? w.notLink : null;
        _got = l.length < 2 ? null : Brought('', l);
        _link = null;
      });
      if (_got case final b?) _look(b, mine);
      return;
    }
    setState(() {
      _busy = true;
      _wrong = null;
      _got = null;
    });
    try {
      final b = await Importer(ref.read(netProvider), ref.read(placesProvider), key: ref.read(settingsProvider).key).bring(link);
      if (!mounted || mine != _ticket) return;
      // One song needs no page of its own. It's what they wanted to hear.
      if (b.songs.length == 1 && !link.many || b.songs.length == 1 && link.from == 'short') {
        unawaited(playRadio(ref, b.songs.first));
        if (widget.text != null) return Navigator.pop(context);
      }
      setState(() {
        _busy = false;
        _link = link.many ? link.url : null;
        b.songs.isEmpty ? _wrong = w.goneList : _got = b;
      });
      _look(b, mine);
    } catch (e) {
      if (!mounted || mine != _ticket) return;
      setState(() {
        _busy = false;
        _wrong = switch (e is NetTrouble ? e.kind : Trouble.odd) {
          Trouble.offline => w.cantReach,
          Trouble.busy => w.busy,
          Trouble.gone || Trouble.odd when link.from == 'page' => w.notLink,
          Trouble.gone => w.goneList,
          Trouble.odd => w.oddList,
        };
      });
    }
  }

  /// Covers, for names that came without them.
  void _look(Brought b, int mine) => unawaited(ref.read(fillerProvider).look([...b.songs], (i, s) {
    if (!mounted || mine != _ticket) return false;
    setState(() => _got = Brought(_got!.name, [..._got!.songs]..[i] = s, art: _got!.art, cut: _got!.cut));
    return true;
  }));

  Future<void> _paste() async {
    final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (t == null || !mounted) return;
    _t.text = t;
    unawaited(_fetch());
  }

  Future<void> _save() async {
    final w = context.w, b = _got!, lib = ref.read(libraryProvider.notifier);
    var name = b.name;
    if (name.isEmpty) name = await askName(context, title: w.newList, go: w.save) ?? '';
    if (name.isEmpty || !mounted) return;
    final l = lib.make(name, songs: b.songs, link: _link, art: b.art);
    ref.read(fillerProvider).fill(b.songs);
    note(ref, w.saved(name));
    // With a link it's known again, and the heart says so. Without one, its own page does.
    if (_link == null) unawaited(Navigator.of(context).pushReplacement(Turn<void>(ListPage(l.id))));
  }

  @override
  Widget build(BuildContext context) {
    final w = context.w, s = context.skin, b = _got;
    return Sheaf(
      title: b == null || b.name.isEmpty ? w.bringTitle : b.name,
      after: 30,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (b == null && (widget.text == null || _wrong != null)) ...[
                  Text(w.bringTitle, style: tx(27, weight: 700, color: s.ink)),
                  const SizedBox(height: 4),
                  Text(w.bringHow, style: tx(15.5, color: s.soft, height: 1.55)),
                  const SizedBox(height: 16),
                ],
                // Come in by a link, there's nothing left to type.
                if (widget.text == null || _wrong != null) Field(
                  _t,
                  hint: w.pasteHere,
                  icon: Ic.link,
                  // A link that did its job needs no more room than its name.
                  lines: _link != null && b != null ? 1 : 6,
                  plain: true,
                  onChanged: (_) => setState(() => _wrong = null),
                  end: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 4),
                    child: Btn(w.paste, tight: true, onTap: _paste, fill: s.ground.withValues(alpha: 0), ink: s.accent),
                  ),
                ),
                if (b == null && !_busy && (widget.text == null || _wrong != null)) ...[
                  const SizedBox(height: 12),
                  Btn(w.fetch, strong: true, onTap: _t.text.trim().isEmpty ? null : _fetch),
                  if (_wrong != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Semantics(liveRegion: true, child: Text(_wrong!, style: tx(16, weight: 500, color: s.accent, height: 1.5))),
                    ),
                  const SizedBox(height: 16),
                  Text(w.orList, style: tx(14.5, color: s.soft, height: 1.55)),
                ],
              ],
            ),
          ),
        ),
        if (_busy) const SliverToBoxAdapter(child: Waiting(top: 40)),
        if (b != null) ...[
          if (b.songs.length > 1 || _link != null) ...[
            SliverToBoxAdapter(
              child: ListHead(
                art: Mosaic(b.songs, size: 112, radius: 10, art: b.art),
                title: b.name.isEmpty ? w.newList : b.name,
                sub: [w.songs(b.songs.length), if (b.cut) w.cut].join(w.arabic ? '. ' : '. '),
              ),
            ),
            SliverToBoxAdapter(
              child: PlayRow(
                onPlay: () => playAll(ref, b.songs, name: b.name.isEmpty ? null : b.name),
                onMix: () => playAll(ref, b.songs, name: b.name.isEmpty ? null : b.name, shuffle: true),
                end: KeepList(name: b.name, songs: b.songs, link: _link, art: b.art, onKeep: _save),
              ),
            ),
          ],
          SliverList.builder(
            itemCount: b.songs.length,
            itemBuilder: (_, i) => Settle(
              i: i,
              child: SongRow(b.songs[i], onTap: () => playAll(ref, b.songs, at: i, name: b.name.isEmpty ? null : b.name), onMore: () => openSong(context, ref, b.songs[i])),
            ),
          ),
        ],
      ],
    );
  }
}

/// Opens a link that came from outside the app.
void openLink(WidgetRef ref, String text) => ref.read(tabProvider.notifier).open(BringPage(text: text));
