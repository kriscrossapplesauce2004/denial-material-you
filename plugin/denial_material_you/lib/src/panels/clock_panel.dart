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
import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import 'hub_helpers.dart';

/// What the clock opens: today's date, notifications, the month and
/// Do not disturb. One column of glass tiles on a 16 px grid.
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
                            onOpen: () {
                              controller.invokeDefaultAction(
                                groups[i].newest.notification.id,
                              );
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
          _MonthCard(today: now),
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

/// Tiles in a run join with small inner corners and big outer ones.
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
        hoverColor: hover.withValues(alpha: hover.a - fill.a),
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

class _NotificationTile extends StatefulWidget {
  const _NotificationTile({
    required this.group,
    required this.now,
    required this.position,
    required this.onOpen,
    required this.onDismiss,
    super.key,
  });

  final DesktopNotificationGroup group;
  final DateTime now;
  final _TilePosition position;
  final VoidCallback onOpen;
  final VoidCallback? onDismiss;

  @override
  State<_NotificationTile> createState() => _NotificationTileState();
}

class _NotificationTileState extends State<_NotificationTile> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final group = widget.group;
    final n = group.newest.notification;
    final app = n.appName.trim().isEmpty ? 'App' : n.appName.trim();
    final iconKey = n.desktopEntry.isNotEmpty ? n.desktopEntry : app;
    final title = n.summary.trim().isNotEmpty ? n.summary.trim() : app;
    final body = n.body.trim();
    final more = group.members.length - 1;
    final time = n.timeMs > 0
        ? formatHubTimestamp(
            DateTime.fromMillisecondsSinceEpoch(n.timeMs),
            widget.now,
          )
        : '';

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: _Tile(
        position: widget.position,
        onTap: widget.onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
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
                      style: text.titleSmall?.copyWith(color: scheme.onSurface),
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
                    if (more > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        more == 1 ? '1 more' : '$more more',
                        style: text.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // One fixed 32 px slot: the unread dot at rest, close on hover.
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
        ),
      ),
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
  const _MonthCard({required this.today});
  final DateTime today;

  @override
  State<_MonthCard> createState() => _MonthCardState();
}

class _MonthCardState extends State<_MonthCard> {
  late DateTime _month = DateTime(widget.today.year, widget.today.month);

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final cells = buildMonthGrid(_month, widget.today);
    final away =
        _month.year != widget.today.year || _month.month != widget.today.month;
    // Drop a trailing week that is all next month: five rows when they fit.
    final rows = cells.sublist(35).every((c) => !c.inMonth) ? 5 : 6;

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
                        ? () => setState(
                            () => _month = DateTime(
                              widget.today.year,
                              widget.today.month,
                            ),
                          )
                        : null,
                    child: Text(
                      '${monthNames[_month.month - 1]} ${_month.year}',
                      style: text.titleSmall?.copyWith(color: scheme.onSurface),
                    ),
                  ),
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
                  for (var r = 0; r < rows; r++)
                    Row(
                      children: [
                        for (final cell in cells.sublist(r * 7, r * 7 + 7))
                          Expanded(child: _DayCell(cell: cell)),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.cell});
  final MonthGridDay cell;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final color = cell.isToday
        ? scheme.onPrimary
        : cell.inMonth
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.32);
    return SizedBox(
      height: 36,
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: cell.isToday
              ? BoxDecoration(color: scheme.primary, shape: BoxShape.circle)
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
