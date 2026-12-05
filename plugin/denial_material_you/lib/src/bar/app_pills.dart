import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'app_signals.dart';
import 'bar.dart';
import 'bar_button.dart';
import 'bar_math.dart';

/// The open apps, one sleek translucent pill per app in the center zone of the
/// top bar. The focused app smoothly stretches out on a spring to show
/// `App · Window Title` (e.g. `Music · Night Swim`).
///
/// Supports inline spring progress fill (e.g. file copy), a primary unread
/// indicator dot, and a tertiary/error attention badge (`appSignalsProvider`).
/// Minimized apps dim via `ColorFiltered` alpha matrix (never `Opacity`).
class AppPills extends ConsumerStatefulWidget {
  const AppPills({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<AppPills> createState() => _AppPillsState();
}

class _AppPillsState extends ConsumerState<AppPills> {
  final _order = AppPillOrder<ApplicationWindow>();

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final windows = ref.watch(services.windows(widget.monitorId));
    final apps = ref.watch(services.applications);
    final signals = ref.watch(appSignalsProvider);
    final groups = _order.update(
      windows,
      idOf: (w) => w.id,
      appIdOf: (w) => w.appId,
    );
    if (groups.isEmpty) return const SizedBox.shrink();

    final namesByAppId = <String, String>{};
    for (final app in apps) {
      final normApp = normalizeBarAppId(app.appId);
      if (normApp.isNotEmpty) namesByAppId[normApp] = app.name;
      for (final winId in app.windowAppIds) {
        final normWin = normalizeBarAppId(winId);
        if (normWin.isNotEmpty) namesByAppId[normWin] = app.name;
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < groups.length; i++)
            Padding(
              key: ValueKey(groups[i].$1),
              padding: EdgeInsets.only(right: i == groups.length - 1 ? 0 : 4),
              child: _AppPill(
                windows: groups[i].$2,
                catalogName:
                    namesByAppId[normalizeBarAppId(groups[i].$2.first.appId)],
                signal: signalFor(signals, groups[i].$2.first.appId),
                monitorId: widget.monitorId,
              ),
            ),
        ],
      ),
    );
  }
}

class _AppPill extends ConsumerStatefulWidget {
  const _AppPill({
    required this.windows,
    required this.catalogName,
    required this.signal,
    required this.monitorId,
  });

  final List<ApplicationWindow> windows;
  final String? catalogName;
  final AppSignal? signal;
  final int monitorId;

  @override
  ConsumerState<_AppPill> createState() => _AppPillState();
}

class _AppPillState extends ConsumerState<_AppPill> {
  final _menu = MenuController();
  var _next = 0;
  Timer? _hoverTimer;
  VoidCallback? _releaseEmphasis;

  /// The focused window as the press began. Pressing the bar can move focus
  /// before the tap lands, so the decision uses what the user saw.
  ApplicationWindow? _focusAtPress;

  ApplicationWindow? get _focused {
    for (final w in widget.windows) {
      if (w.active && !w.minimized) return w;
    }
    return null;
  }

  ApplicationWindow? get _emphasisTarget {
    final focused = _focused;
    if (focused != null && !focused.minimized) return focused;
    for (final w in widget.windows) {
      if (!w.minimized) return w;
    }
    return null;
  }

  void _clearEmphasis() {
    _hoverTimer?.cancel();
    _hoverTimer = null;
    _releaseEmphasis?.call();
    _releaseEmphasis = null;
  }

  void _scheduleEmphasis(ShellServices services) {
    _hoverTimer?.cancel();
    final target = _emphasisTarget;
    if (target == null || _menu.isOpen) return;
    _hoverTimer = Timer(const Duration(milliseconds: 180), () {
      if (!mounted || _menu.isOpen) return;
      _releaseEmphasis?.call();
      _releaseEmphasis = services.emphasizeWindow(
        target.id,
        monitorId: widget.monitorId,
      );
    });
  }

  @override
  void dispose() {
    _clearEmphasis();
    super.dispose();
  }

  void _press(ShellServices services) {
    _clearEmphasis();
    final focused = _focusAtPress ?? _focused;
    _focusAtPress = null;
    final windows = widget.windows;
    if (focused != null && windows.length == 1) {
      services.minimizeWindow(focused.id);
      return;
    }
    if (focused != null) {
      // Several windows: each press cycles to the next one.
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
    final shellState = ref.watch(shellControllerProvider);
    final focused = _focused;
    final first = widget.windows.first;
    final activeOrFirst = focused ?? first;
    final appName = formatAppDisplayName(
      catalogName: widget.catalogName,
      appId: first.appId,
      windowTitle: activeOrFirst.title,
    );
    final expandedLabel = formatFocusedAppPillLabel(
      appName: appName,
      windowTitle: activeOrFirst.title,
      fallbackAppId: first.appId,
    );
    final allMinimized = widget.windows.every((w) => w.minimized);
    final progress = widget.signal?.progress;
    final needsAttention = widget.signal?.needsAttention ?? false;
    final hasUnread = widget.signal?.hasUnread ?? false;
    final critical = widget.signal?.hasCritical ?? false;

    Widget icon = SizedBox.square(
      dimension: metrics.icon + 4,
      child: services.buildApplicationIcon(context, first.appId),
    );
    if (allMinimized) {
      icon = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          1, 0, 0, 0, 0, //
          0, 1, 0, 0, 0, //
          0, 0, 1, 0, 0, //
          0, 0, 0, 0.55, 0, //
        ]),
        child: icon,
      );
    }

    final isFocused = focused != null;
    final pill = BarButton(
      surface: isFocused ? BarButtonSurface.focused : BarButtonSurface.bare,
      minWidth: metrics.pill,
      label: [
        expandedLabel.isEmpty ? first.appId : expandedLabel,
        if (widget.windows.length > 1) '${widget.windows.length} windows',
        if (progress != null) '${(progress * 100).round()}%',
        if (needsAttention)
          'needs attention'
        else if (hasUnread)
          '${widget.signal!.unreadCount} unread',
      ].join(', '),
      tooltip: activeOrFirst.title.trim().isNotEmpty
          ? activeOrFirst.title.trim()
          : appName,
      padding: EdgeInsets.only(left: 6, right: isFocused ? 12 : 6),
      onPressed: () => _press(services),
      onSecondaryTap: () {
        _clearEmphasis();
        _menu.isOpen ? _menu.close() : _menu.open();
      },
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
                    alpha: isFocused ? 0.30 : 0.24,
                  ),
                ),
              ),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          // The title stretches out on a spring when the app takes focus.
          SpringValue(
            value: isFocused && expandedLabel.isNotEmpty ? 1 : 0,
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
              padding: const EdgeInsets.only(left: 7),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(expandedLabel),
              ),
            ),
          ),
        ],
      ),
    );

    final nativeWindows = [
      for (final w in widget.windows) ?shellState.windowByWindowId(w.id),
    ];

    return MouseRegion(
      onEnter: (_) => _scheduleEmphasis(services),
      onExit: (_) => _clearEmphasis(),
      child: Listener(
        onPointerDown: (_) => _focusAtPress = _focused,
        child: ShellMenuAnchor(
          controller: _menu,
          debugLabel: 'App pill menu',
          alignmentOffset: const Offset(0, 6),
          menuChildren: [
            for (final w in widget.windows)
              MenuItemButton(
                leadingIcon: Icon(
                  w.active
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                ),
                onPressed: () {
                  _clearEmphasis();
                  services.activateWindow(w.id);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Text(
                    w.title.trim().isEmpty ? appName : w.title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            if (widget.windows.any((w) => !w.minimized) ||
                nativeWindows.isNotEmpty)
              const Divider(height: 9),
            if (widget.windows.any((w) => !w.minimized))
              MenuItemButton(
                leadingIcon: const Icon(Icons.remove_rounded, size: 18),
                onPressed: () {
                  _clearEmphasis();
                  for (final w in widget.windows) {
                    if (!w.minimized) services.minimizeWindow(w.id);
                  }
                },
                child: Text(
                  widget.windows.length > 1 ? 'Minimise all' : 'Minimise',
                ),
              ),
            if (nativeWindows.isNotEmpty)
              MenuItemButton(
                leadingIcon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: scheme.error,
                ),
                style: MenuItemButton.styleFrom(foregroundColor: scheme.error),
                onPressed: () {
                  _clearEmphasis();
                  final controller = ref.read(shellControllerProvider.notifier);
                  for (final nativeWin in nativeWindows) {
                    controller.closeWindow(nativeWin);
                  }
                },
                child: Text(nativeWindows.length > 1 ? 'Close all' : 'Close'),
              ),
          ],
          builder: (context, controller, child) => child!,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              pill,
              if (needsAttention || hasUnread)
                Positioned(
                  right: needsAttention ? 5 : 4,
                  top: needsAttention ? 5 : 4,
                  child: IgnorePointer(
                    child: Container(
                      width: needsAttention ? 8 : 7,
                      height: needsAttention ? 8 : 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: needsAttention
                            ? (critical ? scheme.error : scheme.tertiary)
                            : scheme.primary,
                        // A ring of the bar's surface keeps it off the icon.
                        border: Border.all(
                          color: scheme.surfaceContainer,
                          width: 2,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
