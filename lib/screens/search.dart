import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/art.dart';
import '../core/bits.dart';
import '../core/held.dart';
import '../core/icons.dart';
import '../core/page.dart';
import '../core/skin.dart';
import '../core/words.dart';
import '../data/downloads.dart';
import '../data/library.dart';
import '../data/links.dart';
import '../data/match.dart';
import '../data/net.dart';
import '../data/search.dart';
import '../data/settings.dart';
import '../data/song.dart';
import 'actions.dart';
import 'bring.dart';
import 'lists.dart';
import 'moods.dart';
import 'shell.dart';
import 'song_sheet.dart';

/// Goes up each time somebody asks to type.
final askProvider = NotifierProvider<Asked, int>(Asked.new);

class Asked extends Notifier<int> {
  @override
  int build() => 0;
  void ask() {
    if (ref.read(tabProvider) != 1) ref.read(tabProvider.notifier).to(1);
    state++;
  }
}

class Search extends ConsumerStatefulWidget {
  const Search({super.key});
  @override
  ConsumerState<Search> createState() => _SearchState();
}

class _SearchState extends ConsumerState<Search> {
  final _text = TextEditingController(), _focus = FocusNode(), _scroll = ScrollController();
  Timer? _soon;
  StreamSubscription<Found>? _sub, _freeSub;
  Found? _found, _free;
  String _asked = '', _askedFree = '';
  bool _busy = false, _busyFree = false;
  int _chip = 0;
  static const _freeChip = 5;

  @override
  void initState() {
    super.initState();
    if (ref.read(askProvider) > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _soon?.cancel();
    _sub?.cancel();
    _freeSub?.cancel();
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _typed(String t) {
    _soon?.cancel();
    setState(() {});
    if (t.trim().isEmpty) return _clear(text: false);
    if (readLink(t) != null) return;
    _soon = Timer(const Duration(milliseconds: 350), () => _ask(t));
  }

  void _clear({bool text = true}) {
    _soon?.cancel();
    _sub?.cancel();
    _freeSub?.cancel();
    if (text) _text.clear();
    setState(() {
      _found = _free = null;
      _asked = _askedFree = '';
      _busy = _busyFree = false;
    });
  }

  void _ask(String typed, {bool again = false}) {
    final q = tidy(typed);
    if (q.isEmpty || !again && q == _asked) return;
    _asked = q;
    unawaited(_sub?.cancel());
    setState(() => _busy = true);
    _sub = search(ref.read(placesProvider), q).listen((f) {
      if (!mounted) return;
      if (_scroll.hasClients && _found?.typed != f.typed) _scroll.jumpTo(0);
      setState(() {
        _found = f;
        _busy = !f.done;
      });
    });
  }

  /// Only once it's meant, since one of these places counts how often it's
  /// asked.
  void _askFree(String typed, {bool again = false}) {
    final q = tidy(typed);
    if (q.isEmpty || !again && q == _askedFree) return;
    _askedFree = q;
    unawaited(_freeSub?.cancel());
    setState(() => _busyFree = true);
    _freeSub = search(ref.read(placesProvider), q, given: true).listen((f) {
      if (mounted) {
        setState(() {
          _free = f;
          _busyFree = !f.done;
        });
      }
    });
  }

  void _done(String t) {
    final l = readLink(t);
    if (l != null) return _open(t);
    _soon?.cancel();
    _ask(t);
    if (_chip == _freeChip) _askFree(t);
    _keep();
  }

  void _keep() {
    final q = tidy(_text.text);
    if (q.length > 1 && readLink(q) == null) ref.read(settingsProvider.notifier).typed(q);
  }

  void _open(String link) {
    _focus.unfocus();
    ref.read(tabProvider.notifier).open(BringPage(text: link));
    _clear();
  }

  void _play(List<Song> all, int i) {
    _keep();
    _focus.unfocus();
    // What follows a song should be like it, not whatever else the search
    // turned up.
    unawaited(_chip == _freeChip ? playAll(ref, all, at: i, name: _asked) : playOne(ref, all, i, name: _asked));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(askProvider, (_, _) => _focus.requestFocus());
    // Back on a net, it's asked again without having to be told.
    ref.listen(onlineProvider, (_, on) {
      if (!on || _asked.isEmpty) return;
      if (_found?.trouble != null) _ask(_asked, again: true);
      if (_free?.trouble != null) _askFree(_askedFree, again: true);
    });
    final w = context.w, s = context.skin, pad = MediaQuery.paddingOf(context), typed = _text.text.trim();
    final link = typed.isEmpty ? null : readLink(typed);
    return ColoredBox(
      color: s.ground,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, pad.top + 10, 20, 8),
            child: Field(
              _text,
              hint: w.ask,
              icon: Ic.find,
              focus: _focus,
              action: TextInputAction.search,
              onChanged: _typed,
              onDone: _done,
              end: typed.isEmpty
                  ? IconTap(Ic.link, label: w.paste, size: 21, color: s.soft, onTap: _paste)
                  : IconTap(Ic.x, label: w.close, size: 20, color: s.soft, onTap: () {
                      _clear();
                      _focus.requestFocus();
                    }),
            ),
          ),
          if (typed.isNotEmpty && link == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: SizedBox(
                width: double.infinity,
                child: Chips(
                  [w.all, w.songsTab, w.listsTab, w.singers, w.albums, w.keepable],
                  at: _chip,
                  onPick: (i) {
                    setState(() => _chip = i);
                    if (i == _freeChip) _askFree(_text.text);
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                  },
                ),
              ),
            ),
          // The held stroke, while any place has yet to answer.
          SizedBox(
            height: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: (_chip == _freeChip ? _busyFree : _busy) ? LayoutBuilder(builder: (_, b) => Holding(width: b.maxWidth)) : null,
            ),
          ),
          Expanded(
            child: NotificationListener<ScrollStartNotification>(
              onNotification: (n) {
                if (n.dragDetails != null) _focus.unfocus();
                return false;
              },
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  if (link != null)
                    SliverToBoxAdapter(child: PlainRow(lead: _box(Ic.link), title: w.pasteFound, sub: link.url, onTap: () => _open(typed)))
                  else if (typed.isEmpty)
                    ..._before()
                  else
                    ..._results(),
                  SliverToBoxAdapter(child: SizedBox(height: pad.bottom + 20)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _box(String icon) => Container(
    width: 52,
    height: 52,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: context.skin.raised, borderRadius: BorderRadius.circular(6)),
    child: Glyph(icon, size: 23),
  );

  Future<void> _paste() async {
    final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (t == null || t.isEmpty || !mounted) return;
    if (readLink(t) != null) return _open(t);
    _text.text = t.split('\n').first;
    _typed(_text.text);
  }

  List<Widget> _before() {
    final w = context.w, s = context.skin, last = ref.watch(settingsProvider.select((s) => s.typed)), set = ref.read(settingsProvider.notifier);
    return [
      if (last.isNotEmpty)
        SliverToBoxAdapter(
          child: Row(
            children: [
              Expanded(child: Heading(w.lastSearches, top: 14)),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 10, top: 6),
                child: IconTap(Ic.bin, label: w.forget, size: 20, color: s.soft, onTap: () => set.set(ref.read(settingsProvider).copy(typed: const []))),
              ),
            ],
          ),
        ),
      SliverList.builder(
        itemCount: last.length.clamp(0, 5),
        itemBuilder: (_, i) => PlainRow(
          min: 52,
          lead: Glyph(Ic.clock, size: 21, color: s.soft, weight: 1.7),
          title: last[i],
          onTap: () {
            _text.text = last[i];
            _text.selection = TextSelection.collapsed(offset: last[i].length);
            _ask(last[i]);
          },
        ),
      ),
      SliverToBoxAdapter(child: Heading(w.moods, top: 18)),
      const SliverToBoxAdapter(child: Moods()),
      SliverToBoxAdapter(
        child: PlainRow(lead: _box(Ic.link), title: w.bring, sub: w.bringSub, onTap: () => ref.read(tabProvider.notifier).open(const BringPage())),
      ),
    ];
  }

  /// What's here already, which needs nobody's answer.
  List<Song> _mine(String q) {
    final lib = ref.watch(libraryProvider), p = plain(q), b = bones(q);
    if (p.length < 2) return const [];
    return [
      for (final s in lib.songs.values)
        if (lib.offline(s) || lib.likes(s) || lib.lists.any((l) => l.songs.contains(s.id)))
          if (plain('${s.title} ${s.artist} ${s.also.join(' ')}').contains(p) || b.length > 3 && bones('${s.title} ${s.artist}').contains(b)) s,
    ];
  }

  List<Widget> _results() {
    final w = context.w, lib = ref.watch(libraryProvider), free = _chip == _freeChip, f = free ? _free : _found, q = _asked.isEmpty ? _text.text : _asked;
    Widget one(Widget x) => SliverToBoxAdapter(child: x);
    final mine = free ? const <Song>[] : _mine(_text.text);
    final got = f?.songs ?? const <Song>[], seen = {for (final s in got) lib.idOf(s)};
    // The listener's own go first when nobody else has them.
    final songs = [for (final s in mine) if (!seen.contains(s.id)) s].take(f == null || got.isEmpty ? 50 : 3).followedBy(got).toList();
    final artists = f?.artists ?? const <Artist>[], albums = f?.albums ?? const <Album>[];
    final listings = f?.lists ?? const <Listing>[];
    final lists = _chip == 0 || _chip == 2 ? [for (final l in lib.lists) if (plain(l.name).contains(plain(_text.text)) && plain(_text.text).length > 1) l] : const <Playlist>[];

    Widget singer(Artist a, {bool big = false}) => PlainRow(
      min: big ? 80 : 68,
      lead: Pic(pictureOf(ref, a.art), size: big ? 60 : 52, radius: 30, icon: Ic.singer),
      title: a.name,
      sub: w.singer,
      onTap: () {
        _keep();
        ref.read(tabProvider.notifier).open(SingerPage(name: a.name, who: a));
      },
    );
    Widget album(Album a) => PlainRow(
      lead: Pic(pictureOf(ref, a.art), size: 52),
      title: a.title,
      sub: [a.artist, ?a.year].where((x) => x.isNotEmpty).join(w.arabic ? '، ' : ', '),
      onTap: () {
        _keep();
        ref.read(tabProvider.notifier).open(AlbumPage(a));
      },
    );
    Widget own(Playlist l) => PlainRow(lead: Mosaic(lib.of(l.songs), size: 52, art: l.art), title: l.name, sub: w.songs(l.songs.length), onTap: () => ref.read(tabProvider.notifier).open(ListPage(l.id)));
    void openListing(Listing l) {
      _keep();
      ref.read(tabProvider.notifier).open(ListingPage(l));
    }

    Widget rows([int? most]) => SliverList.builder(
      itemCount: most == null ? songs.length : songs.length.clamp(0, most),
      itemBuilder: (_, i) => SongRow(
        songs[i],
        faded: f?.trouble == Trouble.offline && !lib.offline(songs[i]),
        look: f?.trouble == null,
        onTap: () => _play(songs, i),
        onMore: () => openSong(context, ref, songs[i]),
      ),
    );

    if (f == null && songs.isEmpty) return [if (free && !_busyFree) one(Empty(title: w.given, sub: w.givenHint))];
    if (f?.trouble != null && songs.isEmpty) {
      return [
        one(
          Empty(
            icon: f!.trouble == Trouble.offline ? Ic.cloud : null,
            title: f.trouble == Trouble.offline ? w.offlineTitle : w.cantOpen,
            sub: f.trouble == Trouble.offline ? w.cantReach : w.busy,
            action: w.retry,
            onTap: () => free ? _askFree(_text.text, again: true) : _ask(_text.text, again: true),
          ),
        ),
      ];
    }
    final none = [one(Empty(title: free ? w.nothingGiven : w.nothing(q), sub: free ? null : w.nothingSub))], done = f?.done ?? false;
    switch (_chip) {
      case 1:
        return songs.isEmpty && done ? none : [rows()];
      case 2:
        return listings.isEmpty && lists.isEmpty && done
            ? none
            : [
                SliverList.list(
                  children: [
                    for (final l in lists) own(l),
                    for (final l in listings) PlainRow(lead: Pic(pictureOf(ref, l.art), size: 52), title: l.title, sub: w.songs(l.count), onTap: () => openListing(l)),
                  ],
                ),
              ];
      case 3:
        return artists.isEmpty && done ? none : [SliverList.list(children: [for (final a in artists) singer(a)])];
      case 4:
        return albums.isEmpty && done ? none : [SliverList.list(children: [for (final a in albums) album(a)])];
      default:
        if (done && songs.isEmpty && artists.isEmpty && albums.isEmpty && listings.isEmpty) return none;
        // A singer's own name brings the singer up first; a song's doesn't.
        final who = artists.where((a) => sameArtist(a.name, q)).firstOrNull ?? artists.where((a) => named(q, [a.name]).isNotEmpty).firstOrNull;
        final want = plain(q), shelf = [
          if (listings.isNotEmpty) ...[
            one(Heading(w.listsTab)),
            one(Shelf([for (final l in listings.take(12)) (pictureOf(ref, l.art), l.title, w.songs(l.count), () => openListing(l))])),
          ],
        ];
        // Asked for by its own name, a list comes before songs that only
        // sound like it.
        final first = who == null && listings.isNotEmpty && plain(listings.first.title) == want && !songs.take(3).any((s) => _meant(s, want));
        void all(int chip) {
          setState(() => _chip = chip);
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }

        return [
          if (f?.trouble == Trouble.offline) one(Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 8), child: Text(w.offlineHome, style: tx(14.5, color: context.skin.soft)))),
          if (who != null) one(singer(who, big: true)),
          for (final l in lists.take(2)) one(own(l)),
          if (first) ...[...shelf, one(Heading(w.songsHead))],
          rows(free ? null : 6),
          if (!free && songs.length > 6)
            one(Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 0), child: Btn(w.allSongs(songs.length), tight: true, onTap: () => all(1)))),
          if (!first) ...shelf,
          if (albums.isNotEmpty) ...[
            one(Heading(w.albums)),
            one(Shelf([
              for (final a in albums.take(12))
                (pictureOf(ref, a.art), a.title, a.artist, () {
                  _keep();
                  ref.read(tabProvider.notifier).open(AlbumPage(a));
                }),
            ])),
          ],
        ];
    }
  }
}

/// Whether it's this song that was typed, though a list goes by the same name:
/// it has its singer in it, or everyone knows the song.
bool _meant(Song s, String want) {
  final t = plain(nameOf(s.title).shown), has = '$t ${plain(s.artist)}'.split(' ');
  return t == want ? s.weight > .5 : want.split(' ').every(has.contains);
}
