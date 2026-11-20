import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import 'app_pills.dart';
import 'bar_button.dart';
import 'clock_pill.dart';
import 'media_pill.dart';
import 'status_pill.dart';
import 'workspaces.dart';

/// The bar's height: 36 with a mouse. A thicker bar chosen in Settings, as
/// on a touch screen, is kept, and everything inside grows with it.
double barThickness(ShellLayoutSettings layout) =>
    layout.systemBarThickness < 36 ? 36 : layout.systemBarThickness;

/// Inner sizes, derived once from the bar's height.
@immutable
class BarMetrics {
  const BarMetrics(this.thickness);
  final double thickness;

  /// Height of every pill in the bar.
  double get pill => thickness - 8;
  double get icon => pill <= 28 ? 18 : 22;
  bool get touch => thickness >= 44;

  static BarMetrics of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MetricsScope>()!.metrics;
}

class _MetricsScope extends InheritedWidget {
  const _MetricsScope({required this.metrics, required super.child});
  final BarMetrics metrics;
  @override
  bool updateShouldNotify(_MetricsScope old) =>
      old.metrics.thickness != metrics.thickness;
}

/// One glass strip along the top of the screen. From the left: workspaces,
/// the open apps, then media, tray, status and the clock.
class MaterialYouBar extends StatelessWidget {
  const MaterialYouBar({
    required this.monitorId,
    required this.services,
    required this.thickness,
    super.key,
  });

  final int monitorId;
  final ShellServices services;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    final fade = ShellSurfacePresentation.opacityOf(context);
    return ShellServicesScope(
      services: services,
      child: _MetricsScope(
        metrics: BarMetrics(thickness),
        child: MaterialYouScope(
          child: Stack(
            fit: StackFit.expand,
            children: [
              GlassBox(
                radius: 0,
                tint: null,
                opacity: fade,
                child: const SizedBox.expand(),
              ),
              // The foreground fades with the glass, painted separately so the
              // glass keeps sampling the wallpaper.
              FadeTransition(
                opacity: fade,
                child: _BarContent(monitorId: monitorId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarContent extends ConsumerWidget {
  const _BarContent({required this.monitorId});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final workspaces = ref.watch(services.workspacesEnabled);
    final tray = ref.watch(services.trayVisible);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          BarButton(
            label: 'Apps',
            tooltip: 'Apps',
            padding: const EdgeInsets.symmetric(horizontal: 8),
            onPressed: services.toggleLauncher,
            child: const Icon(Icons.apps_rounded),
          ),
          const SizedBox(width: 2),
          if (workspaces) ...[
            WorkspaceDots(monitorId: monitorId),
            const SizedBox(width: 6),
          ],
          Expanded(child: AppPills(monitorId: monitorId)),
          const SizedBox(width: 6),
          MediaPill(monitorId: monitorId),
          if (tray)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: services.buildSystemTray(
                    context,
                    horizontal: true,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 2),
          StatusPill(monitorId: monitorId),
          const SizedBox(width: 2),
          ClockPill(monitorId: monitorId),
        ],
      ),
    );
  }
}
