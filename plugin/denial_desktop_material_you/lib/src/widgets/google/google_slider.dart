import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/motion.dart';

import 'google_look.dart';
import 'google_motion.dart';

/// The colours and proportions shared by every Google level control.
@immutable
class GoogleSliderColors {
  const GoogleSliderColors({
    required this.active,
    required this.onActive,
    required this.inactive,
    required this.onInactive,
    required this.handle,
  });

  factory GoogleSliderColors.of(BuildContext context, {bool enabled = true}) {
    final scheme = GoogleLook.of(context);
    Color dim(Color color) =>
        enabled ? color : color.withValues(alpha: color.a * 0.38);
    return GoogleSliderColors(
      active: dim(scheme.primary),
      onActive: dim(scheme.onPrimary),
      inactive: scheme.secondaryContainer,
      onInactive: dim(scheme.onSecondaryContainer),
      handle: dim(scheme.primary),
    );
  }

  final Color active;
  final Color onActive;
  final Color inactive;
  final Color onInactive;
  final Color handle;

  @override
  bool operator ==(Object other) =>
      other is GoogleSliderColors &&
      other.active == active &&
      other.onActive == onActive &&
      other.inactive == inactive &&
      other.onInactive == onInactive &&
      other.handle == handle;

  @override
  int get hashCode =>
      Object.hash(active, onActive, inactive, onInactive, handle);
}

/// Paints a level the Material 3 Expressive way: a thick track split by a
/// thin handle that stands taller than it, with the icon inside the track.
class GoogleSliderPainter extends CustomPainter {
  GoogleSliderPainter({
    required this.level,
    required this.colors,
    required this.axis,
    required this.textDirection,
    this.pressed = 0,
    this.icon,
    this.iconSize = 22,
    this.trackInset = 4,
    this.reversed = false,
    this.iconAtEnd = false,
    this.heldText,
    this.fontFamily,
    super.repaint,
  });

  final double Function() level;
  final GoogleSliderColors colors;
  final Axis axis;
  final TextDirection textDirection;

  /// 0 at rest, 1 under a finger: the handle thins.
  final double pressed;
  final IconData? icon;
  final double iconSize;

  /// How much taller the handle stands than the track, on each side.
  final double trackInset;

  /// Mirrors a horizontal track for right-to-left text.
  final bool reversed;

  /// Quick settings keep the icon by the full end, where the fill slides
  /// beneath it; it then stands in for the dot that marks full.
  final bool iconAtEnd;

  /// Replaces the icon while a finger holds the slider.
  final String? heldText;
  final String? fontFamily;

  static const double _gap = 6;
  static const double _innerRadius = 3;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Everything is laid out along x with the level growing to the right,
    // then turned upright for a vertical track.
    final length = axis == Axis.horizontal ? size.width : size.height;
    final thickness = axis == Axis.horizontal ? size.height : size.width;
    canvas.save();
    if (axis == Axis.vertical) {
      canvas
        ..translate(0, size.height)
        ..rotate(-1.5707963267948966);
    } else if (reversed) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final value = level().clamp(0.0, 1.0).toDouble();
    final handleWidth = math.max(1.5, 4 - 2 * pressed);
    final x = handleWidth / 2 + (length - handleWidth) * value;
    final top = trackInset;
    final bottom = thickness - trackInset;
    final outer = Radius.circular(
      ((bottom - top) / 2).clamp(0.0, 16.0).toDouble(),
    );
    // The track softens toward the handle while a finger holds it.
    final inner = Radius.circular(math.max(0, _innerRadius + 5 * pressed));

    void segment(double left, double right, bool active) {
      if (right - left <= 0.5) return;
      // A sliver left beside the handle keeps corners it has room for.
      Radius fit(Radius radius) =>
          Radius.circular(radius.x.clamp(0.0, (right - left) / 2).toDouble());
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          left,
          top,
          right,
          bottom,
          topLeft: active ? outer : fit(inner),
          bottomLeft: active ? outer : fit(inner),
          topRight: active ? fit(inner) : outer,
          bottomRight: active ? fit(inner) : outer,
        ).scaleRadii(),
        Paint()..color = active ? colors.active : colors.inactive,
      );
    }

    final activeEnd = x - handleWidth / 2 - _gap;
    final inactiveStart = x + handleWidth / 2 + _gap;
    segment(0, activeEnd, true);
    segment(inactiveStart, length, false);

    canvas.drawRRect(
      RRect.fromLTRBR(
        x - handleWidth / 2,
        0,
        x + handleWidth / 2,
        thickness,
        Radius.circular(handleWidth / 2),
      ),
      Paint()..color = colors.handle,
    );

    // The dot that marks full.
    final stop = length - (bottom - top) / 2;
    if (!iconAtEnd && inactiveStart < stop - 6) {
      canvas.drawCircle(
        Offset(stop, thickness / 2),
        2,
        Paint()..color = colors.onInactive,
      );
    }

    if (icon case final icon?) {
      final room = iconSize + 16;
      final bool onActive;
      final double centre;
      var shown = true;
      if (iconAtEnd) {
        centre = length - room / 2 - 2;
        onActive = activeEnd >= centre + iconSize / 2;
        // The handle crosses the icon's place just short of full.
        shown = onActive || inactiveStart <= centre - iconSize / 2;
      } else {
        // The icon stays by the empty end and moves past the handle while
        // the lit part is too short to hold it.
        onActive = activeEnd >= room;
        centre = onActive ? room / 2 + 2 : inactiveStart + room / 2;
        shown = onActive || centre + iconSize / 2 < length - 14;
      }
      if (shown) {
        canvas
          ..save()
          ..translate(centre, thickness / 2);
        if (axis == Axis.vertical) canvas.rotate(1.5707963267948966);
        if (reversed && axis == Axis.horizontal) canvas.scale(-1, 1);
        final color = onActive ? colors.onActive : colors.onInactive;
        final text = pressed > 0.5 ? heldText : null;
        final glyph = TextPainter(
          text: TextSpan(
            text: text ?? String.fromCharCode(icon.codePoint),
            style: TextStyle(
              inherit: false,
              fontFamily: text == null ? icon.fontFamily : fontFamily,
              package: text == null ? icon.fontPackage : null,
              fontSize: text == null ? iconSize : iconSize * 0.64,
              fontWeight: text == null ? null : FontWeight.w600,
              fontVariations: text == null ? null : GoogleLook.rounded,
              height: 1,
              color: color,
            ),
          ),
          textDirection: textDirection,
        )..layout();
        glyph
          ..paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2))
          ..dispose();
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GoogleSliderPainter old) =>
      old.colors != colors ||
      old.axis != axis ||
      old.pressed != pressed ||
      old.icon != icon ||
      old.iconSize != iconSize ||
      old.trackInset != trackInset ||
      old.reversed != reversed ||
      old.iconAtEnd != iconAtEnd ||
      old.heldText != heldText ||
      old.fontFamily != fontFamily ||
      old.level() != level();
}

/// A level the user drags or taps, along either axis.
///
/// Without a [value], nothing reports the level: the slider shows empty and
/// dimmed, reads as unavailable and takes no input but a long press.
class GoogleSlider extends StatefulWidget {
  const GoogleSlider({
    super.key,
    required this.icon,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
    this.onChangeStart,
    this.onLongPress,
    this.iconSize = 22,
    this.axis = Axis.horizontal,
    this.valueText,
    this.iconAtEnd = false,
    this.showsLevelWhileHeld = false,
    this.trackInset = 4,
  });

  final IconData icon;
  final double? value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final VoidCallback? onChangeStart;
  final VoidCallback? onLongPress;
  final double iconSize;
  final Axis axis;

  /// What a level reads as to a screen reader; a percentage without it.
  final String Function(double value)? valueText;

  /// Places the icon by the full end, as quick settings do.
  final bool iconAtEnd;

  /// The level in percent takes the icon's place under a finger.
  final bool showsLevelWhileHeld;
  final double trackInset;

  @override
  State<GoogleSlider> createState() => _GoogleSliderState();
}

class _GoogleSliderState extends State<GoogleSlider>
    with TickerProviderStateMixin {
  static const double _step = 0.05;

  /// A drag starts after this much travel; the travel before it counts.
  static const double _touchSlop = 6;

  late final AnimationController _level = AnimationController(
    vsync: this,
    value: (widget.value ?? 0).clamp(0.0, 1.0).toDouble(),
  );
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
  );
  late double _target = _level.value;
  double _dragStart = 0;
  double _dragTravel = 0;
  bool _dragging = false;

  /// Read ahead: a held control may be let go while it is being removed.
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  bool get _horizontal => widget.axis == Axis.horizontal;

  bool _reversed(BuildContext context) =>
      _horizontal && Directionality.of(context) == TextDirection.rtl;

  @override
  void didUpdateWidget(covariant GoogleSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // While the finger holds the slider, the value coming back is its own.
    if (!_dragging) _glideTo(widget.value ?? 0);
  }

  @override
  void dispose() {
    _level.dispose();
    _press.dispose();
    super.dispose();
  }

  void _glideTo(double value) {
    final next = value.clamp(0.0, 1.0).toDouble();
    if ((next - _target).abs() < 0.0005) return;
    _target = next;
    if (MediaQuery.disableAnimationsOf(context)) {
      _level.value = next;
    } else {
      _level.animateTo(
        next,
        duration: Motion.scaled(const Duration(milliseconds: 220)),
        curve: Curves.easeOutCubic,
      );
    }
  }

  double _extent(Size size) => _horizontal ? size.width : size.height;

  void _hold(bool held) => springControllerTo(
    _press,
    held ? 1 : 0,
    GoogleSprings.fast,
    still: _still,
  );

  void _dragStarted(DragStartDetails _) {
    _dragging = true;
    _dragStart = _target;
    _dragTravel = 0;
    _hold(true);
    widget.onChangeStart?.call();
  }

  void _dragUpdated(DragUpdateDetails details, Size size) {
    _dragTravel += _horizontal
        ? (_reversed(context) ? -details.delta.dx : details.delta.dx)
        : -details.delta.dy;
    final extent = _extent(size);
    final next = (_dragStart + _dragTravel / (extent < 1 ? 1 : extent))
        .clamp(0.0, 1.0)
        .toDouble();
    _target = next;
    _level.value = next;
    widget.onChanged(next);
  }

  void _dragEnded() {
    if (!_dragging) return;
    _dragging = false;
    if (mounted) _hold(false);
    widget.onChangeEnd(_target);
  }

  void _set(double value) {
    widget.onChangeStart?.call();
    _glideTo(value);
    widget.onChanged(_target);
    widget.onChangeEnd(_target);
  }

  void _tapped(TapUpDetails details, Size size) {
    final extent = _extent(size);
    if (extent <= 0) return;
    final along = _horizontal
        ? details.localPosition.dx / extent
        : 1 - details.localPosition.dy / extent;
    _set(_reversed(context) ? 1 - along : along);
  }

  void _adjust(double delta) {
    final next = (_target + delta).clamp(0.0, 1.0).toDouble();
    if (next != _target) _set(next);
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _adjust(-event.scrollDelta.dy.sign * _step),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.value != null;
    final colors = GoogleSliderColors.of(context, enabled: available);
    final direction = Directionality.of(context);
    String read(double value) =>
        widget.valueText?.call(value) ??
        context.l10n.percentCompact((value * 100).round());
    final slider = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        void update(DragUpdateDetails details) => _dragUpdated(details, size);
        return Listener(
          onPointerSignal: _handlePointerSignal,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              gestureSettings: const DeviceGestureSettings(
                touchSlop: _touchSlop,
              ),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              // The handle answers the finger before it moves.
              onTapDown: (_) => _hold(true),
              onTapCancel: () {
                if (!_dragging) _hold(false);
              },
              onTapUp: (details) {
                _hold(false);
                _tapped(details, size);
              },
              onLongPress: widget.onLongPress,
              onHorizontalDragStart: _horizontal ? _dragStarted : null,
              onHorizontalDragUpdate: _horizontal ? update : null,
              onHorizontalDragEnd: _horizontal ? (_) => _dragEnded() : null,
              onHorizontalDragCancel: _horizontal ? _dragEnded : null,
              onVerticalDragStart: _horizontal ? null : _dragStarted,
              onVerticalDragUpdate: _horizontal ? null : update,
              onVerticalDragEnd: _horizontal ? null : (_) => _dragEnded(),
              onVerticalDragCancel: _horizontal ? null : _dragEnded,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: widget.showsLevelWhileHeld
                      ? Listenable.merge([_press, _level])
                      : _press,
                  builder: (context, _) => CustomPaint(
                    size: Size.infinite,
                    painter: GoogleSliderPainter(
                      level: () => _level.value,
                      repaint: _level,
                      colors: colors,
                      axis: widget.axis,
                      textDirection: direction,
                      pressed: _press.value,
                      icon: widget.icon,
                      iconSize: widget.iconSize,
                      reversed: _reversed(context),
                      iconAtEnd: widget.iconAtEnd,
                      trackInset: widget.trackInset,
                      fontFamily: GoogleLook.fontOf(context),
                      heldText: widget.showsLevelWhileHeld
                          ? '${(_level.value * 100).round()}%'
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!available) {
      final dimmed = IgnorePointer(child: slider);
      return Semantics(
        slider: true,
        enabled: false,
        value: context.l10n.commonUnavailable,
        child: widget.onLongPress == null
            ? dimmed
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: widget.onLongPress,
                child: dimmed,
              ),
      );
    }
    return Semantics(
      slider: true,
      value: read(_target),
      increasedValue: read((_target + _step).clamp(0.0, 1.0)),
      decreasedValue: read((_target - _step).clamp(0.0, 1.0)),
      onIncrease: () => _adjust(_step),
      onDecrease: () => _adjust(-_step),
      child: slider,
    );
  }
}
