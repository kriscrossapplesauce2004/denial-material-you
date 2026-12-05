import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import 'app_pills.dart';
import 'bar_button.dart';
import 'bar_math.dart';
import 'clock_pill.dart';
import 'global_menu_bar.dart';
import 'media_pill.dart';
import 'recording_pill.dart';
import 'status_pill.dart';
import 'tray_host.dart';
import 'workspaces.dart';

/// The bar's height: 36 with a mouse. A thicker bar chosen in Settings, as
/// on a touch screen (44+), is kept, and everything inside grows with it.
double barThickness(ShellLayoutSettings layout) =>
    barThicknessFor(layout.systemBarThickness);

/// Inner sizes, derived once from the bar's height.
@immutable
class BarMetrics {
  BarMetrics(double thickness) : _inner = BarLayoutMetrics(thickness);

  final BarLayoutMetrics _inner;

  double get thickness => _inner.thickness;
  double get pill => _inner.pill;
  double get icon => _inner.icon;
  bool get touch => _inner.touch;
  double get gap => _inner.gap;
  double get horizontalPadding => _inner.horizontalPadding;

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

enum _BarZone { left, center, right }

/// Full-width luminous glass strip along the top of the screen in the exact
/// 3-zone Converge layout:
/// - **Left**: Apps Grid pill + Focused App Menu Bar (`[App] [v] | Window`)
/// - **Center**: Genuinely centered Live App Pills (never colliding with sides)
/// - **Right**: Workspace stretch dots, Media pill, compact System Tray,
///   Status pill (Quick Settings), and Clock + Hub merged pill.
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
    final metrics = BarMetrics(thickness);
    return ShellServicesScope(
      services: services,
      child: _MetricsScope(
        metrics: metrics,
        child: MaterialYouScope(
          touch: metrics.touch,
          child: Stack(
            fit: StackFit.expand,
            children: [
              GlassBox(
                radius: 0,
                tier: GlassTier.bar,
                bottomHairlineOnly: true,
                opacity: fade,
                child: const SizedBox.expand(),
              ),
              // Zero-saveLayer slide choreography: keeps Impeller backdrop
              // blur intact at every frame without allocating an Opacity layer.
              AnimatedBuilder(
                animation: fade,
                builder: (context, child) {
                  final v = fade.value.clamp(0.0, 1.0);
                  if (v <= 0.01) return const SizedBox.shrink();
                  return IgnorePointer(
                    ignoring: v < 0.5,
                    child: Transform.translate(
                      offset: Offset(0, -(1.0 - v) * thickness),
                      child: child,
                    ),
                  );
                },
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
    final metrics = BarMetrics.of(context);
    final workspaces = ref.watch(services.workspacesEnabled);
    final tray = ref.watch(services.trayVisible);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: metrics.horizontalPadding,
        vertical: 4,
      ),
      child: CustomMultiChildLayout(
        delegate: _BarThreeZoneDelegate(minGap: 8),
        children: [
          LayoutId(
            id: _BarZone.left,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BarButton(
                  label: 'Apps',
                  tooltip: 'Apps',
                  minWidth: metrics.pill,
                  padding: EdgeInsets.zero,
                  onPressed: services.toggleLauncher,
                  child: const Icon(Icons.apps_rounded),
                ),
                GlobalMenuBar(monitorId: monitorId),
              ],
            ),
          ),
          LayoutId(
            id: _BarZone.center,
            child: AppPills(monitorId: monitorId),
          ),
          LayoutId(
            id: _BarZone.right,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (workspaces) ...[
                  WorkspaceDots(monitorId: monitorId),
                  SizedBox(width: metrics.gap),
                ],
                const RecordingPill(),
                MediaPill(monitorId: monitorId),
                if (tray) const CollapsibleTrayHost(),
                SizedBox(width: metrics.gap),
                StatusPill(monitorId: monitorId),
                SizedBox(width: metrics.gap),
                ClockPill(monitorId: monitorId),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarThreeZoneDelegate extends MultiChildLayoutDelegate {
  _BarThreeZoneDelegate({required this.minGap});

  final double minGap;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(
      minHeight: 0,
      maxHeight: size.height,
      minWidth: 0,
      maxWidth: size.width,
    );

    final leftSize = hasChild(_BarZone.left)
        ? layoutChild(_BarZone.left, loose)
        : Size.zero;

    final rightMaxWidth = (size.width - leftSize.width - minGap).clamp(
      0.0,
      size.width,
    );
    final rightSize = hasChild(_BarZone.right)
        ? layoutChild(
            _BarZone.right,
            BoxConstraints(
              minHeight: 0,
              maxHeight: size.height,
              minWidth: 0,
              maxWidth: rightMaxWidth,
            ),
          )
        : Size.zero;

    final provisional = computeBarZoneLayout(
      totalWidth: size.width,
      leftWidth: leftSize.width,
      centerWidth: 0,
      rightWidth: rightSize.width,
      minGap: minGap,
    );

    final centerSize = hasChild(_BarZone.center)
        ? layoutChild(
            _BarZone.center,
            BoxConstraints(
              minHeight: 0,
              maxHeight: size.height,
              minWidth: 0,
              maxWidth: provisional.centerMaxWidth,
            ),
          )
        : Size.zero;

    final resolved = computeBarZoneLayout(
      totalWidth: size.width,
      leftWidth: leftSize.width,
      centerWidth: centerSize.width,
      rightWidth: rightSize.width,
      minGap: minGap,
    );

    if (hasChild(_BarZone.left)) {
      positionChild(
        _BarZone.left,
        Offset(resolved.leftX, (size.height - leftSize.height) / 2),
      );
    }
    if (hasChild(_BarZone.center)) {
      positionChild(
        _BarZone.center,
        Offset(resolved.centerX, (size.height - centerSize.height) / 2),
      );
    }
    if (hasChild(_BarZone.right)) {
      positionChild(
        _BarZone.right,
        Offset(resolved.rightX, (size.height - rightSize.height) / 2),
      );
    }
  }

  @override
  bool shouldRelayout(_BarThreeZoneDelegate oldDelegate) =>
      oldDelegate.minGap != minGap;
}
