import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Lets a card leave a list: it slides out and fades, then its room closes.
class ExitSlide extends StatefulWidget {
  const ExitSlide({
    required this.leaving,
    required this.onGone,
    required this.child,
    this.delay = Duration.zero,
    this.keepRoom = false,
    super.key,
  });

  final bool leaving;

  /// Called once, when nothing is left to see.
  final VoidCallback onGone;

  /// How long to wait before going, for cards that go one after another.
  final Duration delay;

  /// Leaves the gap open, for when the whole list goes.
  final bool keepRoom;
  final Widget child;

  @override
  State<ExitSlide> createState() => _ExitSlideState();
}

class _ExitSlideState extends State<ExitSlide>
    with SingleTickerProviderStateMixin {
  /// 0 to 1 slides out, 1 to 2 closes the gap.
  late final AnimationController _out = AnimationController.unbounded(
    vsync: this,
  );
  Timer? _wait;

  static final _spring = LiquidSprings.of(520, 1);

  void _go() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _out.value = 2;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onGone();
      });
      return;
    }
    if (widget.delay == Duration.zero) {
      unawaited(_slide());
      return;
    }
    _wait = Timer(widget.delay, _slide);
  }

  Future<void> _slide() async {
    const close = Tolerance(distance: 0.02, velocity: 0.2);
    await springTo(
      _out,
      1,
      spring: _spring,
      tolerance: close,
      telemetryLabel: 'material_you_exit_slide',
    ).orCancel.catchError((_) {});
    if (!mounted || !widget.leaving) return;
    if (!widget.keepRoom) {
      await springTo(
        _out,
        2,
        spring: _spring,
        tolerance: close,
        telemetryLabel: 'material_you_exit_close',
      ).orCancel.catchError((_) {});
    }
    if (mounted && widget.leaving) widget.onGone();
  }

  @override
  void initState() {
    super.initState();
    if (widget.leaving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _go();
      });
    }
  }

  @override
  void didUpdateWidget(ExitSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leaving == widget.leaving) return;
    _wait?.cancel();
    if (widget.leaving) {
      _go();
    } else {
      _out
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _out,
    child: widget.child,
    builder: (context, child) {
      final t = _out.value.clamp(0.0, 1.0);
      return ClipRect(
        clipper: const _VerticalClip(),
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: math.max(0, 1 - (_out.value - 1).clamp(0.0, 1.0)),
          child: IgnorePointer(
            ignoring: widget.leaving,
            child: Opacity(
              opacity: 1 - t,
              child: FractionalTranslation(
                translation: Offset(0.55 * t, 0),
                child: child,
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Clips above and below only: the card leaves over the side.
class _VerticalClip extends CustomClipper<Rect> {
  const _VerticalClip();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, 0, 2 * size.width, size.height);

  @override
  bool shouldReclip(_VerticalClip oldClipper) => false;
}
