import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences.dart';
import '../widgets/glass.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'app_pill_geometry.dart';
import 'app_pill_preview.dart';
import 'app_signals.dart';
import 'bar.dart';
import 'bar_button.dart';
import 'bar_math.dart';

/// The open apps, one sleek translucent pill per app in the center zone of the
/// top bar. The focused app smoothly stretches out on a spring to show its
/// label. Supports:
/// - `AppPillGeometryRegistry` publication (`(monitorId, normalizedAppId) -> Rect`)
/// - Unity LauncherEntry `progress` (`primary @ 26%`), `count` badge, `urgent` dot
/// - `380 ms` hover glass preview card (`AppPillPreviewCard`)
/// - Click-to-focus/minimize, middle-click close, scroll-wheel window cycle
/// - Drag `AppPill` onto `WorkspaceDots` to move window to that workspace.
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
  final _previewPortal = OverlayPortalController();
  final _pillKey = GlobalKey();
  var _next = 0;
  Timer? _hoverTimer;
  Timer? _closePreviewTimer;
  VoidCallback? _releaseEmphasis;
  var _pointerInCard = false;
  var _pointerInPill = false;
  DateTime _lastWheelCycle = DateTime(0);

  ApplicationWindow? _focusAtPress;

  ApplicationWindow? get _focused {
    for (final w in widget.windows) {
      if (w.active && !w.minimized) return w;
    }
    return null;
  }

  void _publishGeometry() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _pillKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) return;
      final topLeft = box.localToGlobal(Offset.zero);
      AppPillGeometryRegistry.instance.register(
        monitorId: widget.monitorId,
        appId: widget.windows.first.appId,
        rect: topLeft & box.size,
      );
    });
  }

  void _clearEmphasis() {
    _releaseEmphasis?.call();
    _releaseEmphasis = null;
  }

  void _hidePreviewNow() {
    _hoverTimer?.cancel();
    _hoverTimer = null;
    _closePreviewTimer?.cancel();
    _closePreviewTimer = null;
    _clearEmphasis();
    if (_previewPortal.isShowing) _previewPortal.hide();
  }

  void _schedulePreviewClose() {
    _closePreviewTimer?.cancel();
    _closePreviewTimer = Timer(const Duration(milliseconds: 140), () {
      if (!mounted || _pointerInCard || _pointerInPill) return;
      _hidePreviewNow();
    });
  }

  void _scheduleHoverPreview(bool enabled) {
    _hoverTimer?.cancel();
    if (!enabled || _menu.isOpen) return;
    _hoverTimer = Timer(const Duration(milliseconds: 380), () {
      if (!mounted || !_pointerInPill || _menu.isOpen) return;
      if (!_previewPortal.isShowing) _previewPortal.show();
    });
  }

  void _peekWindow(ShellServices services, ApplicationWindow? w) {
    _clearEmphasis();
    if (w == null || w.minimized) return;
    _releaseEmphasis = services.emphasizeWindow(
      w.id,
      monitorId: widget.monitorId,
    );
  }

  void _closeWindow(ApplicationWindow w) {
    final shellState = ref.read(shellControllerProvider);
    final nativeWin = shellState.windowByWindowId(w.id);
    if (nativeWin != null) {
      ref.read(shellControllerProvider.notifier).closeWindow(nativeWin);
    }
  }

  void _cycleWindows(ShellServices services, int step) {
    final windows = widget.windows;
    if (windows.length <= 1) return;
    final focused = _focused;
    final currentIdx = focused == null ? -1 : windows.indexOf(focused);
    final nextIdx = (currentIdx + step) % windows.length;
    services.activateWindow(
      windows[nextIdx < 0 ? nextIdx + windows.length : nextIdx].id,
    );
  }

  @override
  void initState() {
    super.initState();
    _publishGeometry();
  }

  @override
  void didUpdateWidget(_AppPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    _publishGeometry();
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _closePreviewTimer?.cancel();
    _clearEmphasis();
    AppPillGeometryRegistry.instance.unregister(
      monitorId: widget.monitorId,
      appId: widget.windows.first.appId,
    );
    super.dispose();
  }

  void _press(ShellServices services) {
    _hidePreviewNow();
    final focused = _focusAtPress ?? _focused;
    _focusAtPress = null;
    final windows = widget.windows;
    if (focused != null && windows.length == 1) {
      services.minimizeWindow(focused.id);
      return;
    }
    if (focused != null) {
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

  Widget _buildPreviewOverlay(
    BuildContext context,
    OverlayChildLayoutInfo layout,
    String appName,
    Rect? monitorBounds,
  ) {
    if (layout.childPaintTransform.determinant() == 0) {
      return const SizedBox.shrink();
    }
    final services = ShellServicesScope.of(context);
    final anchor = MatrixUtils.transformRect(
      layout.childPaintTransform,
      Offset.zero & layout.childSize,
    );
    final screen = Offset.zero & layout.overlaySize;
    final output = (monitorBounds ?? screen).intersect(screen);
    final count = math.min(widget.windows.length, 4);
    final estWidth =
        count * AppPillPreviewCard.tileWidth + (count - 1) * 8 + 20;
    final left = (anchor.center.dx - estWidth / 2)
        .clamp(
          output.left + 8,
          math.max(output.left + 8, output.right - 8 - estWidth),
        )
        .toDouble();
    final top = anchor.bottom + 6;

    return Positioned(
      left: left,
      top: top,
      child: AppPillPreviewCard(
        windows: widget.windows,
        appName: appName,
        onActivate: (w) {
          _hidePreviewNow();
          services.activateWindow(w.id);
        },
        onMinimize: (w) {
          _hidePreviewNow();
          services.minimizeWindow(w.id);
        },
        onCloseWindow: (w) {
          _closeWindow(w);
          if (widget.windows.length <= 1) _hidePreviewNow();
        },
        onPeekWindow: (w) => _peekWindow(services, w),
        onEnterCard: () {
          _pointerInCard = true;
          _closePreviewTimer?.cancel();
        },
        onExitCard: () {
          _pointerInCard = false;
          _schedulePreviewClose();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final shellState = ref.watch(shellControllerProvider);
    final monitorBounds = ref.watch(services.monitorBounds(widget.monitorId));
    final previewsEnabled = ref.watch(
      materialYouPreferencesProvider.select((p) => p.hoverWindowPreviews),
    );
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
    final count = widget.signal?.count;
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
        if (count != null) '$count items',
        if (needsAttention)
          'needs attention'
        else if (hasUnread)
          '${widget.signal!.unreadCount} unread',
      ].join(', '),
      tooltip: previewsEnabled
          ? null
          : (activeOrFirst.title.trim().isNotEmpty
                ? activeOrFirst.title.trim()
                : appName),
      padding: EdgeInsets.only(left: 6, right: isFocused ? 12 : 6),
      onPressed: () => _press(services),
      onSecondaryTap: () {
        _hidePreviewNow();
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
                  color: scheme.primary.withValues(alpha: 0.26),
                ),
              ),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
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
          if (count != null) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.15,
                  color: scheme.onPrimary,
                  fontVariations: const [FontVariation('wght', 700)],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final nativeWindows = [
      for (final w in widget.windows) ?shellState.windowByWindowId(w.id),
    ];

    final dragData = AppPillDragData(
      monitorId: widget.monitorId,
      windowIds: [for (final w in widget.windows) w.id],
      appId: first.appId,
      label: appName,
    );

    final pillWithBadges = Stack(
      key: _pillKey,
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
    );

    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _previewPortal,
      overlayChildBuilder: (context, layout) =>
          _buildPreviewOverlay(context, layout, appName, monitorBounds),
      child: MouseRegion(
        onEnter: (_) {
          _pointerInPill = true;
          _closePreviewTimer?.cancel();
          _scheduleHoverPreview(previewsEnabled);
        },
        onExit: (_) {
          _pointerInPill = false;
          _hoverTimer?.cancel();
          _schedulePreviewClose();
        },
        child: Listener(
          onPointerDown: (event) {
            _focusAtPress = _focused;
            if ((event.buttons & kMiddleMouseButton) != 0) {
              _hidePreviewNow();
              _closeWindow(activeOrFirst);
            }
          },
          onPointerSignal: (event) {
            if (event is PointerScrollEvent && widget.windows.length > 1) {
              final now = DateTime.now();
              if (now.difference(_lastWheelCycle) >
                  const Duration(milliseconds: 160)) {
                _lastWheelCycle = now;
                _cycleWindows(services, event.scrollDelta.dy > 0 ? 1 : -1);
              }
            }
          },
          child: Draggable<AppPillDragData>(
            data: dragData,
            maxSimultaneousDrags: 1,
            onDragStarted: _hidePreviewNow,
            feedback: Material(
              type: MaterialType.transparency,
              child: GlassBox(
                radius: 999,
                shadow: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: services.buildApplicationIcon(
                        context,
                        first.appId,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      appName,
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: scheme.onSurface),
                    ),
                  ],
                ),
              ),
            ),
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
                      _hidePreviewNow();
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
                      _hidePreviewNow();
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
                    style: MenuItemButton.styleFrom(
                      foregroundColor: scheme.error,
                    ),
                    onPressed: () {
                      _hidePreviewNow();
                      final controller = ref.read(
                        shellControllerProvider.notifier,
                      );
                      for (final nativeWin in nativeWindows) {
                        controller.closeWindow(nativeWin);
                      }
                    },
                    child: Text(
                      nativeWindows.length > 1 ? 'Close all' : 'Close',
                    ),
                  ),
              ],
              builder: (context, controller, child) => child!,
              child: pillWithBadges,
            ),
          ),
        ),
      ),
    );
  }
}
