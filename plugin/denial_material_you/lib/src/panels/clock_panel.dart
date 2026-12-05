import 'dart:io';

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show
        ButtonM3E,
        ButtonM3ESize,
        ButtonM3EStyle,
        IconButtonM3E,
        IconButtonM3ESize,
        IconButtonM3EVariant;

import '../color/theme.dart';
import '../overlays/toast_overlay.dart' show notificationReplyHookProvider;
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import 'clock_math.dart';

/// Scans local XDG `.ics` calendars (`$XDG_DATA_HOME/calendars/**/*.ics` and
/// `~/.local/share/evolution/calendar/`) asynchronously — zero cloud bloat.
final localCalendarEventsProvider = FutureProvider<List<LocalCalendarEvent>>((
  ref,
) async {
  final env = Platform.environment;
  final home = env['HOME'];
  final dataHome = env['XDG_DATA_HOME'];
  final dataRoot = dataHome != null && dataHome.startsWith('/')
      ? dataHome
      : home != null && home.startsWith('/')
      ? '$home/.local/share'
      : null;
  if (dataRoot == null) return const [];

  final dirs = [
    Directory('$dataRoot/calendars'),
    Directory('$dataRoot/evolution/calendar'),
  ];
  final events = <LocalCalendarEvent>[];
  for (final dir in dirs) {
    if (!await dir.exists()) continue;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.toLowerCase().endsWith('.ics')) {
        continue;
      }
      try {
        final raw = await entity.readAsString();
        events.addAll(parseIcsContent(raw));
      } on FileSystemException {
        continue;
      }
    }
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return List.unmodifiable(events);
});

/// Clean Notifications & Calendar flyout:
/// - Variable `RobotoFlex` Day + Date header, DND pill, Clear all
/// - Grouped notification stacks (`24 px` outer / `8 px` inner corners,
///   `+N more` inline spring expand, swipe-to-dismiss, action buttons & inline
///   reply)
/// - 6-week Monday-first calendar + local `.ics` agenda dots & selected-day
///   agenda strip.
class ClockPanel extends ConsumerWidget {
  const ClockPanel({required this.handle, super.key});

  static const double width = 380;

  final FlyoutHandle handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final state = ref.watch(desktopNotificationsProvider);
    final controller = ref.read(desktopNotificationsProvider.notifier);
    final groups = state.groups;
    final clearable = groups.any((g) => g.clearable);
    final events = ref.watch(localCalendarEventsProvider).value ?? const [];

    return Padding(
      padding: const EdgeInsets.all(_pad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DateHeader(now: now),
          const SizedBox(height: _pad),
          _SectionTitle(
            label: 'Notifications',
            action: clearable
                ? ButtonM3E(
                    style: ButtonM3EStyle.text,
                    size: ButtonM3ESize.xs,
                    onPressed: controller.clearAll,
                    label: const Text('Clear all'),
                  )
                : null,
          ),
          Flexible(
            child: SpringHeight(
              spring: LiquidSprings.layout,
              child: groups.isEmpty
                  ? const _Tile(
                      position: _TilePosition.only,
                      child: SizedBox(
                        height: 56,
                        child: Center(child: _Muted('No notifications')),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        for (var i = 0; i < groups.length; i++) ...[
                          if (i > 0) const SizedBox(height: _joint),
                          _NotificationTile(
                            key: ValueKey(groups[i].key),
                            group: groups[i],
                            now: now,
                            position: _TilePosition.of(i, groups.length),
                            onOpen: (id) {
                              controller.invokeDefaultAction(id);
                              handle.close();
                            },
                            onAction: (id, key) {
                              controller.invokeAction(id, key);
                              handle.close();
                            },
                            onDismiss: groups[i].clearable
                                ? () => controller.dismissGroupFromHistory(
                                    groups[i].key,
                                  )
                                : null,
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: _pad),
          _MonthCard(today: now, events: events),
          const SizedBox(height: _joint),
          _Tile(
            position: _TilePosition.bottom,
            child: _DndRow(
              on: state.doNotDisturb,
              onChanged: controller.setDoNotDisturb,
            ),
          ),
        ],
      ),
    );
  }
}

const double _pad = 16;
const double _joint = 3;
const double _outer = 24;
const double _inner = 8;

/// Tiles in a run join with `8 px` inner corners and `24 px` outer corners.
enum _TilePosition {
  only,
  top,
  middle,
  bottom;

  static _TilePosition of(int index, int count) {
    if (count == 1) return only;
    if (index == 0) return top;
    if (index == count - 1) return bottom;
    return middle;
  }

  BorderRadius get radius {
    final top = this == only || this == _TilePosition.top ? _outer : _inner;
    final bottom = this == only || this == _TilePosition.bottom
        ? _outer
        : _inner;
    return BorderRadius.vertical(
      top: Radius.circular(top),
      bottom: Radius.circular(bottom),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.position, required this.child, this.onTap});

  final _TilePosition position;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<MaterialYouTokens>();
    final scheme = Theme.of(context).colorScheme;
    final fill =
        tokens?.glassCardFill ?? scheme.onSurface.withValues(alpha: 0.08);
    final hover =
        tokens?.glassTileHoverFill ?? scheme.onSurface.withValues(alpha: 0.14);
    return Material(
      color: fill,
      borderRadius: position.radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: hover.withValues(alpha: (hover.a - fill.a).clamp(0.0, 1.0)),
        splashFactory: NoSplash.splashFactory,
        child: child,
      ),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.now});
  final DateTime now;

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _days[now.weekday - 1],
            style: text.titleSmall?.copyWith(color: scheme.primary),
          ),
          const SizedBox(height: 2),
          Text(
            '${now.day} ${monthNames[now.month - 1]}',
            style: text.headlineMedium?.copyWith(
              color: scheme.onSurface,
              height: 1.1,
              fontVariations: const [
                FontVariation('wght', 480),
                FontVariation('wdth', 108),
                FontVariation('opsz', 36),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label, this.action});
  final String label;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              label,
              style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _NotificationTile extends ConsumerStatefulWidget {
  const _NotificationTile({
    required this.group,
    required this.now,
    required this.position,
    required this.onOpen,
    required this.onAction,
    required this.onDismiss,
    super.key,
  });

  final DesktopNotificationGroup group;
  final DateTime now;
  final _TilePosition position;
  final ValueChanged<int> onOpen;
  final void Function(int id, String key) onAction;
  final VoidCallback? onDismiss;

  @override
  ConsumerState<_NotificationTile> createState() => _NotificationTileState();
}

class _NotificationTileState extends ConsumerState<_NotificationTile> {
  final _replyController = TextEditingController();
  var _hover = false;
  var _expanded = false;
  var _replyOpen = false;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _sendReply(int id) {
    final value = _replyController.text.trim();
    if (value.isEmpty) return;
    ref.read(notificationReplyHookProvider)?.call(id, value);
    widget.onAction(id, 'inline-reply');
    _replyController.clear();
    setState(() => _replyOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final group = widget.group;
    final n = group.newest.notification;
    final others = group.members.skip(1).toList(growable: false);
    final app = n.appName.trim().isEmpty ? 'App' : n.appName.trim();
    final iconKey = n.desktopEntry.isNotEmpty ? n.desktopEntry : app;
    final title = n.summary.trim().isNotEmpty ? n.summary.trim() : app;
    final body = n.body.trim();
    final time = n.timeMs > 0
        ? formatNotificationTimestamp(
            DateTime.fromMillisecondsSinceEpoch(n.timeMs),
            widget.now,
          )
        : '';
    final actions = [
      for (final a in n.actions)
        if (a.key != 'default') a,
    ].take(3).toList(growable: false);

    Widget content = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: _Tile(
        position: widget.position,
        onTap: () => widget.onOpen(n.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: 32,
                    child: services.buildApplicationIcon(context, iconKey),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          time.isEmpty ? app : '$app · $time',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                        if (body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: _hover && widget.onDismiss != null
                        ? Squash(
                            child: IconButtonM3E(
                              tooltip: 'Dismiss',
                              size: IconButtonM3ESize.xs,
                              variant: IconButtonM3EVariant.tonal,
                              onPressed: widget.onDismiss,
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          )
                        : group.unread
                        ? Center(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
              SpringHeight(
                spring: LiquidSprings.layout,
                child: _expanded && others.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(
                          left: 46,
                          top: 8,
                          right: 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final record in others)
                              InkWell(
                                splashFactory: NoSplash.splashFactory,
                                onTap: () =>
                                    widget.onOpen(record.notification.id),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          record.notification.summary.isNotEmpty
                                              ? record.notification.summary
                                              : record.notification.body,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.bodySmall?.copyWith(
                                            color: scheme.onSurface,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        formatNotificationTimestamp(
                                          DateTime.fromMillisecondsSinceEpoch(
                                            record.notification.timeMs,
                                          ),
                                          widget.now,
                                        ),
                                        style: text.labelSmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (others.isNotEmpty || actions.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 46, right: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final action in actions)
                        ButtonM3E(
                          style: isPrimaryActionKey(action.key, action.label)
                              ? ButtonM3EStyle.tonal
                              : ButtonM3EStyle.text,
                          size: ButtonM3ESize.xs,
                          onPressed: () {
                            if (isReplyActionKey(action.key, action.label)) {
                              setState(() => _replyOpen = !_replyOpen);
                            } else {
                              widget.onAction(n.id, action.key);
                            }
                          },
                          label: Text(action.label),
                        ),
                      if (others.isNotEmpty)
                        ButtonM3E(
                          style: ButtonM3EStyle.text,
                          size: ButtonM3ESize.xs,
                          onPressed: () =>
                              setState(() => _expanded = !_expanded),
                          label: Text(
                            _expanded ? 'Show less' : '+${others.length} more',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              SpringHeight(
                spring: LiquidSprings.layout,
                child: _replyOpen
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(46, 8, 8, 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _replyController,
                                onSubmitted: (_) => _sendReply(n.id),
                                style: text.bodySmall,
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: 'Reply…',
                                  filled: true,
                                  fillColor: scheme.onSurface.withValues(
                                    alpha: 0.08,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButtonM3E(
                              tooltip: 'Send reply',
                              size: IconButtonM3ESize.xs,
                              variant: IconButtonM3EVariant.filled,
                              onPressed: () => _sendReply(n.id),
                              icon: const Icon(Icons.send_rounded, size: 16),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.onDismiss == null) return content;
    return Dismissible(
      key: ValueKey('dismiss-${group.key}'),
      direction: DismissDirection.startToEnd,
      onDismissed: (_) => widget.onDismiss?.call(),
      child: content,
    );
  }
}

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class _MonthCard extends StatefulWidget {
  const _MonthCard({required this.today, required this.events});

  final DateTime today;
  final List<LocalCalendarEvent> events;

  @override
  State<_MonthCard> createState() => _MonthCardState();
}

class _MonthCardState extends State<_MonthCard> {
  late DateTime _month = DateTime(widget.today.year, widget.today.month);
  late DateTime _selected = DateTime(
    widget.today.year,
    widget.today.month,
    widget.today.day,
  );

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final cells = buildMonthGrid(_month, widget.today);
    final away =
        _month.year != widget.today.year || _month.month != widget.today.month;
    final dayEvents = eventsOnDay(widget.events, _selected);

    return _Tile(
      position: _TilePosition.top,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: away
                        ? () => setState(() {
                            _month = DateTime(
                              widget.today.year,
                              widget.today.month,
                            );
                            _selected = DateTime(
                              widget.today.year,
                              widget.today.month,
                              widget.today.day,
                            );
                          })
                        : null,
                    child: Text(
                      '${monthNames[_month.month - 1]} ${_month.year}',
                      style: text.titleSmall?.copyWith(color: scheme.onSurface),
                    ),
                  ),
                ),
                if (away)
                  ButtonM3E(
                    style: ButtonM3EStyle.text,
                    size: ButtonM3ESize.xs,
                    onPressed: () => setState(() {
                      _month = DateTime(widget.today.year, widget.today.month);
                      _selected = DateTime(
                        widget.today.year,
                        widget.today.month,
                        widget.today.day,
                      );
                    }),
                    label: const Text('Today'),
                  ),
                IconButtonM3E(
                  tooltip: 'Previous month',
                  size: IconButtonM3ESize.sm,
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                IconButtonM3E(
                  tooltip: 'Next month',
                  size: IconButtonM3ESize.sm,
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                        Expanded(
                          child: SizedBox(
                            height: 28,
                            child: Center(
                              child: Text(
                                d,
                                style: text.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (var r = 0; r < 6; r++)
                    Row(
                      children: [
                        for (final cell in cells.sublist(r * 7, r * 7 + 7))
                          Expanded(
                            child: _DayCell(
                              cell: cell,
                              selected: isSameCalendarDay(cell.date, _selected),
                              hasEvents: widget.events.any(
                                (e) => isSameCalendarDay(e.start, cell.date),
                              ),
                              onTap: () =>
                                  setState(() => _selected = cell.date),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            if (dayEvents.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final ev in dayEvents.take(3))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              ev.timeLabel,
                              style: text.labelSmall?.copyWith(
                                color: scheme.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                ev.summary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.cell,
    required this.selected,
    required this.hasEvents,
    required this.onTap,
  });

  final MonthGridDay cell;
  final bool selected;
  final bool hasEvents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final color = cell.isToday
        ? scheme.onPrimary
        : cell.inMonth
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.32);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 36,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: cell.isToday
                    ? BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      )
                    : selected
                    ? BoxDecoration(
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.65),
                          width: 1.2,
                        ),
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  '${cell.date.day}',
                  style: text.bodyMedium?.copyWith(
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontVariations: cell.isToday
                        ? const [FontVariation('wght', 650)]
                        : null,
                  ),
                ),
              ),
              if (hasEvents)
                Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    color: cell.isToday ? scheme.primary : scheme.tertiary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DndRow extends StatelessWidget {
  const _DndRow({required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      splashFactory: NoSplash.splashFactory,
      onTap: () => onChanged(!on),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Row(
          children: [
            Icon(
              on
                  ? Icons.do_not_disturb_on_rounded
                  : Icons.do_not_disturb_off_outlined,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Do not disturb',
                style: text.bodyLarge?.copyWith(color: scheme.onSurface),
              ),
            ),
            Switch(value: on, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
