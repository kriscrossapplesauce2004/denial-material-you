import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../panels/clock_math.dart';
import '../panels/clock_panel.dart';
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import 'bar_button.dart';

/// Top-bar Clock Pill:
/// - Tabular `EEE d MMM  HH:mm` readout
/// - Subtle `• N` unread badge in `primary` pill when `unread > 0` (hidden when
///   `0`, zero Hub sender avatars)
/// - Exposes [ClockPill.ping], [ClockPill.centerOf], and [ClockPill.isOpenFor]
///   so `ToastOverlay` folds toasts directly into the pill center and triggers
///   its spring squash impact.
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
    final now = ref.watch(services.clock).value ?? DateTime.now();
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

    final scheme = Theme.of(context).colorScheme;
    final date = formatBarClockDate(now);
    final time = formatBarClockTime(now);

    return BarFlyout(
      actionKey: 'notifications',
      size: const Size(ClockPanel.width, 1400),
      monitorBounds: bounds,
      debugLabel: 'Material You notifications and calendar',
      contentBuilder: (context, handle) => ClockPanel(handle: handle),
      anchorBuilder: (context, open, toggle) {
        _isOpen = open;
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
              onPressed: toggle,
              padding: EdgeInsets.only(left: 12, right: unread > 0 ? 8 : 12),
              label: [
                '$date, $time',
                if (unread > 0) '$unread unread notifications',
                if (dnd) 'Do not disturb is on',
              ].join(', '),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dnd) ...[
                    const Icon(Icons.do_not_disturb_on_rounded),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    date,
                    style: TextStyle(
                      color: open
                          ? scheme.onSecondaryContainer
                          : scheme.onSurface.withValues(alpha: 0.90),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    time,
                    style: const TextStyle(
                      fontVariations: [FontVariation('wght', 600)],
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (unread > 0) ...[
                    const SizedBox(width: 8),
                    _UnreadCountPill(count: unread, open: open),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Subtle `• N` unread count pill in `primary` (hidden when `0`).
class _UnreadCountPill extends StatelessWidget {
  const _UnreadCountPill({required this.count, required this.open});

  final int count;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = open ? scheme.onSecondaryContainer : scheme.primary;
    final fg = open ? scheme.secondaryContainer : scheme.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        count > 99 ? '• 99+' : '• $count',
        style: TextStyle(
          fontSize: 11,
          height: 1.1,
          color: fg,
          fontVariations: const [FontVariation('wght', 700)],
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
