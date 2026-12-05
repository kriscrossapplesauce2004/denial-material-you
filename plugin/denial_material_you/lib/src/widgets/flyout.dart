import 'dart:math' as math;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/scheme.dart' show GlassTier;
import 'dismiss_all.dart';
import 'glass.dart';
import 'motion.dart';

/// Lets a flyout's content close it.
class FlyoutHandle {
  FlyoutHandle._(this._state);
  final _BarFlyoutState _state;
  void close() => _state.close();
}

/// A panel that drops from a bar button or anchor control.
///
/// Born as a bead under the anchor on [LiquidSprings.growIn] and closes back
/// into the bead on [LiquidSprings.growOut] — zero opacity fades, zero
/// per-frame GPU layer allocations. Sizes to its content up to [size.height]
/// (clamped to the current monitor), publishes [BeadRevealScope] so children
/// like `WaterReveal` and `LiquidSlider` pour in as the bead opens, and closes
/// on outside click or Escape. Only one flyout stays open at a time.
class BarFlyout extends StatefulWidget {
  const BarFlyout({
    required this.size,
    required this.monitorBounds,
    required this.contentBuilder,
    required this.anchorBuilder,
    this.align = Alignment.topRight,
    this.tier = GlassTier.panel,
    this.radius = 28.0,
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
  void initState() {
    super.initState();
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
    if (identical(_openOne, this)) _openOne = null;
    OpenSurfaces.unregister(this);
    _named[widget.actionKey]?.remove(this);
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
    final dark = Theme.of(context).brightness == Brightness.dark;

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
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _grow,
                      child: IgnorePointer(
                        ignoring: !_open,
                        child: BeadRevealScope(
                          grow: _grow,
                          child: GlassBox(
                            radius: widget.radius,
                            tier: widget.tier,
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
                      builder: (context, child) {
                        final t = _grow.value;
                        final settled =
                            _open &&
                            !_grow.isAnimating &&
                            (t - 1.0).abs() < 0.002;
                        final shape = BeadShape(
                          t: t,
                          beadX: beadX,
                          radius: widget.radius,
                        );
                        // One fixed tree shape whether growing or settled:
                        // swapping wrappers would remount the panel content
                        // and reset any section the user had expanded.
                        return DecoratedBox(
                          decoration: settled
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    widget.radius,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: dark ? 0.44 : 0.14,
                                      ),
                                      blurRadius: 34,
                                      spreadRadius: -10,
                                      offset: const Offset(0, 12),
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: dark ? 0.22 : 0.06,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                )
                              : const BoxDecoration(),
                          child: CustomPaint(
                            painter: settled
                                ? null
                                : _ShadowPainter(shape, dark: dark),
                            child: ClipPath(
                              clipper: shape,
                              clipBehavior: settled
                                  ? Clip.none
                                  : Clip.antiAlias,
                              child: child,
                            ),
                          ),
                        );
                      },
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

/// The panel's outline at a point of its growth: a bead under the anchor at 0,
/// the full rounded panel at 1, and a little past it on spring overshoot.
/// Diameter of the bead panels grow from.
const double beadSize = 36;

/// The bead a panel is born from and dies into: a [beadSize] circle on the
/// top edge at [beadX] that grows into the full rounded rectangle at `t = 1`.
class BeadShape extends CustomClipper<Path> {
  BeadShape({required this.t, required this.beadX, required this.radius});

  final double t;
  final double beadX;
  final double radius;

  RRect rrect(Size size) {
    const bead = beadSize;
    final x = beadX
        .clamp(bead / 2, math.max(bead / 2, size.width - bead / 2))
        .toDouble();
    final from = Rect.fromCenter(
      center: Offset(x, bead / 2),
      width: bead,
      height: bead,
    );
    final rect = Rect.lerp(from, Offset.zero & size, t)!;
    final double r = bead / 2 + (radius - bead / 2) * t.clamp(0.0, 1.0);
    return RRect.fromRectAndRadius(rect, Radius.circular(r));
  }

  @override
  Path getClip(Size size) => Path()..addRRect(rrect(size));

  @override
  bool shouldReclip(BeadShape old) =>
      old.t != t || old.beadX != beadX || old.radius != radius;
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.shape, {required this.dark});

  final BeadShape shape;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (shape.t <= 0.02) return;
    final r = shape.rrect(size).shift(const Offset(0, 10));
    final peak = dark ? 0.40 : 0.14;
    canvas.drawRRect(
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: peak * shape.t.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.shape.t != shape.t ||
      old.shape.beadX != shape.beadX ||
      old.dark != dark;
}
