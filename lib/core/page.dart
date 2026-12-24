import 'package:flutter/material.dart' show TextField, InputDecoration, InputBorder;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'bits.dart';
import 'icons.dart';
import 'motion.dart';
import 'skin.dart';
import 'words.dart';

/// A page inside a tab: a way back, and its name once the big one has gone up
/// out of sight.
class Sheaf extends StatefulWidget {
  const Sheaf({super.key, required this.title, required this.slivers, this.end, this.after = 90, this.root = false});
  final String title;
  final List<Widget> slivers;
  final Widget? end;

  /// How far down before the bar says the name itself.
  final double after;

  /// Whether it covers the player too, and so has nothing to end clear of.
  final bool root;
  @override
  State<Sheaf> createState() => _SheafState();
}

class _SheafState extends State<Sheaf> {
  final _c = ScrollController();
  late final _on = ValueNotifier(widget.after <= 0);

  @override
  void initState() {
    super.initState();
    _c.addListener(() => _on.value = widget.after <= 0 || _c.offset > widget.after);
  }

  @override
  void dispose() {
    _c.dispose();
    _on.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin, pad = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: s.ground,
      child: Column(
        children: [
          ValueListenableBuilder(
            valueListenable: _on,
            builder: (_, on, _) => AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.fromLTRB(6, pad.top + 2, 6, 2),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: on && widget.after > 0 ? s.line : s.line.withValues(alpha: 0))),
              ),
              child: Row(
                children: [
                  IconTap(Ic.backTo, label: context.w.back, onTap: () => Navigator.maybePop(context)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: ExcludeSemantics(
                      excluding: !on,
                      child: AnimatedOpacity(
                        opacity: on ? 1 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: Named(widget.title, style: tx(18, weight: 600, color: s.ink)),
                      ),
                    ),
                  ),
                  widget.end ?? const SizedBox(width: 48),
                ],
              ),
            ),
          ),
          Expanded(
            child: CustomScrollView(
              controller: _c,
              slivers: [
                ...widget.slivers,
                SliverToBoxAdapter(child: SizedBox(height: (widget.root ? [pad.bottom, MediaQuery.viewInsetsOf(context).bottom].reduce((a, b) => a > b ? a : b) : pad.bottom) + 20)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Field extends StatelessWidget {
  const Field(this.text, {super.key, required this.hint, this.icon, this.focus, this.onChanged, this.onDone, this.auto = false, this.lines = 1, this.end, this.action = TextInputAction.done, this.keys, this.plain = false});
  final TextEditingController text;
  final String hint;
  final String? icon;
  final FocusNode? focus;
  final ValueChanged<String>? onChanged, onDone;
  final bool auto;
  final int lines;
  final Widget? end;
  final TextInputAction action;
  final TextInputType? keys;

  /// For keys and links, which nobody's dictionary should touch.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      decoration: BoxDecoration(color: s.raised, borderRadius: BorderRadius.circular(12)),
      padding: EdgeInsetsDirectional.only(start: 15, end: end == null ? 15 : 1),
      child: Row(
        children: [
          if (icon != null) ...[Glyph(icon!, size: 22, color: s.soft), const SizedBox(width: 11)],
          Expanded(
            child: TextField(
              controller: text,
              focusNode: focus,
              autofocus: auto,
              onChanged: onChanged,
              onSubmitted: onDone,
              textInputAction: lines > 1 ? TextInputAction.newline : action,
              keyboardType: keys ?? (lines > 1 ? TextInputType.multiline : TextInputType.text),
              autocorrect: !plain,
              enableSuggestions: !plain,
              minLines: 1,
              maxLines: lines,
              cursorColor: s.accent,
              cursorWidth: 2,
              keyboardAppearance: s.dark ? Brightness.dark : Brightness.light,
              style: tx(17, weight: 500, color: s.ink),
              decoration: InputDecoration(
                hintText: hint,
                hintMaxLines: 1,
                hintStyle: tx(16, color: s.soft),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          ?end,
        ],
      ),
    );
  }
}

/// The three things done with a list of songs, side by side.
class PlayRow extends StatelessWidget {
  const PlayRow({super.key, required this.onPlay, required this.onMix, this.end});
  final VoidCallback? onPlay, onMix;
  final Widget? end;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: Row(
      children: [
        Expanded(child: Btn(context.w.play, icon: Ic.play, strong: true, onTap: onPlay)),
        const SizedBox(width: 10),
        Expanded(child: Btn(context.w.mix, icon: Ic.mix, onTap: onMix)),
        if (end != null) ...[const SizedBox(width: 10), end!],
      ],
    ),
  );
}

/// Asks for one name.
Future<String?> askName(BuildContext context, {required String title, required String go, String was = ''}) => openSheet<String>(context, (_) => _Name(title, go, was));

class _Name extends StatefulWidget {
  const _Name(this.title, this.go, this.was);
  final String title, go, was;
  @override
  State<_Name> createState() => _NameState();
}

class _NameState extends State<_Name> {
  late final _t = TextEditingController(text: widget.was)..selection = TextSelection(baseOffset: 0, extentOffset: widget.was.length);
  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _done() => _t.text.trim().isEmpty ? null : Navigator.pop(context, _t.text.trim());

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: tx(19, weight: 700, color: context.skin.ink)),
        const SizedBox(height: 12),
        Field(_t, hint: context.w.listName, auto: true, onDone: (_) => _done()),
        const SizedBox(height: 12),
        ValueListenableBuilder(valueListenable: _t, builder: (_, v, _) => Btn(widget.go, strong: true, onTap: v.text.trim().isEmpty ? null : _done)),
      ],
    ),
  );
}

/// Words that come up to the reader when they change.
class Swap extends StatelessWidget {
  const Swap({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Duration(milliseconds: reduceMotion(context) ? 1 : 220),
    switchInCurve: easeOut,
    layoutBuilder: (a, b) => Stack(alignment: Alignment.topCenter, children: [...b, ?a]),
    child: child,
  );
}
