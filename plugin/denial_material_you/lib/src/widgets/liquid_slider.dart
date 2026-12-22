import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../color/theme.dart';
import 'motion.dart';

/// A fat, tall liquid pill slider (vertical or horizontal) matching
/// `design/converge.html` (`desk-qs.png`) and built strictly on Denial's
/// Liquid Motion recipe:
///
/// - **Direct finger tracking:** while dragged, the level follows the pointer
///   with zero slop; springs take over on release with the pointer's velocity.
/// - **Values pour:** taps, scroll steps, and external changes pour on
///   [LiquidTuning.level] while the liquid meniscus bulges and rings on
///   [LiquidTuning.surface], with a crisp centered capsule handle nestled
///   inside the top of the fill.
/// - **Rubber band & stretch:** dragging past either end stretches the body
///   like rubber; steps tug the body with squash-and-stretch and width
///   thinning.
/// - **Zero opacity layers:** icons and percentage readouts are painted twice
///   (in `onSurface` over the translucent glass track, and in `onPrimary`
///   clipped to the liquid fill path).
/// - **Zero per-frame widget rebuilds:** one [LiquidMotionController] drives a
///   `CustomPaint` inside a `RepaintBoundary` and stops its ticker at rest.
class LiquidSlider extends StatefulWidget {
  const LiquidSlider({
    required this.value,
    required this.icon,
    required this.label,
    required this.onChanged,
    required this.onChangeEnd,
    this.onChangeStart,
    this.axis = Axis.vertical,
    this.muted = false,
    this.showPercentOnInteract = true,
    this.splitTrack = false,
    this.radius = 24,
    this.rubberReach = 12,
    this.step = 0.05,
    this.colors,
    super.key,
  });

  /// Solid colours for the flat system look: no gradient, rim or glass.
  /// Null keeps the liquid glass look.
  final LiquidSliderColors? colors;

  /// Normalized level in `[0, 1]`.
  final double value;
  final IconData icon;
  final String label;
  final VoidCallback? onChangeStart;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final Axis axis;
  final bool muted;
  final bool showPercentOnInteract;
  final bool splitTrack;
  final double radius;
  final double rubberReach;
  final double step;

  @override
  State<LiquidSlider> createState() => _LiquidSliderState();
}

class _LiquidSliderState extends State<LiquidSlider>
    with SingleTickerProviderStateMixin {
  late final _LiquidSliderMotion _motion = _LiquidSliderMotion(
    this,
    initial: widget.value.clamp(0.0, 1.0),
    muted: widget.muted,
  );
  ValueListenable<double>? _reveal;
  double _lastReveal = 1;
  bool _dragging = false;
  bool _hovered = false;
  double _dragStartLevel = 0;
  double _dragTravel = 0;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.reduced = _reduceMotion;
    final reveal = BeadRevealScope.maybeOf(context);
    if (reveal != _reveal) {
      _reveal?.removeListener(_onReveal);
      _reveal = reveal?..addListener(_onReveal);
      _lastReveal = reveal?.value ?? 1;
    }
  }

  @override
  void didUpdateWidget(LiquidSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.reduced = _reduceMotion;
    if (oldWidget.muted != widget.muted) {
      _motion.setMuted(widget.muted);
    }
    if (!_dragging && (oldWidget.value - widget.value).abs() > 0.0005) {
      _motion.pour(widget.value.clamp(0.0, 1.0), tug: true);
    }
  }

  @override
  void dispose() {
    _reveal?.removeListener(_onReveal);
    _motion.dispose();
    super.dispose();
  }

  void _onReveal() {
    final next = _reveal!.value;
    // Once the parent bead has formed into the panel, pour up from empty.
    if (_lastReveal < 0.6 && next >= 0.6 && !_dragging) {
      _motion.pourFromEmpty(widget.value.clamp(0.0, 1.0));
    }
    _lastReveal = next;
  }

  double _fractionFor(Offset local, Size size) {
    if (widget.axis == Axis.vertical) {
      return size.height <= 0
          ? 0
          : (1 - local.dy / size.height).clamp(0.0, 1.0).toDouble();
    }
    return size.width <= 0
        ? 0
        : (local.dx / size.width).clamp(0.0, 1.0).toDouble();
  }

  void _startDrag(Size size) {
    _dragging = true;
    _dragStartLevel = _motion.levelTarget;
    _dragTravel = 0;
    widget.onChangeStart?.call();
    _motion.grab(true);
  }

  void _updateDrag(double delta, Size size) {
    final extent = math.max(
      1.0,
      widget.axis == Axis.vertical ? size.height : size.width,
    );
    _dragTravel += widget.axis == Axis.vertical ? -delta : delta;
    final raw = _dragStartLevel + _dragTravel / extent;
    _motion.follow(raw, extent, widget.rubberReach);
    widget.onChanged(raw.clamp(0.0, 1.0).toDouble());
  }

  void _endDrag() {
    if (!_dragging) return;
    _dragging = false;
    _motion.release();
    widget.onChangeEnd(_motion.levelTarget);
  }

  void _tapAt(Offset local, Size size) {
    final next = _fractionFor(local, size);
    widget.onChangeStart?.call();
    _motion.pour(next, tug: true);
    widget.onChanged(next);
    widget.onChangeEnd(next);
  }

  void _stepBy(double delta) {
    final next = (_motion.levelTarget + delta).clamp(0.0, 1.0).toDouble();
    final atLimit =
        (delta > 0 && _motion.levelTarget >= 0.999) ||
        (delta < 0 && _motion.levelTarget <= 0.001);
    widget.onChangeStart?.call();
    _motion.pour(next, tug: true, limitDirection: atLimit ? delta.sign : 0);
    widget.onChanged(next);
    widget.onChangeEnd(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final flat = widget.colors;
    final fill = flat?.fill ?? scheme.primary;
    final textStyle = Theme.of(context).textTheme.labelMedium;
    final percent = (_motion.levelTarget * 100).round();
    final dark = scheme.brightness == Brightness.dark;
    final vertical = widget.axis == Axis.vertical;

    return Semantics(
      slider: true,
      label: widget.label,
      value: '$percent%',
      increasedValue:
          '${(percent + (widget.step * 100).round()).clamp(0, 100)}%',
      decreasedValue:
          '${(percent - (widget.step * 100).round()).clamp(0, 100)}%',
      onIncrease: () => _stepBy(widget.step),
      onDecrease: () => _stepBy(-widget.step),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(
            constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : (vertical ? 64 : 240),
            constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : (vertical ? 152 : 48),
          );
          _motion.extent = vertical ? size.height : size.width;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Listener(
              onPointerSignal: (event) {
                if (event is PointerScrollEvent && event.scrollDelta.dy != 0) {
                  _stepBy(
                    event.scrollDelta.dy > 0 ? -widget.step : widget.step,
                  );
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tapAt(d.localPosition, size),
                onVerticalDragStart: vertical ? (_) => _startDrag(size) : null,
                onVerticalDragUpdate: vertical
                    ? (d) => _updateDrag(d.delta.dy, size)
                    : null,
                onVerticalDragEnd: vertical ? (_) => _endDrag() : null,
                onVerticalDragCancel: vertical ? _endDrag : null,
                onHorizontalDragStart: !vertical
                    ? (_) => _startDrag(size)
                    : null,
                onHorizontalDragUpdate: !vertical
                    ? (d) => _updateDrag(d.delta.dx, size)
                    : null,
                onHorizontalDragEnd: !vertical ? (_) => _endDrag() : null,
                onHorizontalDragCancel: !vertical ? _endDrag : null,
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: size,
                    painter: _LiquidSliderPainter(
                      motion: _motion,
                      axis: widget.axis,
                      icon: widget.icon,
                      radius: widget.radius,
                      splitTrack: widget.splitTrack && !vertical,
                      showPercent:
                          widget.showPercentOnInteract &&
                          (_dragging || (_hovered && flat == null)),
                      hovered: _hovered,
                      flat: flat != null,
                      trackColor: flat?.track ?? tokens.glassTileFill,
                      fillColor: fill,
                      fillHighlightColor: flat != null
                          ? fill
                          : Color.lerp(
                              fill,
                              dark ? Colors.white : scheme.primaryContainer,
                              dark ? .14 : .12,
                            )!,
                      mutedFillColor: scheme.outline,
                      rimColor: Colors.white.withValues(
                        alpha: dark ? 0.14 : 0.34,
                      ),
                      rimGrabColor: Colors.white.withValues(
                        alpha: dark ? 0.34 : 0.68,
                      ),
                      inkOnTrack: flat?.onTrack ?? scheme.onSurface,
                      inkOnFill: flat?.onFill ?? scheme.onPrimary,
                      labelStyle: textStyle,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LiquidSliderMotion extends LiquidMotionController {
  _LiquidSliderMotion(
    super.vsync, {
    required double initial,
    required bool muted,
  }) : _level = LiquidTuning.level(initial),
       _surface = LiquidTuning.surface(),
       _stretch = LiquidTuning.stretch(),
       _grab = LiquidTuning.grab(),
       _mute = LiquidTuning.mute(muted ? 1 : 0);

  final LiquidSpring _level;
  final LiquidSpring _surface;
  final LiquidSpring _stretch;
  final LiquidSpring _grab;
  final LiquidSpring _mute;

  bool reduced = false;
  bool _holding = false;
  double extent = 152;
  double _fingerVelocity = 0;
  double _lastRaw = 0;
  double _time = 0;

  double get level => _level.value;
  double get levelTarget => _level.target;
  double get bulge => _surface.value;
  double get stretch => _stretch.value;
  double get grabValue => _grab.value;
  double get muteValue => _mute.value;
  double get time => _time;

  @override
  List<LiquidSpring> get springs => [_level, _surface, _stretch, _grab, _mute];

  void setMuted(bool muted) {
    _mute.target = muted ? 1 : 0;
    kick(reduceMotion: reduced);
  }

  void grab(bool active) {
    _holding = active;
    _grab.target = active ? 1 : 0;
    _lastRaw = _level.value;
    _fingerVelocity = 0;
    kick(reduceMotion: reduced);
  }

  /// Directly sets level under the finger (zero lag) and rubber-bands past ends.
  void follow(double raw, double sizePx, double reach) {
    final clamped = raw.clamp(0.0, 1.0).toDouble();
    final deltaPx = (raw - _lastRaw) * sizePx;
    _lastRaw = raw;
    final sampleVelocity = deltaPx * 60;
    _fingerVelocity = LiquidTuning.fingerVelocity(
      _fingerVelocity,
      sampleVelocity,
    );
    _level.set(clamped);
    _surface.target = LiquidTuning.surfaceTarget(_fingerVelocity);
    if (raw < 0) {
      _stretch.set(LiquidTuning.rubberBand(raw * sizePx, reach: reach));
    } else if (raw > 1) {
      _stretch.set(LiquidTuning.rubberBand((raw - 1) * sizePx, reach: reach));
    } else {
      _stretch.target = 0;
    }
    kick(reduceMotion: reduced);
  }

  void release() {
    _holding = false;
    _grab.target = 0;
    _stretch.target = 0;
    _surface.target = 0;
    _surface.kick(_fingerVelocity * 0.03);
    _fingerVelocity = 0;
    kick(reduceMotion: reduced);
  }

  void pour(double next, {bool tug = false, double limitDirection = 0}) {
    final clamped = next.clamp(0.0, 1.0).toDouble();
    final diff = clamped - _level.target;
    _level.target = clamped;
    if (tug) {
      if (limitDirection != 0) {
        _stretch.kick(limitDirection * LiquidTuning.limitKick);
      } else if (diff.abs() > 0.001) {
        _stretch.kick(diff.sign * LiquidTuning.stepKick);
      }
    }
    kick(reduceMotion: reduced);
  }

  void pourFromEmpty(double next) {
    _level.set(0);
    _surface.set(0);
    _level.target = next.clamp(0.0, 1.0).toDouble();
    kick(reduceMotion: reduced);
  }

  @override
  bool advance(double dt) {
    _time += dt;
    if (!_holding) {
      _level.step(dt);
      _surface.target = LiquidTuning.surfaceTarget(_level.velocity * extent);
    } else {
      _fingerVelocity *= LiquidTuning.fingerDecay(dt);
      _surface.target = LiquidTuning.surfaceTarget(_fingerVelocity);
    }
    _surface.step(dt);
    _stretch.step(dt);
    _grab.step(dt);
    _mute.step(dt);

    if (_holding) return false;
    return _level.resting(0.001) &&
        _surface.resting(0.05) &&
        _stretch.resting(0.05) &&
        _grab.resting(0.005) &&
        _mute.resting(0.005);
  }
}

/// Solid slider colours (see [LiquidSlider.colors]).
@immutable
final class LiquidSliderColors {
  const LiquidSliderColors({
    required this.track,
    required this.fill,
    required this.onTrack,
    required this.onFill,
  });

  final Color track;
  final Color fill;
  final Color onTrack;
  final Color onFill;
}

class _LiquidSliderPainter extends CustomPainter {
  _LiquidSliderPainter({
    required this.motion,
    required this.flat,
    required this.axis,
    required this.icon,
    required this.radius,
    required this.splitTrack,
    required this.showPercent,
    required this.hovered,
    required this.trackColor,
    required this.fillColor,
    required this.fillHighlightColor,
    required this.mutedFillColor,
    required this.rimColor,
    required this.rimGrabColor,
    required this.inkOnTrack,
    required this.inkOnFill,
    required this.labelStyle,
  }) : super(repaint: motion);

  final _LiquidSliderMotion motion;
  final bool flat;
  final Axis axis;
  final IconData icon;
  final double radius;
  final bool splitTrack;
  final bool showPercent;
  final bool hovered;
  final Color trackColor;
  final Color fillColor;
  final Color fillHighlightColor;
  final Color mutedFillColor;
  final Color rimColor;
  final Color rimGrabColor;
  final Color inkOnTrack;
  final Color inkOnFill;
  final TextStyle? labelStyle;

  Path _liquidPath(
    Rect body,
    double level,
    double bulge,
    double time,
    double innerRadius,
  ) {
    final clamped = level.clamp(0.0, 1.0);
    if (clamped <= 0.001) return Path();
    final ripple = LiquidTuning.surfaceRipple(bulge, time);
    final sloshActive = bulge.abs() > 0.25 || ripple.abs() > 0.15;

    if (axis == Axis.vertical) {
      final fillHeight = body.height * clamped;
      final y = body.bottom - fillHeight;
      if (!sloshActive) {
        final r = Radius.circular(
          math.min(innerRadius, math.min(body.width, fillHeight) / 2),
        );
        return Path()..addRRect(
          RRect.fromLTRBAndCorners(
            body.left,
            y,
            body.right,
            body.bottom,
            topLeft: r,
            topRight: r,
          ),
        );
      }
      final corner = math.min(innerRadius * 0.65, body.width * 0.35);
      return Path()
        ..moveTo(body.left, y + corner + ripple)
        ..quadraticBezierTo(body.left, y + ripple, body.left + corner, y)
        ..cubicTo(
          body.left + body.width * 0.35,
          y - bulge,
          body.left + body.width * 0.65,
          y - bulge,
          body.right - corner,
          y - ripple,
        )
        ..quadraticBezierTo(
          body.right,
          y - ripple,
          body.right,
          y + corner - ripple,
        )
        ..lineTo(body.right, body.bottom + 2)
        ..lineTo(body.left, body.bottom + 2)
        ..close();
    }

    final fillWidth = body.width * clamped;
    final x = body.left + fillWidth;
    if (!sloshActive) {
      final r = Radius.circular(
        math.min(innerRadius, math.min(body.height, fillWidth) / 2),
      );
      return Path()..addRRect(
        RRect.fromLTRBAndCorners(
          body.left,
          body.top,
          x,
          body.bottom,
          topRight: r,
          bottomRight: r,
        ),
      );
    }
    return Path()
      ..moveTo(x + ripple, body.top)
      ..cubicTo(
        x + bulge,
        body.top + body.height * 0.3,
        x + bulge,
        body.top + body.height * 0.7,
        x - ripple,
        body.bottom,
      )
      ..lineTo(body.left - 2, body.bottom)
      ..lineTo(body.left - 2, body.top)
      ..close();
  }

  void _paintMeniscusHandle(Canvas canvas, Rect body, double level, Color ink) {
    final clamped = level.clamp(0.0, 1.0);
    final handlePaint = Paint()..color = ink.withValues(alpha: 0.42);
    if (axis == Axis.vertical) {
      final fillHeight = body.height * clamped;
      if (fillHeight < 52) return;
      final y = body.bottom - fillHeight + 9;
      final w = (body.width * 0.36).clamp(16.0, 24.0);
      final rect = Rect.fromCenter(
        center: Offset(body.center.dx, y),
        width: w,
        height: 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        handlePaint,
      );
      return;
    }
    final fillWidth = body.width * clamped;
    if (fillWidth < 52) return;
    final x = body.left + fillWidth - 9;
    final h = (body.height * 0.40).clamp(16.0, 24.0);
    final rect = Rect.fromCenter(
      center: Offset(x, body.center.dy),
      width: 4,
      height: h,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      handlePaint,
    );
  }

  void _paintGlyphs(Canvas canvas, Rect body, Color ink) {
    final glyph = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 20,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final Offset iconOffset = axis == Axis.vertical
        ? Offset(
            body.center.dx - glyph.width / 2,
            body.bottom - 14 - glyph.height,
          )
        : Offset(
            splitTrack ? body.right - 14 - glyph.width : body.left + 14,
            body.center.dy - glyph.height / 2,
          );
    glyph.paint(canvas, iconOffset);

    if (showPercent) {
      final pct = '${(motion.level.clamp(0.0, 1.0) * 100).round()}%';
      final tp = TextPainter(
        text: TextSpan(
          text: pct,
          style: (labelStyle ?? const TextStyle(fontSize: 12)).copyWith(
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()],
            fontVariations: const [FontVariation('wght', 700)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final Offset textOffset = axis == Axis.vertical
          ? Offset(body.center.dx - tp.width / 2, body.top + 12)
          : Offset(
              splitTrack ? body.left + 14 : body.right - 14 - tp.width,
              body.center.dy - tp.height / 2,
            );
      tp.paint(canvas, textOffset);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stretch = motion.stretch;
    final grab = motion.grabValue.clamp(0.0, 1.2);
    final thinScale = LiquidTuning.stretchWidthScale(stretch);
    final grabScale = 1.0 + 0.04 * grab;

    final Rect body;
    if (axis == Axis.vertical) {
      final w = size.width * thinScale * grabScale;
      final dx = (size.width - w) / 2;
      final top = stretch > 0 ? -stretch * 0.5 : 0.0;
      final bottom = stretch < 0 ? size.height - stretch * 0.5 : size.height;
      body = Rect.fromLTRB(dx, top, dx + w, bottom);
    } else {
      final h = size.height * thinScale * grabScale;
      final dy = (size.height - h) / 2;
      final left = stretch < 0 ? stretch * 0.5 : 0.0;
      final right = stretch > 0 ? size.width + stretch * 0.5 : size.width;
      body = Rect.fromLTRB(left, dy, right, dy + h);
    }

    if (splitTrack) {
      // M3 Expressive split-track capsule with translucent glass inactive
      // segment, luminous active gradient, live mute desaturation, and a crisp
      // vertical capsule thumb separated by a clean optical gap.
      final level = motion.level.clamp(0.0, 1.0);
      final muteT = motion.muteValue.clamp(0.0, 1.0);
      final activeBase = Color.lerp(fillColor, mutedFillColor, muteT)!;
      final activeTop = Color.lerp(fillHighlightColor, mutedFillColor, muteT)!;
      final activeShader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [activeBase, activeTop],
      ).createShader(body);
      final thumbWidth = 3.5 + grab * 1.25;
      final gapHalf = 4.5 + grab * 0.5;
      final thumbMargin = 6.0;
      final x =
          body.left + thumbMargin + (body.width - thumbMargin * 2) * level;
      // The flat look lets the thumb stand well clear of the track, as on
      // the reference desktop (34 px track, 42 px thumb).
      final inset = flat ? 5.0 : 4.0;
      final track = Rect.fromLTRB(
        body.left,
        body.top + inset,
        body.right,
        body.bottom - inset,
      );
      final outerR = Radius.circular(track.height / 2);
      const innerR = Radius.circular(5);
      final rimMix = math.max(hovered ? 0.35 : 0.0, grab.clamp(0.0, 1.0));
      final trackRim = Color.lerp(
        rimColor.withValues(alpha: rimColor.a * 0.72),
        rimGrabColor.withValues(alpha: rimGrabColor.a * 0.78),
        rimMix,
      )!;

      final activeRight = math.max(track.left, x - gapHalf);
      if (activeRight > track.left + 2) {
        final activeRect = Rect.fromLTRB(
          track.left,
          track.top,
          activeRight,
          track.bottom,
        );
        final activeRRect = RRect.fromRectAndCorners(
          activeRect,
          topLeft: outerR,
          bottomLeft: outerR,
          topRight: innerR,
          bottomRight: innerR,
        );
        canvas.save();
        canvas.clipRRect(activeRRect);
        canvas.drawRect(activeRect, Paint()..shader = activeShader);
        _paintGlyphs(canvas, body, inkOnFill);
        canvas.restore();
        if (!flat) {
          canvas.drawRRect(
            activeRRect.deflate(0.45),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.75
              ..color = Colors.white.withValues(alpha: hovered ? 0.28 : 0.16),
          );
        }
      }

      final inactiveLeft = math.min(track.right, x + gapHalf);
      if (track.right > inactiveLeft + 2) {
        final inactiveRect = Rect.fromLTRB(
          inactiveLeft,
          track.top,
          track.right,
          track.bottom,
        );
        final inactiveRRect = RRect.fromRectAndCorners(
          inactiveRect,
          topLeft: innerR,
          bottomLeft: innerR,
          topRight: outerR,
          bottomRight: outerR,
        );
        canvas.save();
        canvas.clipRRect(inactiveRRect);
        canvas.drawRect(inactiveRect, Paint()..color = trackColor);
        _paintGlyphs(canvas, body, inkOnTrack.withValues(alpha: 0.86));
        canvas.restore();
        if (!flat) {
          canvas.drawRRect(
            inactiveRRect.deflate(0.45),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.75
              ..color = trackRim,
          );
        }
      }

      final thumbRect = Rect.fromCenter(
        center: Offset(x, body.center.dy),
        width: thumbWidth,
        height: body.height - (flat ? 2 : 6),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(thumbRect, Radius.circular(thumbWidth / 2)),
        Paint()..color = activeBase,
      );
      return;
    }

    final outerRadius = math.min(radius, math.min(body.width, body.height) / 2);
    final rrect = RRect.fromRectAndRadius(body, Radius.circular(outerRadius));
    // Inner liquid meniscus corner tightens smoothly from 20 -> 15 while grabbed.
    final innerRadius = math.max(12.0, (outerRadius - 4) - 4 * grab);

    canvas.save();
    canvas.clipRRect(rrect);

    // 1. Translucent glass track fill + resting ink.
    canvas.drawRect(body, Paint()..color = trackColor);
    _paintGlyphs(canvas, body, inkOnTrack);

    // 2. Luminous liquid fill + meniscus handle + inverted ink clipped strictly
    //    to the liquid surface (zero opacity layers).
    final muteT = motion.muteValue.clamp(0.0, 1.0);
    final activeBase = Color.lerp(fillColor, mutedFillColor, muteT)!;
    final activeTop = Color.lerp(fillHighlightColor, mutedFillColor, muteT)!;
    final path = _liquidPath(
      body,
      motion.level,
      motion.bulge,
      motion.time,
      innerRadius,
    );
    final liquidPaint = Paint()
      ..shader = LinearGradient(
        begin: axis == Axis.vertical
            ? Alignment.topCenter
            : Alignment.centerRight,
        end: axis == Axis.vertical
            ? Alignment.bottomCenter
            : Alignment.centerLeft,
        colors: [activeTop, activeBase],
      ).createShader(body);
    canvas.drawPath(path, liquidPaint);
    canvas.save();
    canvas.clipPath(path);
    _paintMeniscusHandle(canvas, body, motion.level, inkOnFill);
    _paintGlyphs(canvas, body, inkOnFill);
    canvas.restore();

    canvas.restore();

    // 3. Specular rim hairline brightens gently while hovered or held.
    final rimMix = math.max(hovered ? 0.35 : 0.0, grab.clamp(0.0, 1.0));
    final rim = Color.lerp(rimColor, rimGrabColor, rimMix)!;
    canvas.drawRRect(
      rrect.deflate(0.45),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = rim,
    );
  }

  @override
  bool shouldRepaint(_LiquidSliderPainter old) =>
      old.motion != motion ||
      old.axis != axis ||
      old.icon != icon ||
      old.radius != radius ||
      old.splitTrack != splitTrack ||
      old.flat != flat ||
      old.showPercent != showPercent ||
      old.hovered != hovered ||
      old.trackColor != trackColor ||
      old.fillColor != fillColor ||
      old.fillHighlightColor != fillHighlightColor ||
      old.inkOnTrack != inkOnTrack ||
      old.inkOnFill != inkOnFill;
}
