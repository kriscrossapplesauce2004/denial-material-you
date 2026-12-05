import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glass_light_math.dart';

export 'glass_light_math.dart';

/// Shell-wide living specular & refraction light field (`ChangeNotifier`).
///
/// Driven by a passive [Listener] at the surface root (`GlassLightFieldHost`)
/// and a throttled `30 Hz` (`33 ms`) [Ticker] that **auto-sleeps (`0.0%` CPU)**
/// whenever no tracked [GlassBox] surface is mounted, when [enabled] is false,
/// or when reduced motion is active.
///
/// - Active pointer (`idle < 2.5 s`): computes exact `angle` and `intensity`
///   relative to each `GlassBox`'s global center.
/// - Ambient idle (`idle >= 2.5 s` or touch lifted): drifts smoothly at
///   `14 deg/s` (`0.244 rad/s`) with intensity springing to `0.55`.
class GlassLightField extends ChangeNotifier {
  GlassLightField({
    required TickerProvider vsync,
    bool enabled = true,
    bool reduceMotion = false,
  }) {
    _enabled = enabled;
    _reduceMotion = reduceMotion;
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  final GlassLightModel _model = GlassLightModel();

  late bool _enabled;
  late bool _reduceMotion;
  int _activeSurfaces = 0;
  Duration? _lastTick;
  Duration? _lastNotify;
  bool _disposed = false;

  bool get enabled => _enabled;
  bool get reduceMotion => _reduceMotion;

  /// True while the `30 Hz` ticker is actively running.
  bool get isTicking => _ticker.isActive;

  /// Number of currently mounted, rim-tracked glass surfaces.
  int get activeSurfaceCount => _activeSurfaces;

  void updateConfig({bool? enabled, bool? reduceMotion}) {
    final nextEnabled = enabled ?? _enabled;
    final nextReduce = reduceMotion ?? _reduceMotion;
    if (nextEnabled == _enabled && nextReduce == _reduceMotion) return;
    _enabled = nextEnabled;
    _reduceMotion = nextReduce;
    _syncTicker();
    notifyListeners();
  }

  /// Registers a visible, rim-tracked `GlassBox`. Starts the `30 Hz` ticker if
  /// enabled and not reduced-motion.
  void registerSurface() {
    _activeSurfaces++;
    _syncTicker();
  }

  /// Unregisters a `GlassBox`. Automatically stops the ticker when the last
  /// surface closes (`0.0%` idle CPU).
  void unregisterSurface() {
    if (_activeSurfaces > 0) _activeSurfaces--;
    _syncTicker();
  }

  /// Feeds a passive pointer event from the surface root.
  void onPointerMove(Offset globalPosition) {
    if (!_enabled || _disposed) return;
    _model.recordPointer(globalPosition.dx, globalPosition.dy);
    if (_activeSurfaces > 0 && !_reduceMotion) {
      notifyListeners();
    }
  }

  /// Clears pointer tracking when a touch finger lifts or pointer exits.
  void onPointerExit() {
    if (_disposed) return;
    _model.clearPointer();
  }

  /// Samples `(angle, intensity)` for a surface whose global center is [center].
  GlassLightSample sampleForCenter(Offset? center) {
    if (!_enabled || _reduceMotion || center == null) {
      return GlassLightSample.fallback;
    }
    return _model.sampleAt(center.dx, center.dy);
  }

  void _syncTicker() {
    if (_disposed) return;
    final shouldRun = _enabled && !_reduceMotion && _activeSurfaces > 0;
    if (shouldRun && !_ticker.isActive) {
      _lastTick = null;
      _lastNotify = null;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastTick = null;
      _lastNotify = null;
    }
  }

  void _onTick(Duration elapsed) {
    if (_disposed) return;
    final prev = _lastTick;
    _lastTick = elapsed;
    final dt = prev == null
        ? 1.0 / 30.0
        : ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _model.step(dt);

    // Throttle repaints to 30 Hz (33.3 ms) to stay well under frame budget.
    final lastNotify = _lastNotify;
    if (lastNotify == null || elapsed - lastNotify >= glassLightFrameInterval) {
      _lastNotify = elapsed;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}

/// Publishes a [GlassLightField] to descendant [GlassBox] surfaces.
class GlassLightScope extends InheritedWidget {
  const GlassLightScope({required this.field, required super.child, super.key});

  final GlassLightField field;

  static GlassLightField? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassLightScope>()?.field;

  @override
  bool updateShouldNotify(GlassLightScope oldWidget) =>
      !identical(oldWidget.field, field);
}

/// Surface-root host that owns one [GlassLightField] and feeds it from a
/// passive `Listener(behavior: HitTestBehavior.translucent)`.
class GlassLightFieldHost extends StatefulWidget {
  const GlassLightFieldHost({
    required this.child,
    this.enabled = true,
    super.key,
  });

  final bool enabled;
  final Widget child;

  @override
  State<GlassLightFieldHost> createState() => _GlassLightFieldHostState();
}

class _GlassLightFieldHostState extends State<GlassLightFieldHost>
    with SingleTickerProviderStateMixin {
  late final GlassLightField _field = GlassLightField(
    vsync: this,
    enabled: widget.enabled,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _field.updateConfig(
      enabled: widget.enabled,
      reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
    );
  }

  @override
  void didUpdateWidget(covariant GlassLightFieldHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _field.updateConfig(enabled: widget.enabled);
    }
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlassLightScope(
      field: _field,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerHover: (e) => _field.onPointerMove(e.position),
        onPointerMove: (e) => _field.onPointerMove(e.position),
        onPointerDown: (e) => _field.onPointerMove(e.position),
        onPointerUp: (e) {
          if (e.kind == PointerDeviceKind.touch) {
            _field.onPointerExit();
          }
        },
        onPointerCancel: (e) {
          if (e.kind == PointerDeviceKind.touch) {
            _field.onPointerExit();
          }
        },
        child: widget.child,
      ),
    );
  }
}
