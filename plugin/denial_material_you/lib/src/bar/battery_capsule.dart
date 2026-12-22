import 'package:flutter/material.dart';

/// The status bar battery as a retail Googlebook draws it: one flat rounded
/// body with a hard-edged charge level, the number in a single ink and a
/// small detached terminal. Charging turns the body green and lays a bolt
/// over the end where the terminal was. No outline and no shadows.
class BatteryCapsule extends StatelessWidget {
  const BatteryCapsule({
    required this.capacity,
    required this.charging,
    this.touch = false,
    this.open = false,
    this.openInk = const Color(0xFF001D35),
    super.key,
  });

  final int capacity;
  final bool charging;
  final bool touch;

  /// The status chip is selected: the battery is drawn in the chip's [openInk]
  /// with digits that stand out from it.
  final bool open;
  final Color openInk;

  /// Below this the discharging battery turns red.
  static const int lowThreshold = 15;

  static const Color chargingFill = Color(0xFF1FCB4A);
  static const Color chargingInk = Color(0xFF00390F);
  static const Color lowFill = Color(0xFFE5392F);

  bool get low => !charging && capacity < lowThreshold;

  @override
  Widget build(BuildContext context) {
    final percent = capacity.clamp(0, 100);
    final base = open ? openInk : Colors.white;
    final fill = charging
        ? chargingFill
        : low
        ? lowFill
        : base;
    // The level's empty part is behind digits too, so a low or green battery
    // keeps enough of its colour there to carry them.
    final track = charging || low
        ? Color.lerp(fill, Colors.black, 0.38)!
        : base.withValues(alpha: 0.55);
    final inkIsLight = base.computeLuminance() > 0.5;
    final ink = low || (!inkIsLight && !charging)
        ? Colors.white
        : charging
        ? (percent < 50 ? Colors.white : chargingInk)
        : const Color(0xFF202124);

    final height = touch ? 15.0 : 13.0;
    final width = touch ? 27.0 : 23.5;
    final tail = touch ? 6.0 : 5.0;

    return SizedBox(
      width: width + tail,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: width,
            height: height,
            child: CustomPaint(
              painter: _BodyPainter(
                level: percent / 100,
                fill: fill,
                track: track,
                radius: touch ? 4.6 : 4.0,
              ),
              child: Center(
                child: Text(
                  '$percent',
                  textScaler: TextScaler.noScaling,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: TextStyle(
                    fontSize: touch ? 12.0 : 10.5,
                    height: 1.0,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w600,
                    fontVariations: const [FontVariation('wght', 640)],
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: ink,
                  ),
                ),
              ),
            ),
          ),
          if (charging)
            Positioned(
              left: width - (touch ? 3.5 : 3.0),
              top: -1,
              width: tail + (touch ? 3.5 : 3.0),
              height: height + 2,
              child: CustomPaint(painter: _BoltPainter(color: base)),
            )
          else
            Positioned(
              left: width + 1.2,
              top: height * 0.29,
              width: 1.4,
              height: height * 0.42,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: percent >= 100 ? base : base.withValues(alpha: 0.55),
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(1.4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter({
    required this.level,
    required this.fill,
    required this.track,
    required this.radius,
  });

  final double level;
  final Color fill;
  final Color track;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas
      ..save()
      ..clipRRect(body)
      ..drawRect(Offset.zero & size, Paint()..color = track)
      ..drawRect(
        Rect.fromLTWH(0, 0, size.width * level, size.height),
        Paint()
          ..color = fill
          ..blendMode = BlendMode.src,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.level != level ||
      old.fill != fill ||
      old.track != track ||
      old.radius != radius;
}

class _BoltPainter extends CustomPainter {
  const _BoltPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double x, double y) => Offset(x * size.width, y * size.height);
    final path = Path()
      ..addPolygon([
        at(0.72, 0.08),
        at(0.02, 0.58),
        at(0.42, 0.58),
        at(0.28, 0.92),
        at(0.98, 0.42),
        at(0.58, 0.42),
      ], true);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BoltPainter old) => old.color != color;
}
