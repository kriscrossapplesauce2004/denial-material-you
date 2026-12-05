import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show ExtendedFabM3E, FabM3E, FabM3EDensity, FabM3EKind, FabM3ESize;

import '../widgets/motion.dart';

/// One action in the [PowerFabMenu].
@immutable
class PowerFabItem {
  const PowerFabItem({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.confirmLabel,
  });

  final IconData icon;
  final String label;

  /// When set, the first press arms the item and shows this label; only a
  /// second press runs it.
  final String? confirmLabel;
  final VoidCallback? onPressed;
}

/// A Material 3 Expressive FAB menu for power, built from the real
/// [FabM3E] and [ExtendedFabM3E] components but moved by Denial's springs:
/// the items grow out of the button one after another and shrink back into
/// it, with no fades. Outside clicks and Escape close it.
class PowerFabMenu extends StatefulWidget {
  const PowerFabMenu({required this.items, this.enabled = true, super.key});

  final List<PowerFabItem> items;
  final bool enabled;

  @override
  State<PowerFabMenu> createState() => _PowerFabMenuState();
}

class _PowerFabMenuState extends State<PowerFabMenu>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
  );
  final _menuKey = GlobalKey();
  final _buttonKey = GlobalKey();
  var _open = false;
  int? _armed;

  /// The launcher's own open/close spring; the menu lives in Denial's root
  /// overlay, so it has to close itself when the launcher goes.
  ValueListenable<double>? _launcher;

  /// How far each item trails the one below it, as a share of the spring.
  static const _stagger = 0.12;

  void _springTo(double target) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _grow.value = target;
      if (target == 0) _portal.hide();
      return;
    }
    springTo(
      _grow,
      target,
      velocity: _grow.velocity,
      spring: target > 0 ? LiquidSprings.growIn : LiquidSprings.growOut,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: target > 0
          ? 'material_you_power_fab_open'
          : 'material_you_power_fab_close',
    ).whenCompleteOrCancel(() {
      if (mounted && !_open) _portal.hide();
    });
  }

  void _show() {
    setState(() {
      _open = true;
      _armed = null;
    });
    _portal.show();
    _springTo(1);
  }

  void _hide() {
    if (!_open) return;
    setState(() {
      _open = false;
      _armed = null;
    });
    _springTo(0);
  }

  void _press(int index) {
    final item = widget.items[index];
    if (item.confirmLabel != null && _armed != index) {
      setState(() => _armed = index);
      return;
    }
    _hide();
    item.onPressed?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final launcher = BeadRevealScope.maybeOf(context);
    if (!identical(launcher, _launcher)) {
      _launcher?.removeListener(_followLauncher);
      _launcher = launcher?..addListener(_followLauncher);
    }
    // Offstage (the launcher fully closed) does not reach the overlay.
    if (!TickerMode.valuesOf(context).enabled) _closeNow();
  }

  void _followLauncher() {
    if (_open && (_launcher?.value ?? 1) < 0.5) _hide();
  }

  void _closeNow() {
    _open = false;
    _armed = null;
    _grow.stop();
    _grow.value = 0;
    if (_portal.isShowing) _portal.hide();
  }

  /// A press anywhere but the menu and its button closes the menu. A plain
  /// listener sees presses inside too, which used to close the menu before
  /// an item (or the close button) could take its tap.
  void _pointerDown(PointerDownEvent event) {
    for (final key in [_menuKey, _buttonKey]) {
      final box = key.currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.hasSize &&
          (box.localToGlobal(Offset.zero) & box.size).contains(
            event.position,
          )) {
        return;
      }
    }
    _hide();
  }

  @override
  void dispose() {
    _launcher?.removeListener(_followLauncher);
    _grow.dispose();
    super.dispose();
  }

  Widget _overlay(BuildContext context) {
    final items = widget.items;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _hide},
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _pointerDown,
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              targetAnchor: Alignment.topRight,
              followerAnchor: Alignment.bottomRight,
              offset: const Offset(0, -10),
              child: IgnorePointer(
                ignoring: !_open,
                child: AnimatedBuilder(
                  animation: _grow,
                  builder: (context, _) => Column(
                    key: _menuKey,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Top of the list is the last to grow, the first to go.
                      for (var i = items.length - 1; i >= 0; i--)
                        _item(context, i),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int index) {
    final item = widget.items[index];
    // Each item starts a little later and still lands on 1 with the spring.
    final start = _stagger * index;
    final local = ((_grow.value - start) / (1 - start)).clamp(0.0, 1.4);
    final armed = _armed == index;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.bottomRight,
        heightFactor: local.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: local,
          alignment: Alignment.bottomRight,
          child: Squash(
            // The FAB centres its label with a stretching Align; size it to
            // the label instead of the overlay.
            child: IntrinsicWidth(
              child: ExtendedFabM3E(
                heroTag: null,
                kind: armed ? FabM3EKind.tertiary : FabM3EKind.secondary,
                size: FabM3ESize.small,
                density: FabM3EDensity.compact,
                // Flat on glass, as the M3 Expressive FAB menu's items are.
                elevation: 0,
                icon: Icon(item.icon),
                label: Text(
                  armed ? item.confirmLabel! : item.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontVariations: const [FontVariation('wght', 600)],
                  ),
                ),
                onPressed: item.onPressed == null ? null : () => _press(index),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: CompositedTransformTarget(
        key: _buttonKey,
        link: _link,
        child: Squash(
          enabled: widget.enabled,
          child: FabM3E(
            heroTag: null,
            tooltip: _open ? 'Close' : 'Power options',
            semanticLabel: _open ? 'Close' : 'Power options',
            kind: _open ? FabM3EKind.primary : FabM3EKind.surface,
            size: FabM3ESize.small,
            elevation: 0,
            icon: AnimatedBuilder(
              animation: _grow,
              // The power glyph turns into a close cross as the menu opens.
              builder: (context, _) => Transform.rotate(
                angle: _grow.value.clamp(0.0, 1.0) * 1.5708,
                child: Icon(
                  _grow.value > 0.5
                      ? Icons.close_rounded
                      : Icons.power_settings_new_rounded,
                ),
              ),
            ),
            onPressed: widget.enabled ? (_open ? _hide : _show) : null,
          ),
        ),
      ),
    );
  }
}
