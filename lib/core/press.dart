import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// A surface that gives a little under the finger.
class Press extends StatefulWidget {
  const Press({super.key, required this.child, this.onTap, this.onHold, this.scale = .97, this.label, this.on, this.buzz = false});
  final Widget child;
  final VoidCallback? onTap, onHold;
  final double scale;
  final String? label;

  /// For things that are either on or off.
  final bool? on;
  final bool buzz;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this, value: 0);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down(_) {
    if (!reduceMotion(context)) _c.animateTo(1, duration: const Duration(milliseconds: 90), curve: easeOut);
  }

  void _up() {
    if (_c.value != 0 || _c.isAnimating) _c.springTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: live,
      toggled: widget.on,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: live ? _down : null,
        onTapCancel: live ? _up : null,
        onTapUp: live ? (_) => _up() : null,
        onTap: live
            ? () {
                if (widget.buzz) HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        onLongPress: widget.onHold == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onHold!();
              },
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.scale(scale: 1 - (1 - widget.scale) * _c.value, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}
