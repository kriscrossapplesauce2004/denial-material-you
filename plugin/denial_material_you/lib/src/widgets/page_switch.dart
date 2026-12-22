import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Moves between the pages of a panel: a deeper page comes in from the end
/// side while the old one gives way, and going back is the same in reverse.
///
/// Only paint moves. The box takes the new page's height at once, so an outer
/// [SpringHeight] can resize the panel on its own spring.
class PageSwitch extends StatefulWidget {
  const PageSwitch({
    required this.page,
    required this.depth,
    required this.child,
    super.key,
  });

  /// Which page [child] is.
  final Object page;

  /// 0 for the first page, more for pages opened from it.
  final int depth;
  final Widget child;

  @override
  State<PageSwitch> createState() => _PageSwitchState();
}

class _PageSwitchState extends State<PageSwitch>
    with SingleTickerProviderStateMixin {
  static const _travel = 36.0;

  /// 0 as a page change starts, 1 when the new page is in place.
  late final AnimationController _t = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  // Global: a page keeps its state as it moves from new to old.
  var _key = GlobalKey();
  ({GlobalKey key, Widget child})? _old;
  var _direction = 1.0;

  void _start() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _old = null;
      _t.value = 1;
      return;
    }
    _t.value = 0;
    springTo(
      _t,
      1,
      spring: LiquidSprings.layout,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: 'material_you_page_switch',
    ).whenComplete(() {
      if (mounted) setState(() => _old = null);
    });
  }

  @override
  void didUpdateWidget(PageSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page == widget.page) return;
    _old = (key: _key, child: oldWidget.child);
    _key = GlobalKey();
    _direction = widget.depth >= oldWidget.depth ? 1 : -1;
    _start();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Widget _moving({required bool leaving, required Widget child}) =>
      AnimatedBuilder(
        animation: _t,
        builder: (context, child) {
          final t = _t.value;
          // The old page is gone before the new one is readable, so their
          // texts never lie on each other.
          final opacity = leaving
              ? 1 - t.clamp(0.0, 0.3) / 0.3
              : (t.clamp(0.3, 0.85) - 0.3) / 0.55;
          final dx = leaving ? -_travel * t : _travel * (1 - t);
          return Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(dx * _direction, 0),
              child: child,
            ),
          );
        },
        child: child,
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      clipBehavior: Clip.none,
      children: [
        _moving(
          leaving: false,
          child: KeyedSubtree(key: _key, child: widget.child),
        ),
        if (_old case final old?)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeFocus(
                child: ExcludeSemantics(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: constraints.maxHeight,
                    child: _moving(
                      leaving: true,
                      child: KeyedSubtree(key: old.key, child: old.child),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
