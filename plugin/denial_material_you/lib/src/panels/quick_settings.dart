import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show IconButtonM3E, IconButtonM3ESize, IconButtonM3EVariant;

import '../denial_settings.dart';
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import '../widgets/water_reveal.dart';
import 'qs_details.dart';
import 'qs_hero.dart';
import 'qs_math.dart';
import 'qs_media.dart';
import 'qs_tiles.dart';

export 'qs_hero.dart' show LevelBar, QsTile;
export 'qs_math.dart' show QsLayoutMetrics;

enum _QsPage { main, wifi, bluetooth, sound }

/// Quick Settings panel rebuilt to exact `design/converge.html` (`desk-qs.png`)
/// geometry (`392 px` wide, `28 px` glass sheet):
/// 1. Bold Roboto Flex battery / desktop status header + 3 circular M3E
///    buttons (`Settings`, `Lock`, `Power`) with inline `SpringHeight` power
///    confirmation bar.
/// 2. Signature 60/40 hero split: stacked Wi-Fi & Bluetooth split pills beside
///    2 tall vertical liquid sliders (Brightness & Volume with tap-to-mute).
/// 3. 3x2 water-reveal quick toggle grid with inline Appearance style/contrast
///    picker.
/// 4. Bottom media card with blurred squircle art, wavy M3E progress, and
///    expressive morphing play/pause squircle.
/// 5. Smooth `SpringHeight` + horizontal spring slide pushed detail pages.
class QuickSettingsPanel extends StatefulWidget {
  const QuickSettingsPanel({
    required this.monitorId,
    required this.handle,
    super.key,
  });

  final int monitorId;
  final FlyoutHandle handle;

  @override
  State<QuickSettingsPanel> createState() => _QuickSettingsPanelState();
}

class _QuickSettingsPanelState extends State<QuickSettingsPanel> {
  var _page = _QsPage.main;
  var _slideDirection = 1.0;

  void _go(_QsPage next) {
    if (next == _page) return;
    setState(() {
      _slideDirection = next == _QsPage.main ? -1.0 : 1.0;
      _page = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    void back() => _go(_QsPage.main);
    final Widget page = switch (_page) {
      _QsPage.main => _MainPage(
        monitorId: widget.monitorId,
        handle: widget.handle,
        open: _go,
      ),
      _QsPage.wifi => QsWifiPage(onBack: back),
      _QsPage.bluetooth => QsBluetoothPage(onBack: back),
      _QsPage.sound => QsSoundPage(onBack: back),
    };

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
            child: page,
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

class _MainPage extends ConsumerStatefulWidget {
  const _MainPage({
    required this.monitorId,
    required this.handle,
    required this.open,
  });

  final int monitorId;
  final FlyoutHandle handle;
  final ValueChanged<_QsPage> open;

  @override
  ConsumerState<_MainPage> createState() => _MainPageState();
}

class _MainPageState extends ConsumerState<_MainPage> {
  var _powerOpen = false;
  String? _powerProfile;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final battery = ref.watch(services.battery);
    final strings = services.strings(context);
    final header = formatQsHeaderStatus(
      batteryCapacity: battery.capacity,
      batteryCharging: battery.charging,
      powerProfile: _powerProfile,
      percentSign: strings.percentSign,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        QsLayoutMetrics.horizontalPadding,
        14,
        QsLayoutMetrics.horizontalPadding,
        16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _QsHeaderRow(
            status: header,
            powerOpen: _powerOpen,
            onSettings: () {
              widget.handle.close();
              openDenialSettings(ref, services, monitorId: widget.monitorId);
            },
            onLock: () {
              widget.handle.close();
              ref
                  .read(sessionPowerProvider.notifier)
                  .request(SessionPowerAction.lock);
            },
            onTogglePower: () => setState(() => _powerOpen = !_powerOpen),
          ),
          const SizedBox(height: 12),
          SpringHeight(
            spring: LiquidSprings.layout,
            child: _powerOpen
                ? QsInlinePowerBar(
                    handle: widget.handle,
                    onDismiss: () => setState(() => _powerOpen = false),
                  )
                : const SizedBox.shrink(),
          ),
          QsHeroSection(
            monitorId: widget.monitorId,
            onOpenWifi: () => widget.open(_QsPage.wifi),
            onOpenBluetooth: () => widget.open(_QsPage.bluetooth),
            onOpenSound: () => widget.open(_QsPage.sound),
          ),
          const SizedBox(height: QsLayoutMetrics.gap),
          WaterReveal(
            start: 0.22,
            span: 0.50,
            child: QsToggleGridSection(
              onOpenSound: () => widget.open(_QsPage.sound),
              onPowerProfileChanged: (profile) {
                if (profile != _powerProfile && mounted) {
                  setState(() => _powerProfile = profile);
                }
              },
            ),
          ),
          const SizedBox(height: QsLayoutMetrics.gap),
          const WaterReveal(start: 0.34, span: 0.50, child: QsMediaCard()),
        ],
      ),
    );
  }
}

class _QsHeaderRow extends StatelessWidget {
  const _QsHeaderRow({
    required this.status,
    required this.powerOpen,
    required this.onSettings,
    required this.onLock,
    required this.onTogglePower,
  });

  final QsHeaderStatus status;
  final bool powerOpen;
  final VoidCallback onSettings;
  final VoidCallback onLock;
  final VoidCallback onTogglePower;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final headlineColor = status.isLowBattery ? scheme.error : scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.headlineMedium?.copyWith(
                    fontSize: 30,
                    height: 1.05,
                    color: headlineColor,
                    fontVariations: const [
                      FontVariation('wght', 430),
                      FontVariation('opsz', 32),
                    ],
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    fontSize: 12.5,
                    color: status.isLowBattery
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                    fontVariations: const [FontVariation('wght', 520)],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _HeaderIconButton(
            tooltip: 'Settings',
            icon: Icons.settings_outlined,
            onPressed: onSettings,
          ),
          const SizedBox(width: 6),
          _HeaderIconButton(
            tooltip: 'Lock',
            icon: Icons.lock_outline_rounded,
            onPressed: onLock,
          ),
          const SizedBox(width: 6),
          _HeaderIconButton(
            tooltip: 'Power',
            icon: Icons.power_settings_new_rounded,
            selected: powerOpen,
            onPressed: onTogglePower,
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.selected = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    // Plain icons, as in the mockup; only the open power row fills.
    return Squash(
      child: IconButtonM3E(
        tooltip: tooltip,
        variant: selected
            ? IconButtonM3EVariant.filled
            : IconButtonM3EVariant.standard,
        size: IconButtonM3ESize.sm,
        isSelected: selected,
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
      ),
    );
  }
}
