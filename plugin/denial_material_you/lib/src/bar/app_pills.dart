import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'app_signals.dart';
import 'bar.dart';
import 'bar_button.dart';

/// Session-local order: the first sighting places an app; focus changes never
/// reorder the row. Closed apps are forgotten.
class _AppOrder {
  final _keys = <String>[];
  final _windows = <String, List<int>>{};

  List<(String, List<ApplicationWindow>)> update(
    List<ApplicationWindow> windows,
  ) {
    final byId = {for (final w in windows) w.id: w};
    final keyOf = {
      for (final w in windows)
        w.id: w.appId.trim().isEmpty
            ? 'window:${w.id}'
            : 'app:${normalizeAppId(w.appId)}',
    };
    for (final entry in _windows.entries) {
      entry.value.removeWhere((id) => keyOf[id] != entry.key);
    }
    _windows.removeWhere((_, ids) => ids.isEmpty);
    for (final MapEntry(key: id, value: key) in keyOf.entries) {
      final ids = _windows.putIfAbsent(key, () => []);
      if (!ids.contains(id)) ids.add(id);
    }
    _keys.removeWhere((key) => !_windows.containsKey(key));
    for (final key in _windows.keys) {
      if (!_keys.contains(key)) _keys.add(key);
    }
    return [
      for (final key in _keys)
        (key, [for (final id in _windows[key]!) byId[id]!]),
    ];
  }
}

/// The open apps, one pill per app. The focused app's pill opens out to show
/// its window title. An app with a job running fills its pill as the job
/// goes; one with an unread notification wears a dot.
class AppPills extends ConsumerStatefulWidget {
  const AppPills({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<AppPills> createState() => _AppPillsState();
}

class _AppPillsState extends ConsumerState<AppPills> {
  final _order = _AppOrder();

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final windows = ref.watch(services.windows(widget.monitorId));
    final signals = ref.watch(appSignalsProvider);
    final groups = _order.update(windows);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (key, group) in groups)
            Padding(
              key: ValueKey(key),
              padding: const EdgeInsets.only(right: 2),
              child: _AppPill(
                windows: group,
                signal: signalFor(signals, group.first.appId),
                monitorId: widget.monitorId,
              ),
            ),
        ],
      ),
    );
  }
}

class _AppPill extends StatefulWidget {
  const _AppPill({
    required this.windows,
    required this.signal,
    required this.monitorId,
  });

  final List<ApplicationWindow> windows;
  final AppSignal? signal;
  final int monitorId;

  @override
  State<_AppPill> createState() => _AppPillState();
}

class _AppPillState extends State<_AppPill> {
  final _menu = MenuController();
  var _next = 0;

  /// The focused window as the press began. Pressing the bar can move focus
  /// before the tap lands, so the decision uses what the user saw.
  ApplicationWindow? _focusAtPress;

  ApplicationWindow? get _focused {
    for (final w in widget.windows) {
      if (w.active) return w;
    }
    return null;
  }

  void _press(ShellServices services) {
    final focused = _focusAtPress ?? _focused;
    _focusAtPress = null;
    final windows = widget.windows;
    if (focused != null && windows.length == 1) {
      services.minimizeWindow(focused.id);
      return;
    }
    if (focused != null) {
      // Several windows: each press brings up the next one.
      final index = windows.indexOf(focused);
      services.activateWindow(windows[(index + 1) % windows.length].id);
      return;
    }
    final visible = windows.where((w) => !w.minimized).toList();
    final pick = visible.isNotEmpty
        ? visible.first
        : windows[_next++ % windows.length];
    services.activateWindow(pick.id);
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final focused = _focused;
    final first = widget.windows.first;
    final title = (focused ?? first).title.trim();
    final allMinimized = widget.windows.every((w) => w.minimized);
    final progress = widget.signal?.progress;
    final needsYou = widget.signal?.needsYou ?? false;

    Widget icon = SizedBox.square(
      dimension: metrics.icon + 2,
      child: services.buildApplicationIcon(context, first.appId),
    );
    if (allMinimized) icon = Opacity(opacity: 0.55, child: icon);
    if (needsYou) {
      icon = Badge(
        smallSize: 7,
        backgroundColor: scheme.tertiary,
        alignment: AlignmentDirectional.topEnd,
        offset: const Offset(2, -2),
        child: icon,
      );
    }

    final pill = BarButton(
      selected: focused != null,
      label: [
        title.isEmpty ? first.appId : title,
        if (widget.windows.length > 1) '${widget.windows.length} windows',
        if (progress != null) '${(progress * 100).round()}%',
        if (needsYou) 'unread notification',
      ].join(', '),
      tooltip: focused == null && title.isNotEmpty ? title : null,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      onPressed: () => _press(services),
      onSecondaryTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
      fill: progress == null
          ? null
          : SpringValue(
              value: progress,
              from: 0,
              spring: LiquidSprings.level,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v.clamp(0.0, 1.0),
                child: ColoredBox(
                  color: scheme.primary.withValues(
                    alpha: focused != null ? 0.32 : 0.24,
                  ),
                ),
              ),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          // The title opens out on a spring when the app takes focus.
          SpringValue(
            value: focused != null && title.isNotEmpty ? 1 : 0,
            spring: LiquidSprings.slide,
            builder: (context, t, child) => t <= 0.01
                ? const SizedBox.shrink()
                : ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: t.clamp(0.0, 1.0),
                      child: child,
                    ),
                  ),
            child: Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(title),
              ),
            ),
          ),
        ],
      ),
    );

    return Listener(
      onPointerDown: (_) => _focusAtPress = _focused,
      child: MenuAnchor(
        controller: _menu,
        menuChildren: shellMenu('App pill menu', [
          for (final w in widget.windows)
            MenuItemButton(
              leadingIcon: Icon(
                w.active
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
              ),
              onPressed: () => services.activateWindow(w.id),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: Text(
                  w.title.trim().isEmpty ? w.appId : w.title,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          if (widget.windows.any((w) => !w.minimized)) ...[
            const Divider(height: 9),
            MenuItemButton(
              leadingIcon: const Icon(Icons.minimize_rounded, size: 18),
              onPressed: () {
                for (final w in widget.windows) {
                  if (!w.minimized) services.minimizeWindow(w.id);
                }
              },
              child: Text(
                widget.windows.length > 1 ? 'Minimise all' : 'Minimise',
              ),
            ),
          ],
        ]),
        child: pill,
      ),
    );
  }
}
