import 'dart:math' as math;

import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../panels/clock_math.dart';
import '../panels/clock_panel.dart';
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'bar.dart';
import 'bar_button.dart';
import 'live_pills.dart';

class DateTimePill extends ConsumerWidget {
  const DateTimePill({required this.monitorId, super.key});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final time = formatBarClockTime(now);
    final date = formatBarClockDate(now);
    final fontSize = metrics.touch ? 14.0 : 13.0;
    return BarFlyout(
      size: const Size(PanelShellMetrics.width, 760),
      radius: PanelShellMetrics.panelRadius,
      solidFill: sys.panel,
      monitorBounds: ref.watch(services.monitorBounds(monitorId)),
      align: Alignment.topLeft,
      actionKey: 'calendar',
      debugLabel: 'Material You calendar',
      contentBuilder: (context, handle) => CalendarPanel(handle: handle),
      anchorBuilder: (context, open, toggle) {
        final primaryInk = open ? sys.onControlOn : Colors.white;
        final secondaryInk = open
            ? sys.onControlOn.withValues(alpha: 0.88)
            : Colors.white.withValues(alpha: 0.92);
        final shadows = open ? null : barScrimShadows;
        return LivePillsMenu(
          builder: (context, menu) => BarButton(
            label: '$time $date',
            selected: open,
            onScrim: true,
            padding: EdgeInsets.symmetric(horizontal: metrics.touch ? 10 : 8),
            onPressed: toggle,
            onSecondaryTap: menu,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    fontSize: fontSize,
                    height: 1.1,
                    letterSpacing: -0.1,
                    fontWeight: FontWeight.w600,
                    fontVariations: const [FontVariation('wght', 580)],
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: primaryInk,
                    shadows: shadows,
                  ),
                ),
                SizedBox(width: metrics.touch ? 8 : 7),
                Text(
                  date,
                  style: TextStyle(
                    fontSize: fontSize,
                    height: 1.1,
                    letterSpacing: 0.05,
                    fontWeight: FontWeight.w500,
                    fontVariations: const [FontVariation('wght', 500)],
                    color: secondaryInk,
                    shadows: shadows,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The notification bell owns the destination for folding toasts.
class ClockPill extends ConsumerStatefulWidget {
  const ClockPill({required this.monitorId, super.key});

  final int monitorId;

  static final Map<int, _ClockPillState> _instances = {};
  static final Map<int, Offset> _centers = {};

  /// Fires a tactile spring squash ping on the ClockPill (called when a
  /// folding desktop toast lands in the pill).
  static void ping([int? monitorId]) {
    if (monitorId != null) {
      _instances[monitorId]?._triggerPing();
      return;
    }
    for (final state in _instances.values) {
      state._triggerPing();
    }
  }

  /// Screen-space center of the ClockPill on [monitorId] for toast bead-fold
  /// trajectories.
  static Offset? centerOf(int monitorId) => _centers[monitorId];

  /// Whether the ClockPanel flyout is currently open on [monitorId] (or any
  /// monitor when [monitorId] is null).
  static bool isOpenFor([int? monitorId]) {
    if (monitorId != null) {
      return _instances[monitorId]?._isOpen ?? false;
    }
    return _instances.values.any((s) => s._isOpen);
  }

  @override
  ConsumerState<ClockPill> createState() => _ClockPillState();
}

class _ClockPillState extends ConsumerState<ClockPill>
    with SingleTickerProviderStateMixin {
  final _pillKey = GlobalKey();
  late final AnimationController _ping = AnimationController.unbounded(
    vsync: this,
  );
  int _lastUnread = 0;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    ClockPill._instances[widget.monitorId] = this;
    _publishCenter();
  }

  @override
  void didUpdateWidget(ClockPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monitorId != widget.monitorId) {
      if (identical(ClockPill._instances[oldWidget.monitorId], this)) {
        ClockPill._instances.remove(oldWidget.monitorId);
        ClockPill._centers.remove(oldWidget.monitorId);
      }
      ClockPill._instances[widget.monitorId] = this;
    }
    _publishCenter();
  }

  @override
  void dispose() {
    if (identical(ClockPill._instances[widget.monitorId], this)) {
      ClockPill._instances.remove(widget.monitorId);
      ClockPill._centers.remove(widget.monitorId);
    }
    _ping.dispose();
    super.dispose();
  }

  void _publishCenter() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _pillKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) return;
      final topLeft = box.localToGlobal(Offset.zero);
      ClockPill._centers[widget.monitorId] = (topLeft & box.size).center;
    });
  }

  void _triggerPing() {
    if (!mounted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _ping.value = 1;
    springTo(
      _ping,
      0,
      velocity: -4,
      spring: LiquidSprings.stretch,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: 'material_you_clock_ping',
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);

    final bounds = ref.watch(services.monitorBounds(widget.monitorId));
    final notifState = ref.watch(desktopNotificationsProvider);
    final unread = notifState.unreadCount;
    final dnd = notifState.doNotDisturb;

    if (unread > _lastUnread) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerPing();
      });
    }
    _lastUnread = unread;
    _publishCenter();

    final metrics = BarMetrics.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final bellSize = metrics.touch ? 18.0 : 15.5;
    final dotSize = metrics.touch ? 6.5 : 5.5;

    return BarFlyout(
      actionKey: 'notifications',
      size: const Size(PanelShellMetrics.width, 760),
      radius: PanelShellMetrics.panelRadius,
      solidFill: sys.panel,
      monitorBounds: bounds,
      debugLabel: 'Material You notifications',
      contentBuilder: (context, handle) =>
          ClockPanel(monitorId: widget.monitorId, handle: handle),
      anchorBuilder: (context, open, toggle) {
        _isOpen = open;
        final bellColor = open
            ? sys.onControlOn
            : dnd
            ? Colors.white.withValues(alpha: 0.80)
            : Colors.white.withValues(alpha: 0.96);
        final dotColor = open
            ? sys.onControlOn
            // The light accent: the bar is white on a scrim in both modes.
            : (sys.dark ? scheme.primary : scheme.inversePrimary).withValues(
                alpha: dnd ? 0.78 : 1.0,
              );
        return AnimatedBuilder(
          animation: _ping,
          builder: (context, child) {
            final v = _ping.value;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                1 + 0.09 * v,
                (1 - 0.11 * v).clamp(0.75, 1.25),
                1,
              ),
              child: child,
            );
          },
          child: KeyedSubtree(
            key: _pillKey,
            child: BarButton(
              selected: open,
              onScrim: true,
              minWidth: metrics.pill,
              onPressed: () {
                if (!open) _triggerPing();
                toggle();
              },
              tooltip: 'Notifications',
              padding: EdgeInsets.symmetric(horizontal: metrics.touch ? 7 : 5),
              label:
                  'Notifications, $unread unread${dnd ? ', Do not disturb on' : ''}',
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _ping,
                    builder: (context, icon) {
                      final v = _ping.value;
                      // Pivot at the bell crown for a crisp damped ring swing.
                      final swing = math.sin(v * math.pi * 2.2) * v * 0.30;
                      return Transform.rotate(
                        alignment: const Alignment(0, -0.7),
                        angle: swing,
                        child: icon,
                      );
                    },
                    child: Icon(
                      Symbols.notifications,
                      size: bellSize,
                      color: bellColor,
                      shadows: open ? null : barScrimShadows,
                    ),
                  ),
                  if (unread > 0)
                    Positioned(
                      top: -0.5,
                      right: -0.5,
                      child: SpringValue(
                        from: 0.0,
                        value: 1.0,
                        spring: LiquidSprings.bouncy,
                        builder: (context, s, dot) => Transform.scale(
                          scale: s.clamp(0.0, 1.35),
                          child: dot,
                        ),
                        child: Container(
                          width: dotSize,
                          height: dotSize,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                            boxShadow: open
                                ? null
                                : const [
                                    BoxShadow(
                                      color: Color(0x70000000),
                                      blurRadius: 2.5,
                                      offset: Offset(0, 0.5),
                                    ),
                                  ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
