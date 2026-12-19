/// Built-in Google / Android adaptive vector icon pack for Denial Material You.
///
/// Renders crisp, resolution-independent Googlebook OS / Pixel adaptive icons
/// inside `AppIconDisc` across the launcher, dock, notifications, and window
/// captions — replacing generic Linux/KDE/GNOME utility icons while preserving
/// distinctive third-party brand marks (Chrome, Discord, Steam, Spotify, etc.).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'google_icon_pack_math.dart';

export 'google_icon_pack_math.dart';

/// Standard Google 4-color brand palette + Material You Android tones.
abstract final class _G {
  static const blue = Color(0xFF4285F4);
  static const blueDeep = Color(0xFF1A73E8);
  static const blueSoft = Color(0xFFE8F0FE);
  static const blueMid = Color(0xFF8AB4F8);
  static const red = Color(0xFFEA4335);
  static const redDeep = Color(0xFFD93025);
  static const yellow = Color(0xFFFBBC04);
  static const amberDeep = Color(0xFFF29900);
  static const green = Color(0xFF34A853);
  static const greenDeep = Color(0xFF1E8E3E);
  static const teal = Color(0xFF00ACC1);
  static const slate = Color(0xFF202124);
  static const slateMid = Color(0xFF3C4043);
  static const white = Color(0xFFFFFFFF);
}

/// Builds a crisp Google / Android adaptive icon widget for [id], or returns
/// `null` when the app should keep its original icon.
Widget? buildGooglePackIcon({
  required String id,
  required double size,
  bool enabled = true,
}) {
  if (!enabled) return null;
  final role = matchGoogleIconRole(id);
  if (role == null) return null;
  return _GoogleAdaptiveGlyph(role: role, size: size);
}

class _GoogleAdaptiveGlyph extends StatelessWidget {
  const _GoogleAdaptiveGlyph({required this.role, required this.size});

  final GoogleIconRole role;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: switch (role) {
        GoogleIconRole.files => CustomPaint(painter: _GoogleFilesPainter()),
        GoogleIconRole.photos => CustomPaint(painter: _GooglePhotosPainter()),
        GoogleIconRole.calendar => CustomPaint(
          painter: _GoogleCalendarPainter(),
        ),
        GoogleIconRole.clock => CustomPaint(painter: _GoogleClockPainter()),
        GoogleIconRole.calculator => CustomPaint(
          painter: _GoogleCalculatorPainter(),
        ),
        GoogleIconRole.store => CustomPaint(painter: _GooglePlayPainter()),
        GoogleIconRole.mail => CustomPaint(painter: _GmailPainter()),
        GoogleIconRole.maps => CustomPaint(painter: _GoogleMapsPainter()),
        GoogleIconRole.terminal => CustomPaint(
          painter: _AndroidTerminalPainter(),
        ),
        GoogleIconRole.video => CustomPaint(painter: _GoogleVideoPainter()),
        GoogleIconRole.music => CustomPaint(painter: _YouTubeMusicPainter()),
        GoogleIconRole.recorder => CustomPaint(
          painter: _GoogleRecorderPainter(),
        ),
        GoogleIconRole.settings => _MaterialPlateIcon(
          background: _G.blueSoft,
          glyph: Icons.settings_rounded,
          color: _G.blueDeep,
          scale: 0.62,
        ),
        GoogleIconRole.notes => _MaterialPlateIcon(
          background: _G.yellow,
          glyph: Icons.lightbulb_rounded,
          color: _G.white,
          scale: 0.58,
        ),
        GoogleIconRole.docs => _MaterialPlateIcon(
          background: _G.blue,
          glyph: Icons.description_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.sheets => _MaterialPlateIcon(
          background: _G.green,
          glyph: Icons.table_chart_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.slides => _MaterialPlateIcon(
          background: _G.amberDeep,
          glyph: Icons.slideshow_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.audioMixer => _MaterialPlateIcon(
          background: const Color(0xFF4F46E5),
          glyph: Icons.graphic_eq_rounded,
          color: _G.white,
          scale: 0.58,
        ),
        GoogleIconRole.camera => _MaterialPlateIcon(
          background: _G.slateMid,
          glyph: Icons.photo_camera_rounded,
          color: _G.white,
          accentDot: _G.blue,
          scale: 0.56,
        ),
        GoogleIconRole.screenshot => _MaterialPlateIcon(
          background: _G.teal,
          glyph: Icons.screenshot_monitor_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.messages => _MaterialPlateIcon(
          background: _G.blueDeep,
          glyph: Icons.chat_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.phone => _MaterialPlateIcon(
          background: _G.blueDeep,
          glyph: Icons.call_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.contacts => _MaterialPlateIcon(
          background: _G.blueSoft,
          glyph: Icons.person_rounded,
          color: _G.blueDeep,
          scale: 0.62,
        ),
        GoogleIconRole.systemMonitor => _MaterialPlateIcon(
          background: const Color(0xFF137333),
          glyph: Icons.monitor_heart_rounded,
          color: _G.white,
          scale: 0.58,
        ),
        GoogleIconRole.disks => _MaterialPlateIcon(
          background: const Color(0xFF455A64),
          glyph: Icons.storage_rounded,
          color: _G.white,
          accentDot: _G.blueMid,
          scale: 0.56,
        ),
        GoogleIconRole.archive => _MaterialPlateIcon(
          background: _G.amberDeep,
          glyph: Icons.folder_zip_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.security => _MaterialPlateIcon(
          background: _G.greenDeep,
          glyph: Icons.verified_user_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.update => _MaterialPlateIcon(
          background: _G.blueDeep,
          glyph: Icons.system_update_rounded,
          color: _G.white,
          scale: 0.56,
        ),
        GoogleIconRole.games => _MaterialPlateIcon(
          background: _G.white,
          glyph: Icons.sports_esports_rounded,
          color: _G.green,
          scale: 0.62,
        ),
        GoogleIconRole.developer => _MaterialPlateIcon(
          background: const Color(0xFF1E293B),
          glyph: Icons.code_rounded,
          color: _G.blueMid,
          scale: 0.58,
        ),
      },
    );
  }
}

class _MaterialPlateIcon extends StatelessWidget {
  const _MaterialPlateIcon({
    required this.background,
    required this.glyph,
    required this.color,
    this.accentDot,
    this.scale = 0.56,
  });

  final Color background;
  final IconData glyph;
  final Color color;
  final Color? accentDot;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.biggest.shortestSide;
        return ColoredBox(
          color: background,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(glyph, size: s * scale, color: color),
              if (accentDot != null)
                Positioned(
                  right: s * 0.21,
                  top: s * 0.21,
                  child: Container(
                    width: s * 0.14,
                    height: s * 0.14,
                    decoration: BoxDecoration(
                      color: accentDot,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Google Files — 4-color folded folder on crisp white disc.
class _GoogleFilesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);

    // Folder tab (Red)
    final tab = RRect.fromRectAndCorners(
      Rect.fromLTWH(s * 0.19, s * 0.26, s * 0.28, s * 0.15),
      topLeft: Radius.circular(s * 0.06),
      topRight: Radius.circular(s * 0.06),
    );
    canvas.drawRRect(tab, Paint()..color = _G.red);

    // Top-right accent strip (Yellow)
    final yellowBar = RRect.fromRectAndCorners(
      Rect.fromLTWH(s * 0.43, s * 0.31, s * 0.38, s * 0.12),
      topRight: Radius.circular(s * 0.06),
    );
    canvas.drawRRect(yellowBar, Paint()..color = _G.yellow);

    // Main folder body (Blue)
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.19, s * 0.37, s * 0.62, s * 0.39),
      Radius.circular(s * 0.07),
    );
    canvas.drawRRect(body, Paint()..color = _G.blue);

    // Bottom-right folded corner (Green)
    final corner = Path()
      ..moveTo(s * 0.56, s * 0.76)
      ..lineTo(s * 0.81, s * 0.76)
      ..lineTo(s * 0.81, s * 0.54)
      ..close();
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawPath(corner, Paint()..color = _G.green);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Photos — 4-color rounded pinwheel on white disc.
class _GooglePhotosPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);
    final c = Offset(s / 2, s / 2);
    final r = s * 0.165;

    // Top petal (Red)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy - r),
        width: r * 2,
        height: r * 2,
      ),
      math.pi * 0.5,
      math.pi,
      true,
      Paint()..color = _G.red,
    );
    // Right petal (Yellow)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx + r, c.dy),
        width: r * 2,
        height: r * 2,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = _G.yellow,
    );
    // Bottom petal (Green)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy + r),
        width: r * 2,
        height: r * 2,
      ),
      -math.pi * 0.5,
      math.pi,
      true,
      Paint()..color = _G.green,
    );
    // Left petal (Blue)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx - r, c.dy),
        width: r * 2,
        height: r * 2,
      ),
      0,
      math.pi,
      true,
      Paint()..color = _G.blue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Calendar — 4-color bordered square tile with bold "31".
class _GoogleCalendarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);

    final box = Rect.fromLTWH(s * 0.21, s * 0.21, s * 0.58, s * 0.58);
    final rrect = RRect.fromRectAndRadius(box, Radius.circular(s * 0.10));
    canvas.save();
    canvas.clipRRect(rrect);

    // Outer 4-color frame bands
    final t = s * 0.11;
    canvas.drawRect(
      Rect.fromLTWH(box.left, box.top, box.width, t),
      Paint()..color = _G.blue,
    );
    canvas.drawRect(
      Rect.fromLTWH(box.left, box.top, t, box.height),
      Paint()..color = _G.blue,
    );
    canvas.drawRect(
      Rect.fromLTWH(box.right - t, box.top, t, box.height),
      Paint()..color = _G.yellow,
    );
    canvas.drawRect(
      Rect.fromLTWH(box.left, box.bottom - t, box.width, t),
      Paint()..color = _G.green,
    );
    canvas.drawRect(
      Rect.fromLTWH(box.right - t, box.bottom - t, t, t),
      Paint()..color = _G.red,
    );
    // White inner card
    canvas.drawRect(
      Rect.fromLTRB(box.left + t, box.top + t, box.right - t, box.bottom - t),
      Paint()..color = _G.white,
    );
    canvas.restore();

    final tp = TextPainter(
      text: TextSpan(
        text: '31',
        style: TextStyle(
          color: _G.blueDeep,
          fontSize: s * 0.25,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset((s - tp.width) / 2, (s - tp.height) / 2 + s * 0.01),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Clock — Material blue dial with crisp hands.
class _GoogleClockPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(s / 2, s / 2);
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.blueDeep);
    canvas.drawCircle(c, s * 0.34, Paint()..color = _G.blueSoft);

    final handPaint = Paint()
      ..color = _G.blueDeep
      ..strokeWidth = s * 0.065
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, Offset(c.dx, c.dy - s * 0.21), handPaint);
    canvas.drawLine(c, Offset(c.dx + s * 0.16, c.dy + s * 0.07), handPaint);
    canvas.drawCircle(c, s * 0.045, Paint()..color = _G.red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Calculator — Blue + Teal quadrant grid with + − × =.
class _GoogleCalculatorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final half = s / 2;
    canvas.drawRect(Rect.fromLTWH(0, 0, half, half), Paint()..color = _G.blue);
    canvas.drawRect(
      Rect.fromLTWH(half, 0, half, half),
      Paint()..color = _G.blueDeep,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, half, half, half),
      Paint()..color = _G.blueDeep,
    );
    canvas.drawRect(
      Rect.fromLTWH(half, half, half, half),
      Paint()..color = _G.teal,
    );

    final p = Paint()
      ..color = _G.white
      ..strokeWidth = s * 0.055
      ..strokeCap = StrokeCap.round;

    // Top-left: +
    canvas.drawLine(Offset(s * 0.24, s * 0.31), Offset(s * 0.38, s * 0.31), p);
    canvas.drawLine(Offset(s * 0.31, s * 0.24), Offset(s * 0.31, s * 0.38), p);
    // Top-right: −
    canvas.drawLine(Offset(s * 0.62, s * 0.31), Offset(s * 0.76, s * 0.31), p);
    // Bottom-left: ×
    canvas.drawLine(Offset(s * 0.25, s * 0.63), Offset(s * 0.37, s * 0.75), p);
    canvas.drawLine(Offset(s * 0.37, s * 0.63), Offset(s * 0.25, s * 0.75), p);
    // Bottom-right: =
    canvas.drawLine(Offset(s * 0.62, s * 0.65), Offset(s * 0.76, s * 0.65), p);
    canvas.drawLine(Offset(s * 0.62, s * 0.73), Offset(s * 0.76, s * 0.73), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Play Store — 4-color prism triangle on crisp white disc.
class _GooglePlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);

    final leftTop = Offset(s * 0.27, s * 0.22);
    final leftBottom = Offset(s * 0.27, s * 0.78);
    final tip = Offset(s * 0.78, s * 0.50);
    final center = Offset(s * 0.53, s * 0.50);

    // Blue left facet
    canvas.drawPath(
      Path()
        ..moveTo(leftTop.dx, leftTop.dy)
        ..lineTo(center.dx, center.dy)
        ..lineTo(leftBottom.dx, leftBottom.dy)
        ..close(),
      Paint()..color = _G.blue,
    );
    // Green top facet
    canvas.drawPath(
      Path()
        ..moveTo(leftTop.dx, leftTop.dy)
        ..lineTo(s * 0.64, s * 0.42)
        ..lineTo(center.dx, center.dy)
        ..close(),
      Paint()..color = _G.green,
    );
    // Red bottom facet
    canvas.drawPath(
      Path()
        ..moveTo(leftBottom.dx, leftBottom.dy)
        ..lineTo(center.dx, center.dy)
        ..lineTo(s * 0.64, s * 0.58)
        ..close(),
      Paint()..color = _G.red,
    );
    // Yellow right tip
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.64, s * 0.42)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(s * 0.64, s * 0.58)
        ..lineTo(center.dx, center.dy)
        ..close(),
      Paint()..color = _G.yellow,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Gmail — 4-color M mark on crisp white disc.
class _GmailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);

    final stroke = s * 0.115;
    // Left vertical (Blue)
    canvas.drawLine(
      Offset(s * 0.24, s * 0.34),
      Offset(s * 0.24, s * 0.70),
      Paint()
        ..color = _G.blue
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    // Right vertical (Green)
    canvas.drawLine(
      Offset(s * 0.76, s * 0.34),
      Offset(s * 0.76, s * 0.70),
      Paint()
        ..color = _G.green
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    // Right diagonal (Yellow)
    canvas.drawLine(
      Offset(s * 0.76, s * 0.34),
      Offset(s * 0.50, s * 0.55),
      Paint()
        ..color = _G.yellow
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    // Left diagonal (Red)
    canvas.drawLine(
      Offset(s * 0.24, s * 0.34),
      Offset(s * 0.50, s * 0.55),
      Paint()
        ..color = _G.red
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Maps — 4-color pin on white disc.
class _GoogleMapsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);
    final c = Offset(s * 0.50, s * 0.42);
    final r = s * 0.22;

    // Lower teardrop tail (Green)
    final tail = Path()
      ..moveTo(c.dx - r * 0.85, c.dy + r * 0.5)
      ..lineTo(s * 0.50, s * 0.80)
      ..lineTo(c.dx + r * 0.85, c.dy + r * 0.5)
      ..close();
    canvas.drawPath(tail, Paint()..color = _G.green);

    // 4-color pin head arcs
    final head = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      head,
      -math.pi * 0.85,
      math.pi * 0.65,
      true,
      Paint()..color = _G.red,
    );
    canvas.drawArc(
      head,
      -math.pi * 0.20,
      math.pi * 0.60,
      true,
      Paint()..color = _G.blue,
    );
    canvas.drawArc(
      head,
      math.pi * 0.40,
      math.pi * 0.55,
      true,
      Paint()..color = _G.green,
    );
    canvas.drawArc(
      head,
      math.pi * 0.95,
      math.pi * 0.20,
      true,
      Paint()..color = _G.yellow,
    );

    // Inner white dot
    canvas.drawCircle(c, r * 0.42, Paint()..color = _G.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Android / ChromeOS Terminal — Charcoal disc with vibrant >_ prompt.
class _AndroidTerminalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.slate);

    // Subtle inner window plate
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.18, s * 0.24, s * 0.64, s * 0.52),
        Radius.circular(s * 0.09),
      ),
      Paint()..color = const Color(0xFF2D3138),
    );

    // Chevron > (Google Green)
    final chevron = Path()
      ..moveTo(s * 0.29, s * 0.39)
      ..lineTo(s * 0.44, s * 0.50)
      ..lineTo(s * 0.29, s * 0.61);
    canvas.drawPath(
      chevron,
      Paint()
        ..color = _G.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Underscore cursor _ (Google Blue)
    canvas.drawLine(
      Offset(s * 0.51, s * 0.61),
      Offset(s * 0.70, s * 0.61),
      Paint()
        ..color = _G.blueMid
        ..strokeWidth = s * 0.075
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google TV / Video — 4-color rounded screen frame with blue play badge.
class _GoogleVideoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.white);

    final screen = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.18, s * 0.25, s * 0.64, s * 0.50),
      Radius.circular(s * 0.11),
    );
    canvas.save();
    canvas.clipRRect(screen);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, s * 0.5, s * 0.5),
      Paint()..color = _G.red,
    );
    canvas.drawRect(
      Rect.fromLTWH(s * 0.5, 0, s * 0.5, s * 0.5),
      Paint()..color = _G.yellow,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, s * 0.5, s * 0.5, s * 0.5),
      Paint()..color = _G.blue,
    );
    canvas.drawRect(
      Rect.fromLTWH(s * 0.5, s * 0.5, s * 0.5, s * 0.5),
      Paint()..color = _G.green,
    );
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.26, s * 0.33, s * 0.48, s * 0.34),
        Radius.circular(s * 0.06),
      ),
      Paint()..color = _G.white,
    );

    final play = Path()
      ..moveTo(s * 0.44, s * 0.41)
      ..lineTo(s * 0.60, s * 0.50)
      ..lineTo(s * 0.44, s * 0.59)
      ..close();
    canvas.drawPath(play, Paint()..color = _G.blueDeep);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// YouTube Music / Android Music — Red disc with concentric white ring & play.
class _YouTubeMusicPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(s / 2, s / 2);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFF0033),
    );
    canvas.drawCircle(
      c,
      s * 0.29,
      Paint()
        ..color = _G.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.055,
    );
    final play = Path()
      ..moveTo(s * 0.43, s * 0.38)
      ..lineTo(s * 0.63, s * 0.50)
      ..lineTo(s * 0.43, s * 0.62)
      ..close();
    canvas.drawPath(play, Paint()..color = _G.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Recorder — Red disc with crisp white audio waveform bars.
class _GoogleRecorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRect(Offset.zero & size, Paint()..color = _G.redDeep);
    final heights = <double>[0.18, 0.38, 0.52, 0.34, 0.20];
    final paint = Paint()
      ..color = _G.white
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < heights.length; i++) {
      final x = s * (0.26 + i * 0.12);
      final h = s * heights[i] / 2;
      canvas.drawLine(Offset(x, s * 0.5 - h), Offset(x, s * 0.5 + h), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
