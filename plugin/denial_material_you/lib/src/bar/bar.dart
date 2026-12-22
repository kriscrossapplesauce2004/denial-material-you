import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/symbols.dart';
import 'bar_button.dart';
import 'bar_math.dart';
import 'clock_pill.dart';
import 'global_menu_bar.dart';
import 'live_pills.dart';
import 'recording_pill.dart';
import 'shelf_motion_math.dart';
import 'status_pill.dart';
import 'tray_host.dart';
import 'workspaces.dart';

export 'shelf.dart';

/// The bar's height: 32 with a mouse. A thicker bar chosen in Settings, as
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

/// Transparent edge-to-edge top status bar, solid black over a maximized or
/// snapped window.
///
/// At rest the center is completely empty: only the crisp clock/date sits on
/// the left and the minimal bell + status cluster + battery capsule sit on the
/// right. Right-clicking empty bar space shows or hides Denial's app menu,
/// workspaces, and collapsible system tray.
class MaterialYouBar extends StatelessWidget {
  const MaterialYouBar({
    required this.monitorId,
    required this.services,
    required this.thickness,
    this.desktopShowing = false,
    super.key,
  });

  /// The overview or the bare desktop is up, so the bar stays see-through
  /// even with a maximized window behind it.
  final bool desktopShowing;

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
          child: _BarContent(
            monitorId: monitorId,
            fade: fade,
            thickness: thickness,
            desktopShowing: desktopShowing,
          ),
        ),
      ),
    );
  }
}

class _BarContent extends ConsumerStatefulWidget {
  const _BarContent({
    required this.monitorId,
    required this.fade,
    required this.thickness,
    required this.desktopShowing,
  });

  final bool desktopShowing;

  final int monitorId;
  final Animation<double> fade;
  final double thickness;

  @override
  ConsumerState<_BarContent> createState() => _BarContentState();
}

class _BarContentState extends ConsumerState<_BarContent> {
  bool _showTools = false;

  void _toggleTools() => setState(() => _showTools = !_showTools);

  @override
  Widget build(BuildContext context) {
    final monitorId = widget.monitorId;
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final workspaces = ref.watch(services.workspacesEnabled);
    final tray = ref.watch(services.trayVisible);
    final bounds = ref.watch(services.monitorBounds(monitorId));
    final activeWorkspace = ref.watch(
      services.workspace(monitorId).select((w) => w.active),
    );
    final solid =
        !widget.desktopShowing &&
        bounds != null &&
        ref.watch(
          userAppWindowsProvider.select(
            (windows) => statusBarIsSolid(
              windows: [
                for (final w in windows)
                  ShelfWindowFootprint(
                    monitorId: w.monitorId,
                    workspaceId: w.pinned ? activeWorkspace : w.workspaceId,
                    minimized: w.minimized,
                    maximized: w.maximized,
                    fullscreen: w.fullscreen,
                    top: w.geometryY.toDouble(),
                    height: w.geometryHeight.toDouble(),
                  ),
              ],
              monitorId: monitorId,
              activeWorkspaceId: activeWorkspace,
              barBottom: bounds.top + widget.thickness,
              shelfTop: bounds.bottom - ShelfMetrics.height,
            ),
          ),
        );

    final barStrip = Stack(
      fit: StackFit.expand,
      children: [
        // Right-click on empty bar shows the app menu, workspaces and tray.
        // No double-click: that fired by accident.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onSecondaryTap: _toggleTools,
            child: const SizedBox.expand(),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.touch ? metrics.horizontalPadding : 10,
          ),
          child: CustomMultiChildLayout(
            delegate: _BarThreeZoneDelegate(minGap: 8),
            children: [
              LayoutId(
                id: _BarZone.left,
                child: DateTimePill(monitorId: monitorId),
              ),
              if (_showTools)
                LayoutId(
                  id: _BarZone.center,
                  child: GlobalMenuBar(monitorId: monitorId, onScrim: true),
                ),
              LayoutId(
                id: _BarZone.right,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_showTools) ...[
                      if (workspaces) ...[
                        WorkspaceDots(monitorId: monitorId, onScrim: true),
                        SizedBox(width: metrics.gap),
                      ],
                      if (tray) ...[
                        const CollapsibleTrayHost(onScrim: true),
                        const SizedBox(width: 2),
                      ],
                      BarButton(
                        onScrim: true,
                        selected: true,
                        minWidth: metrics.pill,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        label: 'Hide desktop controls',
                        tooltip: 'Hide app menu, workspaces, and tray',
                        onPressed: _toggleTools,
                        child: const Icon(
                          Symbols.close,
                          size: 14.5,
                          color: Colors.white,
                          shadows: barScrimShadows,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    LivePills(monitorId: monitorId),
                    const RecordingPill(),
                    ClockPill(monitorId: monitorId),
                    const SizedBox(width: 2),
                    StatusPill(monitorId: monitorId),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: widget.fade,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.55, 1.0],
                colors: solid
                    ? const [Colors.black, Colors.black, Colors.black]
                    : _showTools
                    ? const [
                        Color(0x72000000),
                        Color(0x3E000000),
                        Color(0x00000000),
                      ]
                    : const [
                        Color(0x4A000000),
                        Color(0x22000000),
                        Color(0x00000000),
                      ],
              ),
            ),
          ),
        ),
        AnimatedBuilder(
          animation: widget.fade,
          builder: (context, child) {
            final v = widget.fade.value.clamp(0.0, 1.0);
            if (v <= 0.01) return const SizedBox.shrink();
            return IgnorePointer(
              ignoring: v < 0.5,
              child: Transform.translate(
                offset: Offset(0, -(1.0 - v) * widget.thickness),
                child: child,
              ),
            );
          },
          child: barStrip,
        ),
      ],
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
