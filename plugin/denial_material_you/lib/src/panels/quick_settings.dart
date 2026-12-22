import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../denial_settings.dart';
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import '../widgets/water_reveal.dart';
import '../preferences_model.dart' show DenialQuickTiles;
import 'qs_details.dart';
import 'qs_page.dart';
import 'qs_power_page.dart';
import 'qs_tile_page.dart';
import 'qs_hero.dart';
import 'qs_plugin_cards.dart';
import 'qs_math.dart';
import 'qs_tiles.dart';

export 'qs_hero.dart' show QsRoundButton;
export 'qs_math.dart' show QsLayoutMetrics;

enum _QsPage { main, wifi, bluetooth, sound, edit, tile, power }

/// Quick Settings with optional playback controls, connectivity, level
/// sliders, grouped shortcuts and session actions.
class QuickSettingsPanel extends ConsumerStatefulWidget {
  const QuickSettingsPanel({
    required this.monitorId,
    required this.handle,
    super.key,
  });

  final int monitorId;
  final FlyoutHandle handle;

  @override
  ConsumerState<QuickSettingsPanel> createState() => _QuickSettingsPanelState();
}

class _QuickSettingsPanelState extends ConsumerState<QuickSettingsPanel> {
  var _page = _QsPage.main;

  /// Whose settings [_QsPage.tile] shows.
  var _tile = '';
  var _slideDirection = 1.0;

  void _go(_QsPage next) {
    if (next == _page) return;
    setState(() {
      _slideDirection = next == _QsPage.main ? -1.0 : 1.0;
      _page = next;
    });
  }

  void _openSettings() {
    final services = ShellServicesScope.of(context);
    widget.handle.close();
    openDenialSettings(ref, services, monitorId: widget.monitorId);
  }

  @override
  Widget build(BuildContext context) {
    void back() => _go(_QsPage.main);
    final Widget page = switch (_page) {
      _QsPage.main => _MainPage(
        monitorId: widget.monitorId,
        handle: widget.handle,
        open: _go,
        openTile: (id) {
          _tile = id;
          _go(switch (id) {
            DenialQuickTiles.wifi => _QsPage.wifi,
            DenialQuickTiles.bluetooth => _QsPage.bluetooth,
            _ => _QsPage.tile,
          });
        },
      ),
      _QsPage.edit => QsEditPage(onBack: back),
      _QsPage.wifi => QsWifiPage(onBack: back),
      _QsPage.bluetooth => QsBluetoothPage(onBack: back),
      _QsPage.sound => QsSoundPage(onBack: back),
      _QsPage.power => QsPowerPage(
        onBack: back,
        onClose: widget.handle.close,
        buildIcon: ShellServicesScope.of(context).buildApplicationIcon,
      ),
      _QsPage.tile => QsTilePage(
        id: _tile,
        onBack: back,
        onClose: widget.handle.close,
      ),
    };

    // BarFlyout -> BeadBody already supplies the live Impeller GlassBox,
    // optical gradient, and directional specular rim; leave the panel content
    // transparent so we never smother the glass or double-blur.
    return CallbackShortcuts(
      bindings: {
        // Backspace steps back out of a pushed detail page.
        if (_page != _QsPage.main)
          const SingleActivator(LogicalKeyboardKey.backspace): back,
      },
      child: SpringHeight(
        spring: LiquidSprings.layout,
        animateOn: _page,
        child: ClipRect(
          child: _QsSlidePage(
            key: ValueKey(_page),
            fromOffsetX: _page == _QsPage.main ? 0.0 : _slideDirection * 44.0,
            child: QsPageScope(openSettings: _openSettings, child: page),
          ),
        ),
      ),
    );
  }
}

/// Slides a newly pushed detail page horizontally into place on a real spring
/// (zero opacity fades, zero duration curves).
class _QsSlidePage extends StatelessWidget {
  const _QsSlidePage({
    required this.fromOffsetX,
    required this.child,
    super.key,
  });

  final double fromOffsetX;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (fromOffsetX == 0) return child;
    return SpringValue(
      from: fromOffsetX,
      value: 0,
      spring: LiquidSprings.layout,
      builder: (context, dx, content) =>
          Transform.translate(offset: Offset(dx, 0), child: content),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Main Quick Settings page.

class _MainPage extends ConsumerWidget {
  const _MainPage({
    required this.monitorId,
    required this.handle,
    required this.open,
    required this.openTile,
  });

  final int monitorId;
  final FlyoutHandle handle;
  final ValueChanged<_QsPage> open;
  final ValueChanged<String> openTile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        QsLayoutMetrics.horizontalPadding,
        17,
        QsLayoutMetrics.horizontalPadding,
        QsLayoutMetrics.horizontalPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _QsToolbar(
            onPower: () => open(_QsPage.power),
            onSettings: () {
              handle.close();
              openDenialSettings(ref, services, monitorId: monitorId);
            },
            onEdit: () => open(_QsPage.edit),
          ),
          const SizedBox(height: 10),
          QsHeroSection(
            monitorId: monitorId,
            onOpenSound: () => open(_QsPage.sound),
          ),
          const SizedBox(height: QsLayoutMetrics.sectionGap),
          WaterReveal(
            start: 0.22,
            span: 0.50,
            child: QsToggleGridSection(onOpen: openTile),
          ),
          const QsPluginCards(),
        ],
      ),
    );
  }
}

/// Edit and Settings on the left, power on the right: bare icons,
/// with only a hover circle behind them.
class _QsToolbar extends StatelessWidget {
  const _QsToolbar({
    required this.onPower,
    required this.onSettings,
    required this.onEdit,
  });

  final VoidCallback onPower;
  final VoidCallback onSettings;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: QsLayoutMetrics.headerHeight,
      child: Row(
        children: [
          const SizedBox(width: 5),
          _BareIconButton(
            icon: const _EditTilesIcon(),
            tooltip: 'Edit tiles',
            onPressed: onEdit,
          ),
          const SizedBox(width: 6),
          _BareIconButton(
            icon: const Icon(Icons.settings_rounded, size: 22),
            tooltip: 'Settings',
            onPressed: onSettings,
          ),
          const Spacer(),
          _BareIconButton(
            icon: const Icon(Icons.power_settings_new_rounded, size: 22),
            tooltip: 'Power',
            onPressed: onPower,
          ),
          const SizedBox(width: 5),
        ],
      ),
    );
  }
}

class _BareIconButton extends StatelessWidget {
  const _BareIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            hoverColor: sys.onPanel.withValues(alpha: 0.08),
            child: SizedBox.square(
              dimension: QsLayoutMetrics.headerHeight,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(color: sys.onPanel),
                  child: icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Three tiles and a pencil, traced from the reference; Material's icon font
/// has no such glyph.
class _EditTilesIcon extends StatelessWidget {
  const _EditTilesIcon();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(23, 20),
    painter: _EditTilesPainter(IconTheme.of(context).color!),
  );
}

class _EditTilesPainter extends CustomPainter {
  const _EditTilesPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    const corner = Radius.circular(1.2);
    for (final tile in const [
      Rect.fromLTRB(0, 0, 7.8, 8),
      Rect.fromLTRB(9.9, 0, 22, 8),
      Rect.fromLTRB(0, 10, 11.1, 17.6),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(tile, corner), fill);
    }
    // The pencil, with a notch where its end cap meets the shaft.
    final pencil = Path()
      ..moveTo(13.2, 17)
      ..lineTo(19.6, 10.6)
      ..quadraticBezierTo(20.6, 9.7, 21.6, 10.6)
      ..lineTo(22.4, 11.4)
      ..quadraticBezierTo(23.3, 12.4, 22.4, 13.4)
      ..lineTo(16, 19.8)
      ..lineTo(13.2, 19.8)
      ..close();
    final notch = Path()
      ..addOval(Rect.fromCircle(center: const Offset(20.3, 12.7), radius: 0.9));
    canvas.drawPath(
      Path.combine(PathOperation.difference, pencil, notch),
      fill,
    );
  }

  @override
  bool shouldRepaint(_EditTilesPainter oldDelegate) =>
      oldDelegate.color != color;
}
