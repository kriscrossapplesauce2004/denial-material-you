import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// The expressive wavy progress line: a wave up to the playhead, a gap, then
/// a flat track. Flutter has no wavy indicator, so it is painted here, in
/// the scheme's roles. The wave flows while [moving] and lies flat when
/// paused, easing between the two.
class WavyProgress extends StatefulWidget {
  const WavyProgress({
    required this.value,
    this.moving = true,
    this.height = 10,
    this.amplitude = 2.5,
    this.wavelength = 20,
    this.stroke = 3,
    super.key,
  });

  /// 0 to 1.
  final double value;
  final bool moving;
  final double height;
  final double amplitude;
  final double wavelength;
  final double stroke;

  @override
  State<WavyProgress> createState() => _WavyProgressState();
}

class _WavyProgressState extends State<WavyProgress>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _phase = ValueNotifier<(double, double)>((0, 0));
  Duration _last = Duration.zero;
  double _amp = 0;

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 1 / 30);
    _last = now;
    final (phase, _) = _phase.value;
    final target = widget.moving ? 1.0 : 0.0;
    // A critically damped settle towards flat or waving.
    _amp += (target - _amp) * (1 - math.exp(-dt * 10));
    final flowing = widget.moving ? phase + dt * 1.2 : phase;
    _phase.value = (flowing % 1, _amp);
    if (!widget.moving && _amp < 0.01) {
      _phase.value = (_phase.value.$1, 0);
      _ticker.stop();
    }
  }

  void _sync() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _ticker.stop();
      _amp = widget.moving ? 1 : 0;
      _phase.value = (0, _amp);
      return;
    }
    if (!_ticker.isActive && (widget.moving || _amp > 0.01)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WavyProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      value: '${(widget.value.clamp(0.0, 1.0) * 100).round()}%',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _WavyPainter(
            listenable: _phase,
            value: widget.value.clamp(0.0, 1.0),
            active: scheme.primary,
            track: scheme.secondaryContainer,
            amplitude: widget.amplitude,
            wavelength: widget.wavelength,
            stroke: widget.stroke,
          ),
        ),
      ),
    );
  }
}

class _WavyPainter extends CustomPainter {
  _WavyPainter({
    required this.listenable,
    required this.value,
    required this.active,
    required this.track,
    required this.amplitude,
    required this.wavelength,
    required this.stroke,
  }) : super(repaint: listenable);

  final ValueNotifier<(double, double)> listenable;
  final double value;
  final Color active;
  final Color track;
  final double amplitude;
  final double wavelength;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final (phase, amp) = listenable.value;
    final mid = size.height / 2;
    final head = size.width * value;
    final gap = stroke * 1.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    if (head + gap < size.width - stroke / 2) {
      canvas.drawLine(
        Offset(math.max(head + gap, stroke / 2), mid),
        Offset(size.width - stroke / 2, mid),
        paint..color = track,
      );
    }
    if (head > stroke / 2) {
      final wave = Path()..moveTo(stroke / 2, mid);
      final a = amplitude * amp;
      for (var x = stroke / 2; x <= head; x += 1) {
        final y = mid + a * math.sin((x / wavelength - phase) * 2 * math.pi);
        wave.lineTo(x, y);
      }
      canvas.drawPath(wave, paint..color = active);
    }
  }

  @override
  bool shouldRepaint(_WavyPainter old) =>
      old.value != value ||
      old.active != active ||
      old.track != track ||
      old.amplitude != amplitude;
}
