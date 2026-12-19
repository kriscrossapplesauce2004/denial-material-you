import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/material.dart';

import '../widgets/motion.dart';
import 'shelf_motion_math.dart';

export 'shelf_motion_math.dart';

/// Builds a Flutter [SpringDescription] matching the chosen taskbar motion
/// preset (`fluid`, `snappy`, `bouncy`, `reduced`).
SpringDescription shelfMotionSpring(String preset) {
  final params = shelfSpringParams(preset);
  return LiquidSprings.of(params.stiffness, params.dampingRatio);
}

/// Shared pointer-X tracker for zero-rebuild macOS/Liquid wave magnification
/// across the taskbar app strip, plus a global animation preview trigger.
final class ShelfWaveController extends ChangeNotifier {
  double? _globalPointerX;
  int _previewNonce = 0;

  double? get globalPointerX => _globalPointerX;
  int get previewNonce => _previewNonce;

  void updatePointer(double? globalX) {
    if (_globalPointerX == globalX) return;
    _globalPointerX = globalX;
    notifyListeners();
  }

  void clearPointer() => updatePointer(null);

  /// Fires a live demonstration of the current launch animation across icons.
  void triggerPreview() {
    _previewNonce++;
    notifyListeners();
  }
}

/// Provides a [ShelfWaveController] to all taskbar icons in a shelf instance.
class ShelfWaveScope extends InheritedWidget {
  const ShelfWaveScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final ShelfWaveController controller;

  static ShelfWaveController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShelfWaveScope>()?.controller;

  @override
  bool updateShouldNotify(ShelfWaveScope oldWidget) =>
      !identical(oldWidget.controller, controller);
}

/// Smooth spring pop-in when a new app icon mounts onto the taskbar.
class ShelfEntrance extends StatelessWidget {
  const ShelfEntrance({
    required this.motionPreset,
    required this.child,
    this.animate = true,
    super.key,
  });

  final String motionPreset;
  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!animate ||
        motionPreset == 'reduced' ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      return child;
    }
    return SpringValue(
      from: 0.0,
      value: 1.0,
      spring: shelfMotionSpring(motionPreset),
      builder: (context, t, inner) {
        final scale = (0.45 + 0.55 * t).clamp(0.35, 1.18);
        final lift = (1.0 - t) * 10.0;
        return Transform.translate(
          offset: Offset(0, lift),
          child: Transform.scale(scale: scale, child: inner),
        );
      },
      child: child,
    );
  }
}

/// Spring-driven hover, wave magnification, 3D tilt, radial accent bloom,
/// launch bounce/wiggle/pulse, and attention choreography for a taskbar icon.
class ShelfIconMotion extends StatefulWidget {
  const ShelfIconMotion({
    required this.hoverEffect,
    required this.launchAnimation,
    required this.motionPreset,
    required this.slotWidth,
    required this.hovered,
    required this.child,
    this.active = false,
    this.needsAttention = false,
    this.launchTrigger = 0,
    this.previewStaggerIndex = 0,
    super.key,
  });

  final String hoverEffect;
  final String launchAnimation;
  final String motionPreset;
  final double slotWidth;
  final bool hovered;
  final bool active;
  final bool needsAttention;
  final int launchTrigger;
  final int previewStaggerIndex;
  final Widget child;

  @override
  State<ShelfIconMotion> createState() => _ShelfIconMotionState();
}

class _ShelfIconMotionState extends State<ShelfIconMotion>
    with TickerProviderStateMixin {
  late final AnimationController _hoverSpring = AnimationController.unbounded(
    vsync: this,
    value: 0.0,
  );
  late final AnimationController _launchController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  ShelfWaveController? _wave;
  int _lastPreviewNonce = 0;
  Timer? _attentionTimer;
  Timer? _staggerTimer;
  Offset _localTilt = Offset.zero;
  double _smoothWaveScale = 1.0;
  double _smoothWaveLift = 0.0;
  double _smoothWaveSpread = 0.0;
  double _smoothWaveProximity = 0.0;

  bool get _reduce =>
      widget.motionPreset == 'reduced' ||
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextWave = ShelfWaveScope.maybeOf(context);
    if (!identical(_wave, nextWave)) {
      _wave?.removeListener(_onWaveChanged);
      _wave = nextWave;
      _lastPreviewNonce = nextWave?.previewNonce ?? 0;
      _wave?.addListener(_onWaveChanged);
    }
  }

  @override
  void initState() {
    super.initState();
    _syncAttentionTimer();
  }

  @override
  void didUpdateWidget(ShelfIconMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hovered != widget.hovered ||
        oldWidget.hoverEffect != widget.hoverEffect ||
        oldWidget.motionPreset != widget.motionPreset) {
      _driveHoverSpring(widget.hovered ? 1.0 : 0.0);
      if (!widget.hovered) {
        _localTilt = Offset.zero;
      }
    }
    if (oldWidget.launchTrigger != widget.launchTrigger &&
        widget.launchTrigger > 0) {
      _playLaunch();
    }
    if (oldWidget.needsAttention != widget.needsAttention ||
        oldWidget.launchAnimation != widget.launchAnimation) {
      _syncAttentionTimer();
    }
  }

  @override
  void dispose() {
    _wave?.removeListener(_onWaveChanged);
    _attentionTimer?.cancel();
    _staggerTimer?.cancel();
    _hoverSpring.dispose();
    _launchController.dispose();
    super.dispose();
  }

  void _driveHoverSpring(double target) {
    if (_reduce || widget.hoverEffect == 'none') {
      _hoverSpring.value = target;
      return;
    }
    springTo(
      _hoverSpring,
      target,
      velocity: _hoverSpring.velocity,
      spring: shelfMotionSpring(widget.motionPreset),
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: 'shelf_icon_hover',
    );
  }

  void _syncAttentionTimer() {
    _attentionTimer?.cancel();
    if (!widget.needsAttention || widget.launchAnimation == 'none') return;
    _playLaunch();
    _attentionTimer = Timer.periodic(
      const Duration(milliseconds: 2800),
      (_) {
        if (mounted && widget.needsAttention) _playLaunch();
      },
    );
  }

  void _playLaunch() {
    if (widget.launchAnimation == 'none' || _reduce) return;
    final scale = shelfSpringParams(widget.motionPreset).durationScale;
    final baseMs = switch (widget.launchAnimation) {
      'pulse' => 720,
      'wiggle' => 620,
      _ => 780,
    };
    _launchController.duration = Duration(
      milliseconds: (baseMs * scale).round().clamp(260, 1200),
    );
    unawaited(_launchController.forward(from: 0.0));
  }

  void _onWaveChanged() {
    if (!mounted) return;
    final wave = _wave;
    if (wave == null) return;

    if (wave.previewNonce != _lastPreviewNonce) {
      _lastPreviewNonce = wave.previewNonce;
      _staggerTimer?.cancel();
      final delay = Duration(
        milliseconds: (widget.previewStaggerIndex * 55).clamp(0, 440),
      );
      if (delay == Duration.zero) {
        _playLaunch();
      } else {
        _staggerTimer = Timer(delay, () {
          if (mounted) _playLaunch();
        });
      }
    }

    if (widget.hoverEffect != 'magnify') return;
    final sample = _sampleWave(wave.globalPointerX);
    if ((sample.scale - _smoothWaveScale).abs() > 0.001 ||
        (sample.liftY - _smoothWaveLift).abs() > 0.05 ||
        (sample.spreadX - _smoothWaveSpread).abs() > 0.05) {
      setState(() {
        _smoothWaveScale = sample.scale;
        _smoothWaveLift = sample.liftY;
        _smoothWaveSpread = sample.spreadX;
        _smoothWaveProximity = sample.proximity;
      });
    }
  }

  WaveMagnifySample _sampleWave(double? pointerX) {
    if (pointerX == null) return WaveMagnifySample.rest;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) {
      return WaveMagnifySample.rest;
    }
    final centerGlobal = box.localToGlobal(box.size.center(Offset.zero));
    return computeWaveMagnification(
      pointerX: pointerX,
      itemCenterX: centerGlobal.dx,
      slotWidth: widget.slotWidth,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final listenable = Listenable.merge([_hoverSpring, _launchController]);
    final effect = widget.hoverEffect;

    Widget body = AnimatedBuilder(
      animation: listenable,
      child: widget.child,
      builder: (context, child) {
        final h = effect == 'none' ? 0.0 : _hoverSpring.value.clamp(0.0, 1.35);
        final lt = _launchController.isAnimating ? _launchController.value : 0.0;

        var scaleX = 1.0;
        var scaleY = 1.0;
        var dx = 0.0;
        var dy = 0.0;
        var rotZ = 0.0;
        var glowAlpha = 0.0;

        switch (effect) {
          case 'magnify':
            if (_reduce) {
              scaleX = scaleY = 1.0 + 0.10 * h;
            } else {
              scaleX = scaleY = _smoothWaveScale;
              dy += _smoothWaveLift;
              dx += _smoothWaveSpread;
              glowAlpha = _smoothWaveProximity * 0.34;
            }
          case 'lift':
            scaleX = scaleY = 1.0 + 0.11 * h;
            dy -= 7.5 * h;
            glowAlpha = h * 0.28;
          case 'glow':
            scaleX = scaleY = 1.0 + 0.06 * h;
            glowAlpha = (h * 0.56).clamp(0.0, 0.72);
          case 'tilt':
            scaleX = scaleY = 1.0 + 0.09 * h;
            dy -= 3.0 * h;
            glowAlpha = h * 0.22;
          case 'scale':
            scaleX = scaleY = 1.0 + 0.07 * h;
          case 'none':
          default:
            break;
        }

        // Launch & attention motion layered cleanly atop hover motion.
        if (lt > 0.0) {
          switch (widget.launchAnimation) {
            case 'bounce':
              final bounce = computeLaunchBounce(lt);
              dy += bounce.offsetY;
              scaleX *= bounce.scaleX;
              scaleY *= bounce.scaleY;
            case 'wiggle':
              rotZ += computeLaunchWiggle(lt);
              dy -= math.sin(lt * math.pi) * 4.5;
            case 'pulse':
              final pop = math.sin(math.min(1.0, lt * 2.5) * math.pi) * 0.08;
              scaleX *= 1.0 + pop;
              scaleY *= 1.0 + pop;
            default:
              break;
          }
        }

        final matrix = Matrix4.identity()
          ..translateByDouble(dx, dy, 0.0, 1.0);

        if (effect == 'tilt' && h > 0.01 && !_reduce) {
          matrix
            ..setEntry(3, 2, 0.0022)
            ..rotateY(_localTilt.dx * 0.34 * h)
            ..rotateX(-_localTilt.dy * 0.34 * h);
        }

        if (rotZ != 0.0) {
          matrix.rotateZ(rotZ);
        }
        matrix.scaleByDouble(
          scaleX.clamp(0.7, 1.55),
          scaleY.clamp(0.7, 1.55),
          1.0,
          1.0,
        );

        final showPulse =
            lt > 0.0 && widget.launchAnimation == 'pulse' && !_reduce;
        final showGlow = glowAlpha > 0.01;

        Widget transformed = Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: child,
        );

        if (!showGlow && !showPulse) return transformed;

        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (showGlow)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AccentBloomPainter(
                      color: widget.active ? scheme.primary : scheme.tertiary,
                      alpha: glowAlpha,
                    ),
                  ),
                ),
              ),
            if (showPulse)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _LaunchPulsePainter(
                      progress: lt,
                      color: widget.needsAttention
                          ? scheme.error
                          : scheme.primary,
                    ),
                  ),
                ),
              ),
            transformed,
          ],
        );
      },
    );

    if (effect == 'tilt') {
      body = MouseRegion(
        opaque: false,
        onHover: (event) {
          final box = context.findRenderObject();
          if (box is! RenderBox || !box.hasSize) return;
          final nx =
              ((event.localPosition.dx / box.size.width) * 2.0 - 1.0).clamp(
                -1.0,
                1.0,
              );
          final ny =
              ((event.localPosition.dy / box.size.height) * 2.0 - 1.0).clamp(
                -1.0,
                1.0,
              );
          if ((nx - _localTilt.dx).abs() > 0.04 ||
              (ny - _localTilt.dy).abs() > 0.04) {
            setState(() => _localTilt = Offset(nx, ny));
          }
        },
        onExit: (_) {
          if (_localTilt != Offset.zero) {
            setState(() => _localTilt = Offset.zero);
          }
        },
        child: body,
      );
    }

    return body;
  }
}

class _AccentBloomPainter extends CustomPainter {
  const _AccentBloomPainter({required this.color, required this.alpha});

  final Color color;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.max(size.width, size.height) * 0.72;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha.clamp(0.0, 0.85)),
          color.withValues(alpha: (alpha * 0.32).clamp(0.0, 0.5)),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_AccentBloomPainter old) =>
      old.color != color || (old.alpha - alpha).abs() > 0.01;
}

class _LaunchPulsePainter extends CustomPainter {
  const _LaunchPulsePainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final baseRadius = math.min(size.width, size.height) * 0.44;
    for (final delay in const [0.0, 0.28]) {
      final ring = computePulseRing(progress, delay: delay);
      if (ring.opacity <= 0.01) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ring.strokeWidth
        ..color = color.withValues(alpha: ring.opacity);
      canvas.drawCircle(center, baseRadius * ring.scale, paint);
    }
  }

  @override
  bool shouldRepaint(_LaunchPulsePainter old) =>
      old.progress != progress || old.color != color;
}

/// Smoothly hides and reveals the taskbar when `auto` or `intellihide` is
/// active, leaving a subtle edge-trigger sensor at the bottom of the screen.
class ShelfAutoHideShell extends StatefulWidget {
  const ShelfAutoHideShell({
    required this.mode,
    required this.intellihideTriggered,
    required this.forceVisible,
    required this.motionPreset,
    required this.height,
    required this.child,
    super.key,
  });

  final String mode;
  final bool intellihideTriggered;
  final bool forceVisible;
  final String motionPreset;
  final double height;
  final Widget child;

  @override
  State<ShelfAutoHideShell> createState() => _ShelfAutoHideShellState();
}

class _ShelfAutoHideShellState extends State<ShelfAutoHideShell> {
  bool _hovered = false;
  bool _revealHeld = false;
  Timer? _hideTimer;

  bool get _autoHideActive =>
      widget.mode == 'auto' ||
      (widget.mode == 'intellihide' && widget.intellihideTriggered);

  bool get _hidden =>
      _autoHideActive && !_hovered && !_revealHeld && !widget.forceVisible;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _enter() {
    _hideTimer?.cancel();
    if (!_hovered || !_revealHeld) {
      setState(() {
        _hovered = true;
        _revealHeld = true;
      });
    }
  }

  void _exit() {
    if (_hovered) setState(() => _hovered = false);
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 520), () {
      if (mounted && !_hovered) {
        setState(() => _revealHeld = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hidden = _hidden;

    return MouseRegion(
      opaque: false,
      onEnter: (_) => _enter(),
      onExit: (_) => _exit(),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          SpringValue(
            value: hidden ? 1.0 : 0.0,
            spring: shelfMotionSpring(widget.motionPreset),
            builder: (context, hideFactor, content) {
              final clamped = hideFactor.clamp(0.0, 1.15);
              return IgnorePointer(
                ignoring: clamped > 0.72,
                child: Transform.translate(
                  offset: Offset(0, clamped * (widget.height + 10)),
                  child: content,
                ),
              );
            },
            child: widget.child,
          ),
          if (hidden)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 8,
              child: MouseRegion(
                opaque: false,
                onEnter: (_) => _enter(),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: 96,
                    height: 3,
                    margin: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
