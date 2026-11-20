import 'dart:math' as math;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'motion.dart';

/// Lets a flyout's content close it.
class FlyoutHandle {
  FlyoutHandle._(this._state);
  final _BarFlyoutState _state;
  void close() => _state.close();
}

/// A panel that drops from a bar button. It is born as a bead under the
/// button and stretches into its shape; it closes the same way in reverse.
/// Its height is its content's, up to what fits on the screen, so it never
/// shows empty glass. A click outside or Escape closes it. Only one is open
/// at a time.
class BarFlyout extends StatefulWidget {
  const BarFlyout({
    required this.size,
    required this.monitorBounds,
    required this.contentBuilder,
    required this.anchorBuilder,
    this.align = Alignment.topRight,
    this.debugLabel = 'Material You flyout',
    super.key,
  });

  /// The panel's width and its greatest height. The content picks the
  /// height under that.
  final Size size;

  /// The output the bar is on, so the panel never crosses onto another one.
  final Rect? monitorBounds;

  /// Which edge of the anchor the panel lines up with.
  final Alignment align;
  final String debugLabel;
  final Widget Function(BuildContext context, FlyoutHandle handle)
  contentBuilder;

  /// The button. `open` is whether the panel is showing; `toggle` opens or
  /// closes it.
  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  anchorBuilder;

  @override
  State<BarFlyout> createState() => _BarFlyoutState();
}

class _BarFlyoutState extends State<BarFlyout>
    with SingleTickerProviderStateMixin {
  static _BarFlyoutState? _openOne;
  static const _gap = 6.0;
  static const _edge = 8.0;
  static const _bead = 36.0;
  static const _radius = 28.0;

  final _portal = OverlayPortalController();
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
  );
  late final FlyoutHandle _handle = FlyoutHandle._(this);
  var _open = false;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void open() {
    if (_open) return;
    if (!identical(_openOne, this)) _openOne?.close();
    _openOne = this;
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
    setState(() => _open = false);
    if (_reduceMotion) {
      _grow.value = 0;
      _portal.hide();
      return;
    }
    springTo(
      _grow,
      0,
      velocity: _grow.velocity,
      spring: LiquidSprings.growOut,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: 'material_you_flyout_close',
    ).whenCompleteOrCancel(() {
      if (mounted && !_open) _portal.hide();
    });
  }

  void _toggle() => _open ? close() : open();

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
    if (identical(_openOne, this)) _openOne = null;
    _grow.dispose();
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
    final maxHeight = math.min(widget.size.height, output.bottom - top - _edge);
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
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: AnimatedBuilder(
                    animation: _grow,
                    child: IgnorePointer(
                      ignoring: !_open,
                      child: GlassBox(
                        radius: _radius,
                        child: Material(
                          type: MaterialType.transparency,
                          child: _content ??= widget.contentBuilder(
                            context,
                            _handle,
                          ),
                        ),
                      ),
                    ),
                    builder: (context, child) {
                      final shape = _BeadShape(t: _grow.value, beadX: beadX);
                      return CustomPaint(
                        painter: _ShadowPainter(shape),
                        child: ClipPath(clipper: shape, child: child),
                      );
                    },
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

/// The panel's outline at a point of its growth: a bead under the anchor at
/// 0, the full rounded panel at 1, and a little past it on the overshoot.
class _BeadShape extends CustomClipper<Path> {
  _BeadShape({required this.t, required this.beadX});

  final double t;
  final double beadX;

  RRect rrect(Size size) {
    const bead = _BarFlyoutState._bead;
    final x = beadX
        .clamp(bead / 2, math.max(bead / 2, size.width - bead / 2))
        .toDouble();
    final from = Rect.fromCenter(
      center: Offset(x, bead / 2),
      width: bead,
      height: bead,
    );
    final rect = Rect.lerp(from, Offset.zero & size, t)!;
    final double r =
        bead / 2 + (_BarFlyoutState._radius - bead / 2) * t.clamp(0.0, 1.0);
    return RRect.fromRectAndRadius(rect, Radius.circular(r));
  }

  @override
  Path getClip(Size size) => Path()..addRRect(rrect(size));

  @override
  bool shouldReclip(_BeadShape old) => old.t != t || old.beadX != beadX;
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.shape);
  final _BeadShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    if (shape.t <= 0.02) return;
    final r = shape.rrect(size).shift(const Offset(0, 6));
    canvas.drawRRect(
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22 * shape.t.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.shape.t != shape.t || old.shape.beadX != shape.beadX;
}
