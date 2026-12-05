import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'liquid_physics.dart';
import 'theme_reveal_math.dart';

export 'theme_reveal_math.dart';

/// Controller driving [ThemeRevealOverlay] on `ShellSurfaceLayer.aboveWindows`.
///
/// Owns a single [Ticker] that runs ONLY while a reveal wavefront is actively
/// expanding and sleeps (`0.0%` CPU) at rest.
class ThemeRevealController extends ChangeNotifier {
  ThemeRevealController();

  final ThemeRevealWavefront _wavefront = ThemeRevealWavefront();
  Ticker? _ticker;
  Duration? _lastElapsed;
  Color? _accentColor;
  bool _disposed = false;

  bool get active => _wavefront.active;
  bool get isTicking => _ticker?.isActive ?? false;
  Offset get origin => Offset(_wavefront.originX, _wavefront.originY);
  double get progress => _wavefront.progress;
  Color? get accentColor => _accentColor;

  void _attach(TickerProvider vsync) {
    _ticker?.dispose();
    _ticker = vsync.createTicker(_onTick);
    if (_wavefront.active && !_ticker!.isActive) {
      _lastElapsed = null;
      _ticker!.start();
    }
  }

  void _detach() {
    _ticker?.dispose();
    _ticker = null;
    _lastElapsed = null;
  }

  /// Launches an expanding `16 px` chromatic-dispersed refractive wavefront
  /// from [origin] across the monitor on `LiquidSprings.slide` (`k=520, ζ=0.74`).
  ///
  /// Under [reduceMotion], settles immediately without starting any ticker.
  void trigger(Offset origin, {Color? accentColor, bool reduceMotion = false}) {
    if (_disposed) return;
    _accentColor = accentColor;
    _wavefront.trigger(
      originX: origin.dx,
      originY: origin.dy,
      reduceMotion: reduceMotion,
    );
    if (reduceMotion) {
      _ticker?.stop();
      _lastElapsed = null;
      notifyListeners();
      return;
    }
    _lastElapsed = null;
    if (_ticker != null && !_ticker!.isActive) {
      _ticker!.start();
    }
    notifyListeners();
  }

  void _onTick(Duration elapsed) {
    if (_disposed) return;
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = prev == null
        ? 1.0 / 120.0
        : ((elapsed - prev).inMicroseconds / 1e6).clamp(
            0.0,
            LiquidSpring.maxFrameDt,
          );
    final rested = _wavefront.step(dt);
    if (rested) {
      _ticker?.stop();
      _lastElapsed = null;
    }
    notifyListeners();
  }

  double radiusFor(Size size) =>
      _wavefront.radiusFor(width: size.width, height: size.height);

  double ringStrength() => _wavefront.ringStrength();

  @override
  void dispose() {
    _disposed = true;
    _detach();
    super.dispose();
  }
}

/// Standalone circular refractive theme & wallpaper reveal overlay ready for
/// `ShellSurfaceLayer.aboveWindows`.
///
/// Always non-interactive (`IgnorePointer`), paints directly via
/// [CustomPaint] with `repaint: controller` (zero widget rebuilds per frame,
/// zero `Opacity` saveLayers, `0.0%` CPU when idle).
class ThemeRevealOverlay extends StatefulWidget {
  const ThemeRevealOverlay({
    required this.controller,
    this.wavefrontWidth = themeRevealWavefrontWidth,
    super.key,
  });

  final ThemeRevealController controller;
  final double wavefrontWidth;

  @override
  State<ThemeRevealOverlay> createState() => _ThemeRevealOverlayState();
}

class _ThemeRevealOverlayState extends State<ThemeRevealOverlay>
    with SingleTickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);
  }

  @override
  void didUpdateWidget(covariant ThemeRevealOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller._detach();
      widget.controller._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller._detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ThemeRevealPainter(
            controller: widget.controller,
            fallbackAccent: scheme.primary,
            wavefrontWidth: widget.wavefrontWidth,
            dark: dark,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ThemeRevealPainter extends CustomPainter {
  _ThemeRevealPainter({
    required this.controller,
    required this.fallbackAccent,
    required this.wavefrontWidth,
    required this.dark,
  }) : super(repaint: controller);

  final ThemeRevealController controller;
  final Color fallbackAccent;
  final double wavefrontWidth;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (!controller.active || size.isEmpty) return;
    final strength = controller.ringStrength();
    if (strength <= 0.002) return;

    final origin = controller.origin;
    final radius = controller.radiusFor(size);
    if (radius <= 0.5) return;

    final accent = controller.accentColor ?? fallbackAccent;
    final w = wavefrontWidth;

    // 1. Chromatic dispersion fringes (cool outer halo + warm inner caustics).
    final outerRadius = radius + w * 0.28;
    final innerRadius = math.max(0.0, radius - w * 0.28);

    canvas.drawCircle(
      origin,
      outerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.45
        ..color = Color.lerp(
          accent,
          const Color(0xFF70D6FF),
          0.45,
        )!.withValues(alpha: (0.28 * strength).clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    if (innerRadius > 0.5) {
      canvas.drawCircle(
        origin,
        innerRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.40
          ..color = Color.lerp(
            accent,
            const Color(0xFFFF9E7D),
            0.35,
          )!.withValues(alpha: (0.22 * strength).clamp(0.0, 1.0))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }

    // 2. Main 16 px refractive glass wavefront band.
    canvas.drawCircle(
      origin,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = accent.withValues(
          alpha: ((dark ? 0.22 : 0.18) * strength).clamp(0.0, 1.0),
        ),
    );

    // 3. Crisp specular glass crest along the leading edge.
    canvas.drawCircle(
      origin,
      radius + w * 0.12,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(
          alpha: ((dark ? 0.65 : 0.80) * strength).clamp(0.0, 1.0),
        ),
    );
  }

  @override
  bool shouldRepaint(_ThemeRevealPainter old) =>
      !identical(old.controller, controller) ||
      old.fallbackAccent != fallbackAccent ||
      old.wavefrontWidth != wavefrontWidth ||
      old.dark != dark;
}
