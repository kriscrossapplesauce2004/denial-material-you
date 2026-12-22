import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bar/bar_math.dart' show ShelfMetrics;
import '../color/scheme.dart' show GlassTier;
import 'bead_body.dart';
import 'dismiss_all.dart';
import 'motion.dart';

export 'bead_body.dart' show BeadBody, BeadMetricsScope, EdgeWaveReveal;

/// Lets a flyout's content close it.
class FlyoutHandle {
  FlyoutHandle._(this._state);
  final _BarFlyoutState _state;
  void close() => _state.close();
}

/// A panel that drops from a bar button or anchor control.
///
/// Born as a `44 × 44 px` circular bead under the anchor on
/// [LiquidSprings.growIn] via [BeadBody] — animating true outer layout bounds
/// and corner radii directly on `GlassBox` (zero `ClipPath` on glass, zero
/// opacity fades). On close, child [EdgeWaveReveal] sections retract first on
/// [LiquidSprings.growOut], followed `100 ms` later by the body shrinking back
/// into its `44 px` bead before unmounting once `g < 0.01`.
class BarFlyout extends StatefulWidget {
  const BarFlyout({
    required this.size,
    required this.monitorBounds,
    required this.contentBuilder,
    required this.anchorBuilder,
    this.align = Alignment.topRight,
    this.tier = GlassTier.panel,
    this.radius = 28.0,
    this.solidFill,
    this.debugLabel = 'Material You flyout',
    this.actionKey,
    super.key,
  });

  /// Names this panel for [toggleNamed], so a shortcut can open it.
  final String? actionKey;

  /// Opens the panel named [key], or closes it if it is open. False when no
  /// bar shows such a panel.
  static bool toggleNamed(String key) {
    final panels = _BarFlyoutState._named[key];
    if (panels == null || panels.isEmpty) return false;
    final open = panels.where((panel) => panel._open);
    if (open.isNotEmpty) {
      open.first.close();
    } else {
      panels.first.open();
    }
    return true;
  }

  /// The panel's width and maximum height. Content picks the actual height.
  final Size size;

  /// The output the bar is on, so the panel never crosses onto another display.
  final Rect? monitorBounds;

  /// Which edge of the anchor the panel lines up with.
  final Alignment align;

  /// Glass elevation tier for tint and readability floor.
  final GlassTier tier;

  /// Resting corner radius in logical pixels.
  final double radius;

  /// Opaque panel colour instead of glass; see [GlassBox.solidFill].
  final Color? solidFill;

  final String debugLabel;
  final Widget Function(BuildContext context, FlyoutHandle handle)
  contentBuilder;

  /// The anchor button. `open` is whether the panel is showing; `toggle` opens
  /// or closes it.
  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  anchorBuilder;

  @override
  State<BarFlyout> createState() => _BarFlyoutState();
}

class _BarFlyoutState extends State<BarFlyout>
    with SingleTickerProviderStateMixin {
  static _BarFlyoutState? _openOne;
  static final _named = <String, List<_BarFlyoutState>>{};
  static const _gap = 6.0;
  static const _edge = 8.0;

  final _portal = OverlayPortalController();
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
  );
  final ValueNotifier<bool> _closing = ValueNotifier<bool>(false);
  late final FlyoutHandle _handle = FlyoutHandle._(this);
  Timer? _closeBodyTimer;
  var _open = false;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _checkUnmount() {
    if (!_open &&
        _closing.value &&
        _portal.isShowing &&
        _grow.value < beadUnmountThreshold) {
      // Hide first: resetting the value notifies this listener again, and
      // the portal must already read as hidden or it recurses forever.
      _portal.hide();
      _grow.stop();
      _grow.value = 0;
    }
  }

  void open() {
    if (_open) return;
    _closeBodyTimer?.cancel();
    _closeBodyTimer = null;
    if (!identical(_openOne, this)) _openOne?.close();
    _openOne = this;
    _closing.value = false;
    setState(() => _open = true);
    _portal.show();
    if (_reduceMotion) {
      _grow.value = 1;
      return;
    }
    springTo(
      _grow,
      1,
      velocity: _grow.velocity,
      spring: LiquidSprings.growIn,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: 'material_you_flyout_open',
    );
  }

  void close() {
    if (!_open) return;
    if (identical(_openOne, this)) _openOne = null;
    _closeBodyTimer?.cancel();
    _closeBodyTimer = null;
    setState(() => _open = false);
    _closing.value = true;
    if (_reduceMotion) {
      _grow.value = 0;
      _portal.hide();
      return;
    }
    // Close choreography: children retract on growOut first; 100 ms later the
    // outer bead shrinks back to 44 px and unmounts when g < 0.01.
    _closeBodyTimer = Timer(beadCloseBodyDelay, () {
      _closeBodyTimer = null;
      if (!mounted || _open) return;
      springTo(
        _grow,
        0,
        velocity: _grow.velocity,
        spring: LiquidSprings.growOut,
        tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
        telemetryLabel: 'material_you_flyout_close',
      ).whenCompleteOrCancel(() {
        if (mounted && !_open && _portal.isShowing) {
          _grow.value = 0;
          _portal.hide();
        }
      });
    });
  }

  void _toggle() => _open ? close() : open();

  @override
  void initState() {
    super.initState();
    _grow.addListener(_checkUnmount);
    OpenSurfaces.register(this, close);
    final key = widget.actionKey;
    if (key != null) (_named[key] ??= []).add(this);
  }

  @override
  void didUpdateWidget(covariant BarFlyout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actionKey != widget.actionKey) {
      _named[oldWidget.actionKey]?.remove(this);
      final key = widget.actionKey;
      if (key != null) (_named[key] ??= []).add(this);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The bar is hiding (lock, fullscreen): take the panel with it.
    if (!ShellSurfacePresentation.visibleOf(context) && _open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) close();
      });
    }
  }

  @override
  void dispose() {
    _closeBodyTimer?.cancel();
    if (identical(_openOne, this)) _openOne = null;
    OpenSurfaces.unregister(this);
    _named[widget.actionKey]?.remove(this);
    _grow.removeListener(_checkUnmount);
    _grow.dispose();
    _closing.dispose();
    super.dispose();
  }

  Widget _overlay(BuildContext context, OverlayChildLayoutInfo layout) {
    if (layout.childPaintTransform.determinant() == 0) {
      return const SizedBox.shrink();
    }
    final anchor = MatrixUtils.transformRect(
      layout.childPaintTransform,
      Offset.zero & layout.childSize,
    );
    final screen = Offset.zero & layout.overlaySize;
    final output = (widget.monitorBounds ?? screen).intersect(screen);
    final width = math.min(widget.size.width, output.width - 2 * _edge);
    final top = anchor.bottom + _gap;
    // Clear of the taskbar where there is room to spare.
    final bottom = output.height < 480
        ? output.bottom
        : output.bottom - ShelfMetrics.height;
    final maxHeight = math.min(widget.size.height, bottom - top - _edge);
    if (width < 120 || maxHeight < 120) return const SizedBox.shrink();
    final preferredLeft = switch (widget.align.x) {
      < 0 => anchor.left,
      > 0 => anchor.right - width,
      _ => anchor.center.dx - width / 2,
    };
    final left = preferredLeft.clamp(
      output.left + _edge,
      output.right - _edge - width,
    );
    final beadX = anchor.center.dx - left;
    final contentAlignment = switch (widget.align.x) {
      < 0 => Alignment.topLeft,
      > 0 => Alignment.topRight,
      _ => Alignment.topCenter,
    };

    return ShellInputRegion(
      debugLabel: widget.debugLabel,
      pointerPolicy: ShellPointerPolicy.fullScene,
      keyboardPolicy: ShellKeyboardPolicy.capture,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
        child: FocusScope(
          autofocus: true,
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  // The barrier covers the anchor too, so a press there
                  // closes the panel once instead of toggling it twice.
                  onPointerDown: (_) => close(),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                width: width,
                child: RepaintBoundary(
                  child: BeadRevealScope(
                    grow: _grow,
                    child: BeadBody(
                      grow: _grow,
                      closing: _closing,
                      targetWidth: width,
                      maxHeight: maxHeight,
                      anchorX: beadX,
                      tier: widget.tier,
                      targetCorners: BorderRadius.circular(widget.radius),
                      solidFill: widget.solidFill,
                      contentAlignment: contentAlignment,
                      child: IgnorePointer(
                        ignoring: !_open,
                        child: Material(
                          type: MaterialType.transparency,
                          child: _content ??= widget.contentBuilder(
                            context,
                            _handle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _content;

  @override
  Widget build(BuildContext context) {
    _content = null;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: widget.anchorBuilder(context, _open, _toggle),
    );
  }
}
