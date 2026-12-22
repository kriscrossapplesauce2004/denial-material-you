/// Built-in ChromeOS + Googlebook OS + Android icon pack for Denial Material You.
///
/// Uses real official ChromeOS (`settings`, `terminal`, `files`, `diagnostics`,
/// `media`, `camera`, `recorder`, `update`, `screenshot`, `developer`),
/// Googlebook OS (`chrome`, `calendar`, `photos`, `store`, `mail`, `maps`,
/// `drive`, `meet`, `youtube`), and Android (`messages`, `contacts`, `clock`,
/// `calculator`) icon assets bundled under `assets/icons/`, with clean Material
/// adaptive fallbacks for remaining system utility roles.
library;

import 'package:flutter/material.dart';

import 'google_icon_pack_math.dart';
import 'symbols.dart';

export 'google_icon_pack_math.dart';

abstract final class _G {
  static const blue = Color(0xFF4285F4);
  static const blueDeep = Color(0xFF1A73E8);
  static const yellow = Color(0xFFFBBC04);
  static const amberDeep = Color(0xFFF29900);
  static const green = Color(0xFF34A853);
  static const greenDeep = Color(0xFF1E8E3E);
  static const white = Color(0xFFFFFFFF);
}

/// Real ChromeOS / Googlebook OS / Android asset descriptor.
typedef _AssetSpec = ({String file, bool fullBleedCircle, double pad});

const Map<GoogleIconRole, _AssetSpec>
_realAssets = <GoogleIconRole, _AssetSpec>{
  // Real ChromeOS official circular icons (full-bleed edge-to-edge)
  GoogleIconRole.settings: (
    file: 'settings.png',
    fullBleedCircle: true,
    pad: 0.0,
  ),
  GoogleIconRole.terminal: (
    file: 'terminal.png',
    fullBleedCircle: true,
    pad: 0.0,
  ),
  GoogleIconRole.files: (file: 'files.png', fullBleedCircle: true, pad: 0.0),
  GoogleIconRole.systemMonitor: (
    file: 'diagnostics.png',
    fullBleedCircle: true,
    pad: 0.0,
  ),
  GoogleIconRole.camera: (file: 'camera.png', fullBleedCircle: true, pad: 0.0),
  GoogleIconRole.recorder: (
    file: 'recorder.png',
    fullBleedCircle: true,
    pad: 0.0,
  ),
  GoogleIconRole.update: (file: 'update.png', fullBleedCircle: true, pad: 0.0),
  GoogleIconRole.screenshot: (
    file: 'screenshot.png',
    fullBleedCircle: true,
    pad: 0.0,
  ),
  GoogleIconRole.video: (file: 'media.png', fullBleedCircle: true, pad: 0.0),
  GoogleIconRole.music: (
    file: 'youtube.png',
    fullBleedCircle: false,
    pad: 0.14,
  ),

  // Real Googlebook OS icons
  GoogleIconRole.chrome: (file: 'chrome.png', fullBleedCircle: true, pad: 0.0),
  GoogleIconRole.calendar: (
    file: 'calendar.png',
    fullBleedCircle: false,
    pad: 0.15,
  ),
  GoogleIconRole.photos: (
    file: 'photos.png',
    fullBleedCircle: false,
    pad: 0.16,
  ),
  GoogleIconRole.store: (file: 'store.png', fullBleedCircle: false, pad: 0.21),
  GoogleIconRole.mail: (file: 'mail.png', fullBleedCircle: false, pad: 0.18),
  GoogleIconRole.maps: (file: 'maps.png', fullBleedCircle: false, pad: 0.16),
  GoogleIconRole.drive: (file: 'drive.png', fullBleedCircle: false, pad: 0.18),
  GoogleIconRole.disks: (file: 'drive.png', fullBleedCircle: false, pad: 0.18),
  GoogleIconRole.meet: (file: 'meet.png', fullBleedCircle: false, pad: 0.18),
  GoogleIconRole.developer: (
    file: 'developer.png',
    fullBleedCircle: false,
    pad: 0.21,
  ),

  // Real Android / Google APK icons
  GoogleIconRole.messages: (
    file: 'messages.png',
    fullBleedCircle: false,
    pad: 0.14,
  ),
  GoogleIconRole.contacts: (
    file: 'contacts.png',
    fullBleedCircle: false,
    pad: 0.14,
  ),
  GoogleIconRole.clock: (file: 'clock.png', fullBleedCircle: true, pad: 0.0),
  GoogleIconRole.calculator: (
    file: 'calculator.png',
    fullBleedCircle: false,
    pad: 0.14,
  ),
};

/// Builds a real ChromeOS / Googlebook OS / Android icon widget for [id], or
/// returns `null` when the app should keep its original icon.
Widget? buildGooglePackIcon({
  required String id,
  required double size,
  bool enabled = true,
}) {
  if (!enabled) return null;
  final role = matchGoogleIconRole(id);
  if (role == null) return null;

  final asset = _realAssets[role];
  if (asset != null) {
    final image = Image.asset(
      'assets/icons/${asset.file}',
      package: 'denial_material_you',
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
    if (asset.fullBleedCircle) {
      return SizedBox.square(
        dimension: size,
        child: Transform.scale(scale: 1.04, child: image),
      );
    }
    final opticalShift = role == GoogleIconRole.store
        ? Offset(size * 0.035, 0)
        : Offset.zero;
    return SizedBox.square(
      dimension: size,
      child: ColoredBox(
        color: _G.white,
        child: Padding(
          padding: EdgeInsets.all(size * asset.pad),
          child: opticalShift == Offset.zero
              ? image
              : Transform.translate(offset: opticalShift, child: image),
        ),
      ),
    );
  }

  return SizedBox.square(
    dimension: size,
    child: switch (role) {
      GoogleIconRole.notes => const _MaterialPlateIcon(
        background: _G.yellow,
        glyph: Symbols.lightbulbFilled,
        color: _G.white,
        scale: 0.58,
      ),
      GoogleIconRole.docs => const _MaterialPlateIcon(
        background: _G.blue,
        glyph: Symbols.descriptionFilled,
        color: _G.white,
        scale: 0.56,
      ),
      GoogleIconRole.sheets => const _MaterialPlateIcon(
        background: _G.green,
        glyph: Symbols.tableChartFilled,
        color: _G.white,
        scale: 0.56,
      ),
      GoogleIconRole.slides => const _MaterialPlateIcon(
        background: _G.amberDeep,
        glyph: Symbols.slideshowFilled,
        color: _G.white,
        scale: 0.56,
      ),
      GoogleIconRole.audioMixer => const _MaterialPlateIcon(
        background: Color(0xFF4F46E5),
        glyph: Symbols.graphicEq,
        color: _G.white,
        scale: 0.58,
      ),
      GoogleIconRole.phone => const _MaterialPlateIcon(
        background: _G.blueDeep,
        glyph: Symbols.callFilled,
        color: _G.white,
        scale: 0.56,
      ),
      GoogleIconRole.archive => const _MaterialPlateIcon(
        background: _G.amberDeep,
        glyph: Symbols.folderZipFilled,
        color: _G.white,
        scale: 0.56,
      ),
      GoogleIconRole.security => const _MaterialPlateIcon(
        background: _G.greenDeep,
        glyph: Symbols.verifiedUserFilled,
        color: _G.white,
        scale: 0.56,
      ),
      GoogleIconRole.games => const _MaterialPlateIcon(
        background: _G.white,
        glyph: Symbols.sportsEsportsFilled,
        color: _G.green,
        scale: 0.62,
      ),
      _ => const SizedBox.shrink(),
    },
  );
}

class _MaterialPlateIcon extends StatelessWidget {
  const _MaterialPlateIcon({
    required this.background,
    required this.glyph,
    required this.color,
    this.scale = 0.56,
  });

  final Color background;
  final IconData glyph;
  final Color color;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.biggest.shortestSide;
        return ColoredBox(
          color: background,
          child: Center(
            child: Icon(glyph, size: s * scale, color: color),
          ),
        );
      },
    );
  }
}
