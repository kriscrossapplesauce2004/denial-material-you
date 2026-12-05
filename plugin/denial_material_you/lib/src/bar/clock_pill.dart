import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../panels/clock_panel.dart';
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import 'bar_button.dart';

/// Date and time. A dot says there are unread notifications. Opens the
/// clock panel: notifications, the month and Do not disturb.
class ClockPill extends ConsumerStatefulWidget {
  const ClockPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<ClockPill> createState() => _ClockPillState();
}

class _ClockPillState extends ConsumerState<ClockPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ping = AnimationController.unbounded(
    vsync: this,
  );
  int _lastUnread = 0;

  @override
  void dispose() {
    _ping.dispose();
    super.dispose();
  }

  void _triggerPing() {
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

    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final time = strings.time(now);
    final date = strings.shortDate(now);

    return BarFlyout(
      actionKey: 'notifications',
      size: const Size(ClockPanel.width, 1400),
      monitorBounds: bounds,
      debugLabel: 'Material You notifications and calendar',
      contentBuilder: (context, handle) => ClockPanel(handle: handle),
      anchorBuilder: (context, open, toggle) => BarButton(
        selected: open,
        onPressed: toggle,
        padding: EdgeInsets.only(left: 12, right: unread > 0 ? 10 : 12),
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
            const SizedBox(width: 6),
            Text(
              time,
              style: const TextStyle(
                fontVariations: [FontVariation('wght', 600)],
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            if (unread > 0) ...[
              const SizedBox(width: 8),
              AnimatedBuilder(
                animation: _ping,
                builder: (context, child) {
                  final v = _ping.value;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(
                      1 + 0.32 * v,
                      (1 - 0.30 * v).clamp(0.5, 1.4),
                      1,
                    ),
                    child: child,
                  );
                },
                child: _UnreadDot(open: open),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Unread notifications, as one dot in the scheme's primary.
class _UnreadDot extends StatelessWidget {
  const _UnreadDot({required this.open});
  final bool open;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: open ? scheme.onSecondaryContainer : scheme.primary,
        shape: BoxShape.circle,
      ),
    );
  }
}
