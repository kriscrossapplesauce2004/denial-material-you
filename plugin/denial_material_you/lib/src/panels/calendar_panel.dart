import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/flyout.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  'Sunday',
];

/// Side gutter shared by every row so the header, grid, section titles and
/// footer all start on the same edge.
const _gutter = 16.0;

String _ago(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes} min';
  if (d.inDays < 1) return '${d.inHours} h';
  return '${d.inDays} d';
}

/// Today, a month to browse, and notifications. Whatever was unread when the
/// panel opened counts as read once it closes. Sizes to its content; only the
/// notification list scrolls.
class CalendarPanel extends ConsumerStatefulWidget {
  const CalendarPanel({required this.handle, super.key});

  final FlyoutHandle handle;

  @override
  ConsumerState<CalendarPanel> createState() => _CalendarPanelState();
}

class _CalendarPanelState extends ConsumerState<CalendarPanel> {
  late final DesktopNotificationsController _notifications = ref.read(
    desktopNotificationsProvider.notifier,
  );

  @override
  void dispose() {
    _notifications.markAllRead();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final state = ref.watch(desktopNotificationsProvider);
    final groups = state.groups;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(_gutter + 4, 16, _gutter, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _days[now.weekday - 1],
                style: text.titleSmall?.copyWith(color: scheme.primary),
              ),
              Text(
                '${now.day} ${_months[now.month - 1]}',
                style: text.headlineMedium,
              ),
            ],
          ),
        ),
        _MonthGrid(today: DateTime(now.year, now.month, now.day)),
        const Divider(height: 1, indent: _gutter, endIndent: _gutter),
        Padding(
          padding: const EdgeInsets.fromLTRB(_gutter + 4, 12, _gutter, 8),
          child: Text(
            'Notifications',
            style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(_gutter + 4, 4, _gutter, 12),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Text(
                  'No notifications',
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, i) => _NotificationCard(
                key: ValueKey(groups[i].key),
                group: groups[i],
                now: now,
                controller: _notifications,
                onOpened: widget.handle.close,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(_gutter + 4, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text('Do not disturb', style: text.bodyMedium),
                      ),
                      const SizedBox(width: 12),
                      Switch(
                        value: state.doNotDisturb,
                        onChanged: _notifications.setDoNotDisturb,
                      ),
                    ],
                  ),
                ),
              ),
              if (groups.any((g) => g.clearable))
                TextButton(
                  onPressed: _notifications.clearAll,
                  child: const Text('Clear all'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A Monday-first month on a strict seven-column grid. Always six weeks, so
/// the panel keeps its height while browsing.
class _MonthGrid extends StatefulWidget {
  const _MonthGrid({required this.today});

  final DateTime today;

  @override
  State<_MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<_MonthGrid> {
  late DateTime _month = DateTime(widget.today.year, widget.today.month);

  bool get _away =>
      _month.year != widget.today.year || _month.month != widget.today.month;

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(_month.year, _month.month);
    final start = first.subtract(Duration(days: first.weekday - 1));

    Widget row(List<Widget> cells) =>
        Row(children: [for (final c in cells) Expanded(child: c)]);

    return Padding(
      padding: const EdgeInsets.fromLTRB(_gutter - 4, 4, _gutter - 4, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_months[_month.month - 1]} ${_month.year}',
                    style: text.titleSmall,
                  ),
                ),
                if (_away)
                  TextButton(
                    onPressed: () => setState(
                      () => _month = DateTime(
                        widget.today.year,
                        widget.today.month,
                      ),
                    ),
                    child: const Text('Today'),
                  ),
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          row([
            for (final d in _days)
              SizedBox(
                height: 32,
                child: Center(
                  child: Text(
                    d.substring(0, 1),
                    style: text.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ]),
          for (var week = 0; week < 6; week++)
            row([
              for (var i = 0; i < 7; i++)
                _DayCell(
                  // Calendar arithmetic, not Duration, so DST never skips.
                  day: DateTime(
                    start.year,
                    start.month,
                    start.day + week * 7 + i,
                  ),
                  month: _month.month,
                  today: widget.today,
                ),
            ]),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.month, required this.today});

  final DateTime day;
  final int month;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isToday = day == today;
    final inMonth = day.month == month;
    return SizedBox(
      height: 40,
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: isToday
              ? BoxDecoration(color: scheme.primary, shape: BoxShape.circle)
              : null,
          child: Text(
            '${day.day}',
            style: text.bodyMedium?.copyWith(
              color: isToday
                  ? scheme.onPrimary
                  : inMonth
                  ? scheme.onSurface
                  : scheme.onSurface.withValues(alpha: 0.38),
              fontWeight: isToday ? FontWeight.w600 : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatefulWidget {
  const _NotificationCard({
    required this.group,
    required this.now,
    required this.controller,
    required this.onOpened,
    super.key,
  });

  final DesktopNotificationGroup group;
  final DateTime now;
  final DesktopNotificationsController controller;
  final VoidCallback onOpened;

  @override
  State<_NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<_NotificationCard> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final controller = widget.controller;
    final services = ShellServicesScope.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final n = group.newest.notification;
    final appKey = n.desktopEntry.isNotEmpty ? n.desktopEntry : n.appName;
    final others = group.members.skip(1).toList();
    final muted = text.labelMedium?.copyWith(color: scheme.onSurfaceVariant);

    void open(int id) {
      controller.invokeDefaultAction(id);
      widget.onOpened();
    }

    final card = Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => open(n.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: 32,
                    child: services.buildApplicationIcon(context, appKey),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                n.appName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted,
                              ),
                            ),
                            Text(
                              ' · ${_ago(DateTime.fromMillisecondsSinceEpoch(n.timeMs), widget.now)}',
                              style: muted,
                            ),
                            if (group.unread) ...[
                              const SizedBox(width: 6),
                              Badge(
                                smallSize: 6,
                                backgroundColor: scheme.primary,
                              ),
                            ],
                          ],
                        ),
                        if (n.summary.isNotEmpty)
                          Text(
                            n.summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall,
                          ),
                        if (n.body.isNotEmpty)
                          Text(
                            n.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        if (n.hasProgress)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, right: 8),
                            child: LinearProgressIndicator(
                              value: (n.progress / 100).clamp(0.0, 1.0),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (group.clearable)
                    IconButton(
                      tooltip: 'Dismiss',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      onPressed: () =>
                          controller.dismissGroupFromHistory(group.key),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
          ),
          if (_expanded)
            for (final record in others)
              InkWell(
                onTap: () => open(record.notification.id),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(56, 6, 16, 6),
                  child: _MemberLine(record: record, now: widget.now),
                ),
              ),
          if (others.isNotEmpty || _actions(n).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(48, 0, 8, 4),
              child: Wrap(
                spacing: 4,
                children: [
                  for (final action in _actions(n))
                    TextButton(
                      onPressed: () {
                        controller.invokeAction(n.id, action.key);
                        widget.onOpened();
                      },
                      child: Text(action.label),
                    ),
                  if (others.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      icon: Icon(
                        _expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                      ),
                      label: Text(
                        _expanded ? 'Show less' : '${others.length} more',
                      ),
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: 4),
        ],
      ),
    );
    if (!group.clearable) return card;
    return Dismissible(
      key: ValueKey('dismiss-${group.key}'),
      onDismissed: (_) => controller.dismissGroupFromHistory(group.key),
      child: card,
    );
  }

  static List<DesktopNotificationAction> _actions(DesktopNotification n) => [
    for (final a in n.actions)
      if (a.key != 'default') a,
  ].take(3).toList();
}

class _MemberLine extends StatelessWidget {
  const _MemberLine({required this.record, required this.now});

  final DesktopNotificationRecord record;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final n = record.notification;
    final title = n.summary.isNotEmpty ? n.summary : n.body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium,
              ),
              if (n.summary.isNotEmpty && n.body.isNotEmpty)
                Text(
                  n.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _ago(DateTime.fromMillisecondsSinceEpoch(n.timeMs), now),
          style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
