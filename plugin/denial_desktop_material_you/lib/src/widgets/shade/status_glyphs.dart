import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/rendering.dart';

import 'shade_live_scope.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';

import 'package:denial_sdk/system.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/tokens.dart';

/// The status row's one set of sizes, shared by the status bar, the shade
/// header and the lock screen.
///
/// Every mark is drawn [iconHeight] tall in a box the size of its ink, and
/// every label is placed by the centre of its capitals ([StatusCapCentred]),
/// so the whole row shares one centre line and the gaps between the boxes are
/// the gaps the eye sees.
@immutable
class StatusRowMetrics {
  const StatusRowMetrics([this.scale = 1]);

  final double scale;

  /// The height of every mark: the status clock's capitals.
  double get iconHeight => _grid * scale;

  /// Labels beside marks ("5G", "52%").
  double get labelSize => 14 * scale;

  /// Between a label and its mark.
  double get labelGap => 3.5 * scale;

  /// Between groups: cellular, Wi-Fi, battery.
  double get groupGap => 8 * scale;

  double get signalWidth => _signalWidth * scale;
  double get wifiWidth => _wifiWidth * scale;
  double get batteryWidth => _batteryWidth * scale;
}

/// The marks are designed on a grid this many units tall.
const double _grid = 13;

/// Unlit bars and arcs, still visible so the scale reads at a glance.
const double _dimAlpha = 0.3;

/// Capital height over font size. Sans faces the shell falls back to keep
/// theirs between 0.69 (Ubuntu, Cantarell) and 0.73 (DejaVu, Source Han
/// Sans), a few hundredths of a pixel at status sizes.
const double statusCapHeightRatio = 0.71;

/// Places one line of text so the centre of its capitals and figures sits at
/// the middle of a box [extent] tall.
///
/// A line box keeps room for descenders below the baseline, so centring the
/// box puts capitals and figures above the centre of the marks beside them.
/// This box reads the laid out text's own baseline instead, so it holds for
/// whichever font the text resolves to.
class StatusCapCentred extends SingleChildRenderObjectWidget {
  const StatusCapCentred({
    super.key,
    required this.extent,
    required this.fontSize,
    required Widget super.child,
  });

  final double extent;

  /// The text's unscaled font size; the text scaler applies as it does to
  /// the text.
  final double fontSize;

  double _capHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(fontSize) * statusCapHeightRatio;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCapCentred(extent, _capHeight(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderCapCentred)
      ..extent = extent
      ..capHeight = _capHeight(context);
  }
}

class _RenderCapCentred extends RenderShiftedBox {
  _RenderCapCentred(this._extent, this._capHeight) : super(null);

  double _extent;
  set extent(double value) {
    if (value == _extent) return;
    _extent = value;
    markNeedsLayout();
  }

  double _capHeight;
  set capHeight(double value) {
    if (value == _capHeight) return;
    _capHeight = value;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth);

  /// The text engine draws a line's glyphs on its baseline rounded to a
  /// whole logical pixel, so the rounded baseline is the one to centre.
  double _top(double baseline) =>
      _extent / 2 + _capHeight / 2 - baseline.roundToDouble();

  @override
  double computeMinIntrinsicHeight(double width) => _extent;

  @override
  double computeMaxIntrinsicHeight(double width) => _extent;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width =
        child?.getDryLayout(_childConstraints(constraints)).width ?? 0;
    return constraints.constrain(Size(width, _extent));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final child = this.child;
    if (child == null) return null;
    final childConstraints = _childConstraints(constraints);
    final childBaseline = child.getDryBaseline(childConstraints, baseline);
    if (childBaseline == null) return null;
    final alphabetic =
        child.getDryBaseline(childConstraints, TextBaseline.alphabetic) ??
        child.getDryLayout(childConstraints).height;
    return childBaseline + _top(alphabetic);
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(0, _extent));
      return;
    }
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    final baseline =
        child.getDistanceToBaseline(TextBaseline.alphabetic) ??
        child.size.height;
    size = constraints.constrain(Size(child.size.width, _extent));
    (child.parentData! as BoxParentData).offset = Offset(0, _top(baseline));
  }
}

/// A label in the status row: bold, tabular figures, cap-centred on the
/// marks.
class _StatusLabel extends StatelessWidget {
  const _StatusLabel({
    required this.text,
    required this.metrics,
    required this.color,
  });

  final String text;
  final StatusRowMetrics metrics;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return StatusCapCentred(
      extent: metrics.iconHeight,
      fontSize: metrics.labelSize,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: ShellText.base.copyWith(
          color: color,
          fontSize: metrics.labelSize,
          height: 1,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Builds a closed round-capped stadium path along the segment [a]..[b].
Path _capsulePath(Offset a, Offset b, double width) {
  final r = width / 2;
  final delta = b - a;
  final len = delta.distance;
  if (len < 1e-6) {
    return Path()..addOval(Rect.fromCircle(center: a, radius: r));
  }
  final ux = delta.dx / len;
  final uy = delta.dy / len;
  final nx = uy * r;
  final ny = -ux * r;
  final radius = Radius.circular(r);
  return Path()
    ..moveTo(a.dx + nx, a.dy + ny)
    ..lineTo(b.dx + nx, b.dy + ny)
    ..arcToPoint(Offset(b.dx - nx, b.dy - ny), radius: radius)
    ..lineTo(a.dx - nx, a.dy - ny)
    ..arcToPoint(Offset(a.dx + nx, a.dy + ny), radius: radius)
    ..close();
}

/// Builds a closed filled path equivalent to stroking a circular arc with
/// [StrokeCap.round] and [strokeWidth].
Path _roundedArcPath(
  Offset center,
  double radius,
  double startAngle,
  double sweepAngle,
  double strokeWidth,
) {
  final half = strokeWidth / 2;
  final rOut = radius + half;
  final rIn = radius - half;
  final endAngle = startAngle + sweepAngle;
  final c0 = math.cos(startAngle);
  final s0 = math.sin(startAngle);
  final c1 = math.cos(endAngle);
  final s1 = math.sin(endAngle);
  final out0 = Offset(center.dx + rOut * c0, center.dy + rOut * s0);
  final out1 = Offset(center.dx + rOut * c1, center.dy + rOut * s1);
  final in1 = Offset(center.dx + rIn * c1, center.dy + rIn * s1);
  final in0 = Offset(center.dx + rIn * c0, center.dy + rIn * s0);
  final cap = Radius.circular(half);
  final largeArc = sweepAngle.abs() > math.pi;
  return Path()
    ..moveTo(out0.dx, out0.dy)
    ..arcToPoint(out1, radius: Radius.circular(rOut), largeArc: largeArc)
    ..arcToPoint(in1, radius: cap)
    ..arcToPoint(
      in0,
      radius: Radius.circular(rIn),
      largeArc: largeArc,
      clockwise: false,
    )
    ..arcToPoint(out0, radius: cap)
    ..close();
}

/// Builds a closed filled path equivalent to filling a circular sector and
/// stroking it with [StrokeJoin.round] and [joinWidth].
Path _roundedWedgePath(
  Offset origin,
  double radius,
  double startAngle,
  double sweepAngle,
  double joinWidth,
) {
  final r = joinWidth / 2;
  final endAngle = startAngle + sweepAngle;
  final u0 = Offset(math.cos(startAngle), math.sin(startAngle));
  final u1 = Offset(math.cos(endAngle), math.sin(endAngle));
  final n0 = Offset(u0.dy, -u0.dx);
  final n1 = Offset(-u1.dy, u1.dx);
  final cLeft = origin + u0 * radius;
  final cRight = origin + u1 * radius;
  final pLeftIn = cLeft + n0 * r;
  final pLeftOut = origin + u0 * (radius + r);
  final pRightIn = origin + u1 * (radius + r);
  final pRightOut = cRight + n1 * r;
  final pApexIn = origin + n1 * r;
  final pApexOut = origin + n0 * r;
  final corner = Radius.circular(r);
  return Path()
    ..moveTo(pLeftIn.dx, pLeftIn.dy)
    ..arcToPoint(pLeftOut, radius: corner)
    ..arcToPoint(
      pRightIn,
      radius: Radius.circular(radius + r),
      largeArc: sweepAngle > math.pi,
    )
    ..arcToPoint(pRightOut, radius: corner)
    ..lineTo(pApexIn.dx, pApexIn.dy)
    ..arcToPoint(pApexOut, radius: corner)
    ..close();
}

// Cellular signal --------------------------------------------------------

const double _barWidth = 3;
const double _barGap = 1.5;
const double _barRadius = 1;
const double _signalWidth = 4 * _barWidth + 3 * _barGap;

/// Bar heights over the grid, rising evenly; the first stays a bar, not a
/// dot.
const List<double> _barHeights = [0.38, 0.5867, 0.7933, 1];

/// What the cellular mark says besides the number of bars.
enum CellularMark {
  /// Registered: the lit bars are the signal, none lit is no signal.
  bars,

  /// The SIM is there but no network took it: searching, or no service.
  noService,

  /// The SIM waits for its PIN or PUK.
  locked,

  /// The modem or its manager cannot say: starting, or gone.
  unavailable,
}

/// Four rising bars, lit up to [level], the rest dimmed. A state without a
/// signal dims every bar and marks the empty corner above the short ones.
class SignalGlyph extends StatelessWidget {
  const SignalGlyph({
    super.key,
    this.mark = CellularMark.bars,
    this.level = 0,
    this.height = _grid,
    this.color,
  });

  final CellularMark mark;

  /// Lit bars, 0 to 4.
  final int level;
  final double height;
  final Color? color;

  /// Quarters of a strength percentage, as Wi-Fi rounds its own.
  static int levelOf(int strength) => (strength.clamp(0, 100) / 25).ceil();

  bool get active => mark == CellularMark.bars;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? context.shellColors.textPrimary;
    return CustomPaint(
      size: Size(height * _signalWidth / _grid, height),
      painter: _SignalPainter(
        mark: mark,
        level: active ? level.clamp(0, 4) : 0,
        color: foreground,
      ),
    );
  }
}

class _SignalPainter extends CustomPainter {
  const _SignalPainter({
    required this.mark,
    required this.level,
    required this.color,
  });

  final CellularMark mark;
  final int level;
  final Color color;

  /// A state without a signal marks the corner the short bars leave empty,
  /// in a box this many units square.
  static const double _badge = 5;

  /// Bars keep this clear of the badge.
  static const double _badgeClearance = 1.1;

  static final Path _badgedClipPath = Path.combine(
    PathOperation.difference,
    Path()..addRect(const Rect.fromLTRB(0, 0, _signalWidth, _grid)),
    Path()..addRRect(
      RRect.fromLTRBR(
        -_badgeClearance,
        -_badgeClearance,
        _badge + _badgeClearance,
        _badge + _badgeClearance,
        const Radius.circular(_badgeClearance + 1),
      ),
    ),
  );

  static final Path _noServicePath = Path.combine(
    PathOperation.union,
    _capsulePath(const Offset(0.75, 0.75), const Offset(4.25, 4.25), 1.45),
    _capsulePath(const Offset(4.25, 0.75), const Offset(0.75, 4.25), 1.45),
  );

  static final Path _lockedPath = Path.combine(
    PathOperation.union,
    Path()
      ..moveTo(0.8, 2.6)
      ..lineTo(0.8, 1.7)
      ..arcToPoint(const Offset(4.2, 1.7), radius: const Radius.circular(1.7))
      ..lineTo(4.2, 2.6)
      ..lineTo(3.2, 2.6)
      ..lineTo(3.2, 1.7)
      ..arcToPoint(
        const Offset(1.8, 1.7),
        radius: const Radius.circular(0.7),
        clockwise: false,
      )
      ..lineTo(1.8, 2.6)
      ..close(),
    Path()
      ..addRRect(RRect.fromLTRBR(0.3, 2.3, 4.7, 5, const Radius.circular(0.7))),
  );

  static final RRect _unavailableStem = RRect.fromLTRBR(
    2.5 - 0.725,
    0.75 - 0.725,
    2.5 + 0.725,
    2.5 + 0.725,
    const Radius.circular(0.725),
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / _grid);
    final lit = Paint()..color = color;
    final dim = Paint()..color = color.withValues(alpha: _dimAlpha);
    final badged = mark != CellularMark.bars;
    canvas.save();
    if (badged) {
      canvas.clipPath(_badgedClipPath);
    }
    for (var i = 0; i < 4; i++) {
      final left = i * (_barWidth + _barGap);
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          _grid * (1 - _barHeights[i]),
          left + _barWidth,
          _grid,
          const Radius.circular(_barRadius),
        ),
        i < level ? lit : dim,
      );
    }
    canvas.restore();
    if (!badged) return;
    switch (mark) {
      case CellularMark.bars:
        break;
      case CellularMark.noService:
        canvas.drawPath(_noServicePath, lit);
      case CellularMark.unavailable:
        canvas
          ..drawRRect(_unavailableStem, lit)
          ..drawCircle(const Offset(2.5, 4.25), 0.75, lit);
      case CellularMark.locked:
        // A padlock: a shackle over its body.
        canvas.drawPath(_lockedPath, lit);
    }
  }

  @override
  bool shouldRepaint(_SignalPainter old) =>
      old.mark != mark || old.level != level || old.color != color;
}

// Wi-Fi ------------------------------------------------------------------

/// The fan opens 45 degrees either side of straight up.
const double _wifiHalfAngle = math.pi / 4;

/// Corner rounding of the fan's base wedge.
const double _wifiJoin = 1.6;
const double _wifiArc = 2.4;
const double _wifiGap = 1.5;

/// The fan's point, its ink touching the bottom of the grid.
const double _wifiOriginY = _grid - _wifiJoin / 2;

/// Centre lines of the two arcs: the outer one's ink touches the top.
const double _wifiOuter = _wifiOriginY - _wifiArc / 2;
const double _wifiInner = _wifiOuter - _wifiArc - _wifiGap;

/// The wedge's path radius; its rounded ink reaches [_wifiJoin] / 2 further.
const double _wifiWedge = _wifiInner - _wifiArc / 2 - _wifiGap - _wifiJoin / 2;

/// The outer arc's round caps set the width.
final double _wifiHalfWidth =
    _wifiOuter * math.sin(_wifiHalfAngle) + _wifiArc / 2;
final double _wifiWidth = 2 * _wifiHalfWidth;

/// A Wi-Fi fan of a base wedge and two arcs, lit by signal, the rest dimmed;
/// all dimmed while no network is connected. Drawn rather than an icon so
/// every level has the same ink box as the other marks.
class WifiGlyph extends StatelessWidget {
  const WifiGlyph({
    super.key,
    required this.active,
    this.strength = 0,
    this.level,
    this.height = _grid,
    this.color,
  });

  final bool active;
  final int strength;

  /// Explicit lit segments, 1 to 3, when already quantized by the caller.
  /// When omitted, derived from [strength] via [levelOf].
  final int? level;
  final double height;
  final Color? color;

  /// Lit segments, 1 to 3, while connected.
  static int levelOf(int strength) =>
      (strength.clamp(0, 100) * 3 / 100).ceil().clamp(1, 3);

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? context.shellColors.textPrimary;
    final resolvedLevel = active
        ? (level?.clamp(1, 3) ?? levelOf(strength))
        : 0;
    return CustomPaint(
      size: Size(height * _wifiWidth / _grid, height),
      painter: _WifiPainter(level: resolvedLevel, color: foreground),
    );
  }
}

class _WifiPainter extends CustomPainter {
  const _WifiPainter({required this.level, required this.color});

  final int level;
  final Color color;

  static const double _start = -math.pi / 2 - _wifiHalfAngle;
  static const double _sweep = 2 * _wifiHalfAngle;
  static final Offset _origin = Offset(_wifiHalfWidth, _wifiOriginY);
  static final Path _wedgePath = _roundedWedgePath(
    _origin,
    _wifiWedge,
    _start,
    _sweep,
    _wifiJoin,
  );
  static final Path _innerArcPath = _roundedArcPath(
    _origin,
    _wifiInner,
    _start,
    _sweep,
    _wifiArc,
  );
  static final Path _outerArcPath = _roundedArcPath(
    _origin,
    _wifiOuter,
    _start,
    _sweep,
    _wifiArc,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / _grid);
    Color tone(int segment) =>
        segment < level ? color : color.withValues(alpha: _dimAlpha);
    // Filled paths avoid stroked drawPath/drawArc and saveLayer so the status
    // bar stays on Stagecraft's direct-draw path without full-screen fallback.
    canvas
      ..drawPath(_wedgePath, Paint()..color = tone(0))
      ..drawPath(_innerArcPath, Paint()..color = tone(1))
      ..drawPath(_outerArcPath, Paint()..color = tone(2));
  }

  @override
  bool shouldRepaint(_WifiPainter old) =>
      old.level != level || old.color != color;
}

// Battery ----------------------------------------------------------------

const double _batteryBody = 23.5;
const double _batteryRadius = 4;
const double _batteryTail = 5;
const double _batteryWidth = _batteryBody + _batteryTail;

const Color _batteryChargingFill = Color(0xFF1FCB4A);
const Color _batteryChargingInk = Color(0xFF00390F);
const Color _batteryLowFill = Color(0xFFE5392F);

/// The battery as a Googlebook and a Pixel draw it: one flat rounded body
/// with a hard-edged level, the number inside it and a small detached
/// terminal. Charging turns the body green and lays a bolt over its end.
class _BatteryGlyph extends StatelessWidget {
  const _BatteryGlyph({
    required this.status,
    required this.height,
    required this.foreground,
  });

  final BatteryStatus status;
  final double height;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final capacity = status.capacity?.clamp(0, 100);
    final level = (capacity ?? 0) / 100;
    final charging = status.charging;
    final low = _batteryLow(status);
    final lightBase = foreground.computeLuminance() > 0.4;
    final fill = charging
        ? _batteryChargingFill
        : low
        ? _batteryLowFill
        : foreground;
    // The digits cross the empty part too, so a green or red battery keeps
    // enough of its colour there to carry them.
    final track = charging || low
        ? Color.lerp(fill, ShellMediaColors.darkness, 0.38)!
        : foreground.withValues(alpha: foreground.a * 0.55);
    final ink = low
        ? ShellMediaColors.contrastLight
        : charging
        ? (level < 0.5 ? ShellMediaColors.contrastLight : _batteryChargingInk)
        : lightBase
        ? ShellMediaColors.darkness
        : ShellMediaColors.contrastLight;
    final unit = height / _grid;
    return SizedBox(
      width: _batteryWidth * unit,
      height: height,
      child: CustomPaint(
        painter: _BatteryPainter(
          level: level,
          fill: fill,
          track: track,
          tail: foreground,
          bolt: charging,
          full: capacity == 100,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: _batteryBody * unit,
            child: Center(
              child: Text(
                capacity == null ? '–' : '$capacity',
                textScaler: TextScaler.noScaling,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: ShellText.base.copyWith(
                  color: ink,
                  fontSize: 10.5 * unit,
                  height: 1,
                  letterSpacing: -0.2 * unit,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BatteryPainter extends CustomPainter {
  const _BatteryPainter({
    required this.level,
    required this.fill,
    required this.track,
    required this.tail,
    required this.bolt,
    required this.full,
  });

  final double level;
  final Color fill;
  final Color track;
  final Color tail;
  final bool bolt;
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / _grid);
    const body = Rect.fromLTWH(0, 0, _batteryBody, _grid);
    const edge = _batteryBody;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(_batteryRadius)),
      );
    // Side by side, not one over the other: the level's soft edge would
    // otherwise show the track through it.
    final split = edge * level;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, 0, split, _grid),
        Paint()
          ..color = fill
          ..isAntiAlias = false,
      )
      ..drawRect(
        Rect.fromLTRB(split, 0, edge, _grid),
        Paint()
          ..color = track
          ..isAntiAlias = false,
      )
      ..restore();
    if (bolt) {
      Offset at(double x, double y) => Offset(edge - 3 + x * 8, -1 + y * 15);
      canvas.drawPath(
        Path()..addPolygon([
          at(0.72, 0.08),
          at(0.02, 0.58),
          at(0.42, 0.58),
          at(0.28, 0.92),
          at(0.98, 0.42),
          at(0.58, 0.42),
        ], true),
        Paint()..color = tail,
      );
      return;
    }
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        edge + 1.2,
        _grid * 0.29,
        edge + 2.6,
        _grid * 0.71,
        topRight: const Radius.circular(1.4),
        bottomRight: const Radius.circular(1.4),
      ),
      Paint()..color = full ? tail : tail.withValues(alpha: tail.a * 0.55),
    );
  }

  @override
  bool shouldRepaint(_BatteryPainter old) =>
      old.level != level ||
      old.fill != fill ||
      old.track != track ||
      old.tail != tail ||
      old.bolt != bolt ||
      old.full != full;
}

bool _batteryLow(BatteryStatus status) =>
    !status.charging && status.capacity != null && status.capacity! < 15;

Widget _batteryGlyph(
  BatteryStatus status,
  StatusRowMetrics metrics,
  Color foreground,
) => _BatteryGlyph(
  status: status,
  height: metrics.iconHeight,
  foreground: foreground,
);

/// The battery with its percentage, which the mark carries inside it.
class BatteryMark extends StatelessWidget {
  const BatteryMark({
    super.key,
    required this.status,
    this.scale = 1.0,
    this.color,
  });

  final BatteryStatus status;
  final double scale;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      BatteryIconMark(status: status, scale: scale, color: color);
}

/// The battery as one mark, for the lock screen and the status row.
class BatteryIconMark extends StatelessWidget {
  const BatteryIconMark({
    super.key,
    required this.status,
    this.scale = 1.0,
    this.color,
  });

  final BatteryStatus status;
  final double scale;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? context.shellColors.textPrimary;
    return _batteryGlyph(status, StatusRowMetrics(scale), foreground);
  }
}

// Rows -------------------------------------------------------------------

/// The compact status cluster (signal · wifi · battery) shared by the status
/// bar and the shade header.
class StatusCluster extends StatelessWidget {
  const StatusCluster({
    super.key,
    required this.battery,
    this.color,
    this.scale = 1,
  });

  final BatteryStatus battery;
  final Color? color;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MobileConnectivityMarks(color: color, scale: scale),
        SizedBox(width: StatusRowMetrics(scale).groupGap),
        BatteryMark(status: battery, scale: scale, color: color),
      ],
    );
  }
}

/// The status cluster of the lock screen.
class StatusIconCluster extends StatelessWidget {
  const StatusIconCluster({
    super.key,
    required this.battery,
    this.color,
    this.scale = 1,
  });

  final BatteryStatus battery;
  final Color? color;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MobileConnectivityMarks(color: color, scale: scale),
        SizedBox(width: StatusRowMetrics(scale).groupGap),
        BatteryIconMark(status: battery, scale: scale, color: color),
      ],
    );
  }
}

/// The cellular mark a snapshot shows, and its lit bars.
({CellularMark mark, int level}) cellularMarkOf(MobileNetworkSnapshot mobile) {
  // The bars show the network's signal whenever the SIM is registered, with
  // or without mobile data.
  final present = mobile.simPresence == MobileSimPresence.present;
  if (present && mobile.radioPowered && mobile.registered && !mobile.locked) {
    return (
      mark: CellularMark.bars,
      level: SignalGlyph.levelOf(mobile.strength),
    );
  }
  if (present && mobile.locked) {
    return (mark: CellularMark.locked, level: 0);
  }
  if (present && mobile.managerAvailable && mobile.radioPowered) {
    return (mark: CellularMark.noService, level: 0);
  }
  return (mark: CellularMark.unavailable, level: 0);
}

enum _CellularSemanticState { connected, locked, unavailable, disconnected }

class MobileConnectivityMarks extends LiveGatedConsumerWidget {
  const MobileConnectivityMarks({super.key, this.color, this.scale = 1});
  final Color? color;
  final double scale;

  @override
  Widget buildLive(BuildContext context, WidgetRef ref) {
    final wifi = ref.watch(
      networkConnectivityProvider.select((state) {
        final connected = state.snapshot.connectedNetwork;
        return (
          active: connected != null,
          level: connected == null ? 0 : WifiGlyph.levelOf(connected.strength),
        );
      }),
    );
    final cellular = ref.watch(
      mobileNetworkProvider.select((discovery) {
        final lastMobile = discovery.value ?? const MobileNetworkSnapshot();
        final mobile = discovery.isLoading || discovery.hasError
            ? lastMobile.unavailable()
            : lastMobile;
        final radioOffline = mobile.modemPath != null && !mobile.radioPowered;
        if (radioOffline || !mobile.showCellular) {
          return (
            radioOffline: radioOffline,
            showCellular: false,
            mark: CellularMark.unavailable,
            level: 0,
            technology: '',
            semanticState: _CellularSemanticState.unavailable,
          );
        }
        final mark = cellularMarkOf(mobile);
        // The technology shows, before the bars, while data runs over it.
        final technology = mobile.cellularWorking ? mobile.technology : '';
        final semanticState = mobile.cellularWorking
            ? _CellularSemanticState.connected
            : mark.mark == CellularMark.locked
            ? _CellularSemanticState.locked
            : mobile.simPresence == MobileSimPresence.unknown ||
                  !mobile.managerAvailable
            ? _CellularSemanticState.unavailable
            : _CellularSemanticState.disconnected;
        return (
          radioOffline: false,
          showCellular: true,
          mark: mark.mark,
          level: mark.level,
          technology: technology,
          semanticState: semanticState,
        );
      }),
    );
    final airplaneMode =
        ref.watch(airplaneModeProvider.select((state) => state.enabled)) ||
        cellular.radioOffline;
    final foreground = color ?? context.shellColors.textPrimary;
    final metrics = StatusRowMetrics(scale);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (airplaneMode) ...[
          Semantics(
            label: 'Airplane mode',
            child: _AirplaneGlyph(metrics: metrics, color: foreground),
          ),
          SizedBox(width: metrics.groupGap),
        ] else if (cellular.showCellular) ...[
          Semantics(
            // The technology is the value, not text merged into the label.
            excludeSemantics: true,
            value: cellular.technology,
            label: switch (cellular.semanticState) {
              _CellularSemanticState.connected => context.l10n.mobileConnected,
              _CellularSemanticState.locked => context.l10n.simLocked,
              _CellularSemanticState.unavailable =>
                context.l10n.mobileUnavailable,
              _CellularSemanticState.disconnected =>
                context.l10n.mobileDisconnected,
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cellular.technology.isNotEmpty) ...[
                  _StatusLabel(
                    text: cellular.technology,
                    metrics: metrics,
                    color: foreground,
                  ),
                  SizedBox(width: metrics.labelGap),
                ],
                SignalGlyph(
                  mark: cellular.mark,
                  level: cellular.level,
                  height: metrics.iconHeight,
                  color: foreground,
                ),
              ],
            ),
          ),
          SizedBox(width: metrics.groupGap),
        ],
        WifiGlyph(
          active: wifi.active,
          level: wifi.level,
          height: metrics.iconHeight,
          color: foreground,
        ),
      ],
    );
  }
}

/// The airplane, its ink as tall as the other marks.
class _AirplaneGlyph extends StatelessWidget {
  const _AirplaneGlyph({required this.metrics, required this.color});

  final StatusRowMetrics metrics;
  final Color color;

  /// The rounded airplane's ink spans this much of its icon box.
  static const double _ink = 20 / 24;

  @override
  Widget build(BuildContext context) {
    final height = metrics.iconHeight;
    return SizedBox.square(
      dimension: height,
      child: OverflowBox(
        maxWidth: height / _ink,
        maxHeight: height / _ink,
        child: Icon(
          Icons.airplanemode_active_rounded,
          size: height / _ink,
          color: color,
        ),
      ),
    );
  }
}
