import 'dart:math' as math;

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../panels/clock_math.dart';
import '../preferences.dart';
import 'under_windows.dart';

/// The desktop clock in Google Sans Flex, at the top left of the work area
/// where Denial's own `denial_clock` sits. Turn that plugin off to use this
/// one: `denial-plugins remove denial_clock`.
///
/// Shown while `glance` is among the preferences' active widgets.
base class MaterialYouDesktopClockSurface implements ShellSurface {
  const MaterialYouDesktopClockSurface();

  static const double inset = 28;
  static const Size size = Size(360, 148);

  @override
  String get id => 'denial_material_you.desktop_clock';

  @override
  ShellSurfaceLayer get layer => ShellSurfaceLayer.desktop;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) {
    if (!environment.isMainOutput) return null;
    final area = environment.workArea.deflate(inset);
    if (area.isEmpty) return null;
    return ShellSurfacePlacement(
      bounds: Rect.fromLTWH(
        area.left,
        area.top,
        math.min(size.width, area.width),
        math.min(size.height, area.height),
      ),
      visible: !environment.locked && !environment.wallpaperSelectorVisible,
      occupiesDesktop: true,
    );
  }

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) =>
      ShellServicesScope(
        services: surface.services,
        child: MaterialYouScope(
          child: WindowCover(
            environment: surface.environment,
            origin: surface.environment.workArea.deflate(inset).topLeft,
            child: UnderWindows(
              rect: Offset.zero & size,
              child: const _LiveDesktopClock(),
            ),
          ),
        ),
      );
}

class _LiveDesktopClock extends ConsumerWidget {
  const _LiveDesktopClock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(
      materialYouPreferencesProvider.select(
        (p) => p.activeWidgets.contains('glance'),
      ),
    );
    if (!shown) return const SizedBox.shrink();
    final services = ShellServicesScope.of(context);
    return RepaintBoundary(
      child: DesktopClockFace(
        now: ref.watch(services.clock).value ?? DateTime.now(),
      ),
    );
  }
}

/// The time over the date, in white with a soft shadow so it reads on both
/// the light and the dark wallpaper.
class DesktopClockFace extends StatelessWidget {
  const DesktopClockFace({required this.now, super.key});

  final DateTime now;

  static const _shadows = [
    Shadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, 1)),
    Shadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  @override
  Widget build(BuildContext context) {
    final time = formatBarClockTime(now);
    final date = formatBarClockDate(now);
    return Semantics(
      label: '$time, $date',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              time,
              style: const TextStyle(
                fontSize: 96,
                height: 1.0,
                letterSpacing: -3.5,
                fontWeight: FontWeight.w500,
                fontVariations: [
                  FontVariation('wght', 520),
                  FontVariation('ROND', 100),
                ],
                fontFeatures: [FontFeature.tabularFigures()],
                color: Colors.white,
                shadows: _shadows,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                date,
                style: const TextStyle(
                  fontSize: 22,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  fontVariations: [
                    FontVariation('wght', 500),
                    FontVariation('ROND', 100),
                  ],
                  color: Colors.white,
                  shadows: _shadows,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
