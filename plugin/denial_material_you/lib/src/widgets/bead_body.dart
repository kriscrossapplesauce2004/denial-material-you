import 'dart:math' as math;

import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../color/scheme.dart' show GlassTier;
import 'bead_math.dart';
import 'glass.dart';
import 'motion.dart';

export 'bead_math.dart';

/// Live curtain-edge metrics published by [BeadBody] so descendant
/// [EdgeWaveReveal] sections spring in as the leading edge passes them and
/// retract first on close.
class BeadMetricsScope extends InheritedWidget {
  const BeadMetricsScope({
    required this.edgeY,
    required this.closing,
    required super.child,
    super.key,
  });

  /// Current leading bottom edge height `height(g)` of the growing bead.
  final ValueListenable<double> edgeY;

  /// True once the panel's close sequence has started (children retract before
  /// the outer bead shrinks).
  final ValueListenable<bool> closing;

  static BeadMetricsScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BeadMetricsScope>();

  @override
  bool updateShouldNotify(BeadMetricsScope oldWidget) =>
      oldWidget.edgeY != edgeY || oldWidget.closing != closing;
}

/// True outer-geometry bead container replacing `ClipPath(clipper: BeadShape)`.
///
/// Drives the actual layout `SizedBox(width: width(g), height: height(g))` and
/// `GlassBox(borderRadius: radius(g))` from a `44 × 44 px` circular bead at
/// [anchorX] so Impeller's edge refraction lens and `_SpecularRimPainter` hug
/// the live moving perimeter on every frame — zero `ClipPath` on `GlassBox`,
/// zero `Opacity` fades.
///
/// Inside [GlassBox], [child] is held at its stationary [targetWidth] inside
/// an [OverflowBox] clipped only to the inner glass rounded rect, so child
/// text and grids never reflow or squish horizontally while `width(g)` expands.
class BeadBody extends StatefulWidget {
  const BeadBody({
    required this.grow,
    required this.targetWidth,
    required this.maxHeight,
    required this.anchorX,
    required this.child,
    this.targetHeight,
    this.closing,
    this.tier = GlassTier.panel,
    this.targetCorners = const BorderRadius.all(Radius.circular(28)),
    this.contentAlignment = Alignment.topRight,
    this.shadow = true,
    this.specularRim = true,
    this.rimIntensity = 1.0,
    this.blur = true,
    this.solidFill,
    super.key,
  });

  /// Unbounded spring animation (`0` bead -> `1` resting shape, free to
  /// overshoot on `LiquidSprings.growIn`).
  final ValueListenable<double> grow;

  /// Target resting width of the panel in logical pixels.
  final double targetWidth;

  /// Optional explicit resting height; when null, measured automatically from
  /// [child] up to [maxHeight].
  final double? targetHeight;

  /// Maximum allowed resting height (typically clamped to the monitor).
  final double maxHeight;

  /// Anchor center X relative to the panel's resting left edge.
  final double anchorX;

  /// Optional close signal published to [BeadMetricsScope] so child
  /// [EdgeWaveReveal] sections retract `100 ms` ahead of the outer bead.
  final ValueListenable<bool>? closing;

  final GlassTier tier;
  final BorderRadius targetCorners;
  final Alignment contentAlignment;
  final bool shadow;
  final bool specularRim;
  final double rimIntensity;
  final bool blur;

  /// Opaque fill instead of glass; see [GlassBox.solidFill].
  final Color? solidFill;
  final Widget child;

  @override
  State<BeadBody> createState() => _BeadBodyState();
}

class _BeadBodyState extends State<BeadBody> {
  final ValueNotifier<double> _edgeY = ValueNotifier<double>(beadDiameter);
  final ValueNotifier<bool> _fallbackClosing = ValueNotifier<bool>(false);
  double? _measuredHeight;

  double get _effectiveTargetHeight {
    final raw = widget.targetHeight ?? _measuredHeight ?? widget.maxHeight;
    return raw.clamp(beadDiameter, math.max(beadDiameter, widget.maxHeight));
  }

  BeadCorners get _beadTargetCorners => BeadCorners(
    topLeft: widget.targetCorners.topLeft.x,
    topRight: widget.targetCorners.topRight.x,
    bottomRight: widget.targetCorners.bottomRight.x,
    bottomLeft: widget.targetCorners.bottomLeft.x,
  );

  @override
  void initState() {
    super.initState();
    widget.grow.addListener(_syncEdgeY);
    _syncEdgeY();
  }

  @override
  void didUpdateWidget(covariant BeadBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.grow != widget.grow) {
      oldWidget.grow.removeListener(_syncEdgeY);
      widget.grow.addListener(_syncEdgeY);
    }
    _syncEdgeY();
  }

  void _syncEdgeY() {
    final frame = evaluateBeadFrame(
      grow: widget.grow.value,
      targetWidth: widget.targetWidth,
      targetHeight: _effectiveTargetHeight,
      anchorX: widget.anchorX,
      targetCorners: _beadTargetCorners,
    );
    if ((_edgeY.value - frame.height).abs() > 0.25) {
      _edgeY.value = frame.height;
    }
  }

  void _onChildHeight(double height) {
    final clamped = height
        .clamp(beadDiameter, math.max(beadDiameter, widget.maxHeight))
        .toDouble();
    if (_measuredHeight != null && (_measuredHeight! - clamped).abs() < 0.5) {
      return;
    }
    _measuredHeight = clamped;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncEdgeY();
      setState(() {});
    });
  }

  @override
  void dispose() {
    widget.grow.removeListener(_syncEdgeY);
    _edgeY.dispose();
    _fallbackClosing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetH = _effectiveTargetHeight;
    final stationaryChild = BeadMetricsScope(
      edgeY: _edgeY,
      closing: widget.closing ?? _fallbackClosing,
      child: _MeasureNaturalHeight(
        onHeight: widget.targetHeight == null ? _onChildHeight : null,
        child: widget.child,
      ),
    );

    return AnimatedBuilder(
      animation: widget.grow,
      child: stationaryChild,
      builder: (context, child) {
        final g = widget.grow.value;
        final frame = evaluateBeadFrame(
          grow: g,
          targetWidth: widget.targetWidth,
          targetHeight: targetH,
          anchorX: widget.anchorX,
          targetCorners: _beadTargetCorners,
        );
        final liveCorners = BorderRadius.only(
          topLeft: Radius.circular(frame.corners.topLeft),
          topRight: Radius.circular(frame.corners.topRight),
          bottomRight: Radius.circular(frame.corners.bottomRight),
          bottomLeft: Radius.circular(frame.corners.bottomLeft),
        );
        return Align(
          alignment: Alignment.topLeft,
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: Padding(
            padding: EdgeInsets.only(left: frame.left),
            child: SizedBox(
              width: frame.width,
              height: frame.height,
              child: GlassBox(
                borderRadius: liveCorners,
                radius: frame.corners.topLeft,
                tier: widget.tier,
                shadow: widget.shadow,
                specularRim: widget.specularRim,
                rimIntensity: widget.rimIntensity,
                blur: widget.blur,
                solidFill: widget.solidFill,
                child: ClipRRect(
                  borderRadius: liveCorners,
                  // At rest too: the body takes a new content height one frame
                  // late, and the content must not show outside it meanwhile.
                  child: OverflowBox(
                    alignment: widget.contentAlignment,
                    minWidth: widget.targetWidth,
                    maxWidth: widget.targetWidth,
                    minHeight: 0,
                    maxHeight: widget.maxHeight,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Section-level reveal choreography driven by [BeadMetricsScope].
///
/// As the parent [BeadBody]'s leading curtain edge `edgeY = height(g)` passes
/// `[sectionTop, sectionBottom + 6]`, this section springs on
/// [LiquidSprings.growIn] from `scale: 0.68 -> 1.0` and `dy: -14 -> 0`. Below
/// `0.02` it hides cleanly with `Visibility` (zero opacity fade). When the
/// parent starts closing, it springs out immediately on [LiquidSprings.growOut]
/// before the outer bead shrinks.
class EdgeWaveReveal extends StatefulWidget {
  const EdgeWaveReveal({
    required this.sectionTop,
    required this.sectionBottom,
    required this.child,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  /// Top Y offset of this section inside the panel, in logical pixels.
  final double sectionTop;

  /// Bottom Y offset of this section inside the panel, in logical pixels.
  final double sectionBottom;

  final Alignment alignment;
  final Widget child;

  @override
  State<EdgeWaveReveal> createState() => _EdgeWaveRevealState();
}

class _EdgeWaveRevealState extends State<EdgeWaveReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController.unbounded(
    vsync: this,
    value: 1.0,
  );
  BeadMetricsScope? _scope;
  bool _revealed = true;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = BeadMetricsScope.maybeOf(context);
    if (next == _scope) return;
    _detach();
    _scope = next;
    if (next != null) {
      next.edgeY.addListener(_evaluate);
      next.closing.addListener(_evaluate);
      final initialTriggered =
          !next.closing.value && next.edgeY.value >= widget.sectionTop;
      _revealed = initialTriggered;
      _progress.value = initialTriggered ? 1.0 : 0.0;
    } else {
      _revealed = true;
      _progress.value = 1.0;
    }
  }

  void _detach() {
    _scope?.edgeY.removeListener(_evaluate);
    _scope?.closing.removeListener(_evaluate);
  }

  void _evaluate() {
    final scope = _scope;
    if (scope == null || !mounted) return;
    final shouldShow =
        !scope.closing.value &&
        edgeWaveCurtainProgress(
              edgeY: scope.edgeY.value,
              sectionTop: widget.sectionTop,
              sectionBottom: widget.sectionBottom,
            ) >
            0.0;
    if (shouldShow == _revealed) return;
    _revealed = shouldShow;
    if (_reduceMotion) {
      _progress.value = shouldShow ? 1.0 : 0.0;
      return;
    }
    springTo(
      _progress,
      shouldShow ? 1.0 : 0.0,
      velocity: _progress.velocity,
      spring: shouldShow ? LiquidSprings.growIn : LiquidSprings.growOut,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: shouldShow
          ? 'material_you_edge_wave_in'
          : 'material_you_edge_wave_out',
    );
  }

  @override
  void dispose() {
    _detach();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (context, child) {
        final state = evaluateEdgeWaveTransform(_progress.value);
        return Visibility(
          visible: state.visible,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: Transform(
            alignment: widget.alignment,
            transform: Matrix4.identity()
              ..translateByDouble(0.0, state.dy, 0.0, 1.0)
              ..scaleByDouble(state.scale, state.scale, 1.0, 1.0),
            child: child,
          ),
        );
      },
    );
  }
}

class _MeasureNaturalHeight extends SingleChildRenderObjectWidget {
  const _MeasureNaturalHeight({required this.onHeight, required super.child});

  final ValueChanged<double>? onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureNaturalHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureNaturalHeight renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderMeasureNaturalHeight extends RenderProxyBox {
  _RenderMeasureNaturalHeight(this.onHeight);

  ValueChanged<double>? onHeight;
  double? _lastHeight;

  @override
  void performLayout() {
    super.performLayout();
    final cb = onHeight;
    if (cb == null) return;
    final h = size.height;
    if (_lastHeight == null || (_lastHeight! - h).abs() >= 0.5) {
      _lastHeight = h;
      cb(h);
    }
  }
}
