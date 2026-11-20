import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../panels/calendar_panel.dart';
import '../widgets/flyout.dart';
import 'bar_button.dart';

/// Date and time. It opens the calendar with notifications under it; the
/// number of unread notifications rides on the pill.
class ClockPill extends ConsumerWidget {
  const ClockPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final bounds = ref.watch(services.monitorBounds(monitorId));
    final unread = ref.watch(
      desktopNotificationsProvider.select((s) => s.unreadCount),
    );
    final dnd = ref.watch(
      desktopNotificationsProvider.select((s) => s.doNotDisturb),
    );
    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final time = strings.time(now);
    final date = strings.shortDate(now);

    return BarFlyout(
      size: const Size(360, 860),
      monitorBounds: bounds,
      debugLabel: 'Material You calendar',
      contentBuilder: (context, handle) => CalendarPanel(handle: handle),
      anchorBuilder: (context, open, toggle) => BarButton(
        selected: open,
        onPressed: toggle,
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
                    : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Text(time),
            if (unread > 0) ...[
              const SizedBox(width: 8),
              Badge.count(
                count: unread,
                backgroundColor: scheme.tertiary,
                textColor: scheme.onTertiary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
