import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_menu.dart';
import '../color/theme.dart';
import '../launcher/launcher_math.dart' show togglePinnedAppIds;
import '../preferences.dart';
import '../widgets/app_icon_disc.dart';
import '../widgets/glass.dart';
import 'shelf.dart' show ShelfSizesScope;
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'app_pill_geometry.dart';
import 'app_pill_preview.dart';
import 'app_signals.dart';
import 'bar_math.dart';
import 'phone_button.dart' show SendToPhoneItem;
import 'shelf_animations.dart';

/// The short vertical line between pinned apps and running ones.
class ShelfDivider extends StatelessWidget {
  const ShelfDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final sizes = ShelfSizesScope.of(context);
    return SizedBox(
      width: ShelfMetrics.divider,
      height: sizes.barHeight,
      child: Center(
        child: Container(
          width: 2.5,
          height: 24,
          decoration: BoxDecoration(
            color: sys.onShelf.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// A disc/plate with the app's icon in it, supporting all taskbar icon shapes
/// (`circle`, `squircle`, `rounded`, `bare`, `tinted`) and optional focus halo.
class ShelfAppDisc extends StatelessWidget {
  const ShelfAppDisc({
    required this.appId,
    this.hovered = false,
    this.dimmed = false,
    this.progress,
    this.plateShape = 'circle',
    this.focusedHalo = false,
    this.scaleOnHover = true,
    super.key,
  });

  final String appId;
  final bool hovered;
  final bool dimmed;
  final double? progress;
  final String plateShape;
  final bool focusedHalo;

  /// False when [ShelfIconMotion] owns hover scaling & transforms.
  final bool scaleOnHover;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final sizes = ShelfSizesScope.of(context);
    final light = scheme.brightness == Brightness.light;
    final bare = plateShape == 'bare';
    final tinted = plateShape == 'tinted';

    final ShapeBorder? plateBorder = switch (plateShape) {
      'squircle' => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(sizes.disc * 0.44),
        side: focusedHalo
            ? BorderSide(color: scheme.primary, width: 2.2)
            : (light
                  ? BorderSide(color: Colors.black.withValues(alpha: 0.08))
                  : BorderSide.none),
      ),
      'rounded' => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(sizes.disc * 0.24),
        side: focusedHalo
            ? BorderSide(color: scheme.primary, width: 2.2)
            : (light
                  ? BorderSide(color: Colors.black.withValues(alpha: 0.08))
                  : BorderSide.none),
      ),
      'bare' =>
        focusedHalo
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(sizes.disc * 0.28),
                side: BorderSide(color: scheme.primary, width: 2.0),
              )
            : null,
      _ => CircleBorder(
        side: focusedHalo
            ? BorderSide(color: scheme.primary, width: 2.2)
            : (light
                  ? BorderSide(color: Colors.black.withValues(alpha: 0.08))
                  : BorderSide.none),
      ),
    };

    final innerStack = Stack(
      alignment: Alignment.center,
      children: [
        AppIconDisc(
          id: 'shelf:$appId',
          size: sizes.disc,
          plateShape: plateShape,
          tintPlateColor: scheme.primaryContainer,
          icon: services.buildApplicationIcon(context, appId),
        ),
        if (progress case final p?)
          Positioned.fill(
            child: SpringValue(
              value: p,
              from: 0,
              spring: LiquidSprings.level,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v.clamp(0.0, 1.0),
                child: ColoredBox(
                  color: scheme.primary.withValues(alpha: 0.38),
                ),
              ),
            ),
          ),
      ],
    );

    final Widget plate = Container(
      width: sizes.disc,
      height: sizes.disc,
      decoration: bare
          ? (focusedHalo
                ? ShapeDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    shape: plateBorder!,
                    shadows: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.35),
                        blurRadius: 10,
                      ),
                    ],
                  )
                : null)
          : ShapeDecoration(
              color: tinted ? scheme.primaryContainer : Colors.white,
              shape: plateBorder!,
              shadows: focusedHalo
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.42),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
      clipBehavior: bare ? Clip.none : Clip.antiAlias,
      child: innerStack,
    );

    final dimmedPlate = Opacity(opacity: dimmed ? 0.72 : 1.0, child: plate);
    if (!scaleOnHover) return dimmedPlate;
    return AnimatedScale(
      scale: hovered ? 1.06 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: dimmedPlate,
    );
  }
}

/// Pinned apps and running window groups in the floating bottom dock. Supports:
/// - Dragging a pin onto another pin to change its saved position
/// - `AppPillGeometryRegistry` publication (`(monitorId, normalizedAppId) -> Rect`)
/// - Unity LauncherEntry `progress`, `count` badge, and `urgent` dot
/// - `380 ms` hover glass preview card (`AppPillPreviewCard`)
/// - Click-to-focus/minimize, middle-click close, scroll-wheel window cycle
/// - Drag `AppPill` onto `WorkspaceDots` to move window(s) to that workspace
/// - Smooth horizontal paging inside the capped dock capsule on overflow.
class AppPills extends ConsumerStatefulWidget {
  const AppPills({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<AppPills> createState() => _AppPillsState();
}

class _AppPillsState extends ConsumerState<AppPills> {
  final _order = AppPillOrder<ApplicationWindow>();
  final _scroll = ScrollController();
  bool _canPageBack = false;
  bool _canPageForward = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncScrollEdges);
  }

  @override
  void dispose() {
    _scroll.removeListener(_syncScrollEdges);
    _scroll.dispose();
    super.dispose();
  }

  void _syncScrollEdges() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final back = pos.pixels > 1.0;
    final forward = pos.pixels < pos.maxScrollExtent - 1.0;
    if (back != _canPageBack || forward != _canPageForward) {
      setState(() {
        _canPageBack = back;
        _canPageForward = forward;
      });
    }
  }

  void _scheduleSyncScrollEdges() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncScrollEdges();
    });
  }

  void _page(bool forward) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target = ShelfMetrics.pageOffset(
      position.pixels,
      position.viewportDimension,
      position.maxScrollExtent,
      forward: forward,
      slot: ShelfSizesScope.of(context).slot,
    );
    unawaited(
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    // Every open window on this monitor, whichever workspace it's on. The
    // host's list only has the current workspace, so it only adds preview
    // sizes and tiling.
    final hostWindows = {
      for (final w in ref.watch(services.windows(widget.monitorId))) w.id: w,
    };
    final foregroundId = ref.watch(
      shellControllerProvider.select((s) => s.foregroundWindow?.windowId),
    );
    final workspace = ref.watch(services.workspace(widget.monitorId));
    final workspaceOf = <int, int>{};
    final windows = <ApplicationWindow>[
      for (final w in ref.watch(userAppWindowsProvider))
        if (w.monitorId == widget.monitorId) ...[
          hostWindows[w.windowId] ??
              ApplicationWindow(
                id: w.windowId,
                appId: w.appId,
                title: w.title,
                active: w.windowId == foregroundId,
                minimized: w.minimized,
                previewSize: Size(w.width.toDouble(), w.height.toDouble()),
              ),
        ],
    ];
    for (final w in ref.watch(userAppWindowsProvider)) {
      workspaceOf[w.windowId] = w.workspaceId;
    }
    void activate(int id) {
      final target = workspaceOf[id];
      if (target != null && target != workspace.active) {
        services.switchWorkspace(
          monitorId: widget.monitorId,
          workspaceId: target,
        );
      }
      services.activateWindow(id);
    }

    final apps = ref.watch(services.applications);
    final signals = ref.watch(appSignalsProvider);
    final groups = _order.update(
      windows,
      idOf: (w) => w.id,
      appIdOf: (w) => w.appId,
    );
    final prefs = ref.watch(materialYouPreferencesProvider);
    final pins = prefs.pinnedApps;
    if (groups.isEmpty && pins.isEmpty) return const SizedBox.shrink();

    final catalog = {for (final app in apps) app.id: app};
    final running = {for (final group in groups) group.$1: group.$2};
    final entries = shelfOrder(
      pins: pins,
      aliases: {
        for (final id in pins)
          if (catalog[id] case final app?) id: [app.appId, ...app.windowAppIds],
      },
      groups: running.keys,
    );

    final byWindowId = <String, LaunchableApplication>{};
    for (final app in apps) {
      for (final id in [app.appId, ...app.windowAppIds]) {
        final key = normalizeBarAppId(id);
        if (key.isNotEmpty) byWindowId.putIfAbsent(key, () => app);
      }
    }

    void togglePin(String id) {
      final current = ref.read(materialYouPreferencesProvider);
      ref
          .read(materialYouPreferencesProvider.notifier)
          .update(
            current.copyWith(
              pinnedApps: togglePinnedAppIds(current.pinnedApps, id),
            ),
          );
    }

    final scheme = Theme.of(context).colorScheme;
    final waveController = ShelfWaveScope.maybeOf(context);
    var separated = false;
    var itemCount = 0;
    final children = <Widget>[];
    for (final entry in entries) {
      final groupWindows = running[entry.group];
      final app = catalog[entry.pin];
      final Widget item;
      if (groupWindows != null) {
        final id = groupWindows.first.appId;
        final match = app ?? byWindowId[normalizeBarAppId(id)];
        item = _AppPill(
          pinId: entry.pin,
          onTogglePin: match == null ? null : () => togglePin(match.id),
          windows: groupWindows,
          catalogName: match?.name,
          signal: signalFor(signals, id),
          monitorId: widget.monitorId,
          onActivate: activate,
          staggerIndex: itemCount,
        );
      } else if (app != null) {
        item = _PinnedAppTile(
          app: app,
          pinId: entry.pin!,
          signal: signalFor(signals, app.appId),
          monitorId: widget.monitorId,
          onUnpin: () => togglePin(app.id),
          staggerIndex: itemCount,
        );
      } else {
        continue;
      }

      if (prefs.shelfShowDivider &&
          itemCount > 0 &&
          !separated &&
          entry.pin == null &&
          entries.first.pin != null) {
        children.add(const ShelfDivider(key: ValueKey('shelf:divider')));
        separated = true;
      }

      Widget slot = ShelfEntrance(
        motionPreset: prefs.shelfMotionPreset,
        animate: entry.pin == null,
        child: item,
      );
      if (entry.pin case final pin?) {
        final targetChild = slot;
        slot = DragTarget<AppPillDragData>(
          onWillAcceptWithDetails: (details) =>
              details.data.pinId != null && details.data.pinId != pin,
          onAcceptWithDetails: (details) {
            final current = ref.read(materialYouPreferencesProvider);
            final next = reorderShelfPins(
              current.pinnedApps,
              details.data.pinId!,
              pin,
            );
            ref
                .read(materialYouPreferencesProvider.notifier)
                .update(current.copyWith(pinnedApps: next));
          },
          builder: (context, candidates, rejected) {
            final draggingHere = candidates.isNotEmpty;
            final after =
                draggingHere &&
                pins.indexOf(candidates.first!.pinId!) < pins.indexOf(pin);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                SpringValue(
                  value: draggingHere ? (after ? -6.0 : 6.0) : 0.0,
                  spring: shelfMotionSpring(prefs.shelfMotionPreset),
                  builder: (context, dx, child) =>
                      Transform.translate(offset: Offset(dx, 0), child: child),
                  child: targetChild,
                ),
                if (draggingHere)
                  PositionedDirectional(
                    start: after ? null : 0,
                    end: after ? 0 : null,
                    top: 12,
                    bottom: 12,
                    child: IgnorePointer(
                      child: Container(
                        width: 3.5,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(3.5),
                          boxShadow: [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.45),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      }

      children.add(
        KeyedSubtree(
          key: ValueKey(entry.group ?? 'pin:${entry.pin}'),
          child: slot,
        ),
      );
      itemCount++;
    }

    if (itemCount == 0) return const SizedBox.shrink();

    final sizes = ShelfSizesScope.of(context);
    final stripWidth = ShelfMetrics.stripWidth(
      itemCount,
      separated: separated,
      slot: sizes.slot,
    );

    return LayoutBuilder(
      builder: (context, limits) {
        final overflows =
            !prefs.shelfShowLabels && stripWidth > limits.maxWidth + 0.5;
        final row = MouseRegion(
          opaque: false,
          onHover: (event) => waveController?.updatePointer(event.position.dx),
          onExit: (_) => waveController?.clearPointer(),
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        );
        final scrollable = SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          physics: overflows
              ? const BouncingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: row,
        );

        if (!overflows || limits.maxWidth < 120) {
          return SizedBox(height: sizes.barHeight, child: scrollable);
        }

        _scheduleSyncScrollEdges();
        final masked = ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              _canPageBack ? Colors.transparent : Colors.white,
              Colors.white,
              Colors.white,
              _canPageForward ? Colors.transparent : Colors.white,
            ],
            stops: const [0.0, 0.045, 0.955, 1.0],
          ).createShader(bounds),
          child: scrollable,
        );

        return SizedBox(
          height: sizes.barHeight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ShelfPageButton(
                tooltip: 'Previous apps',
                icon: Icons.chevron_left_rounded,
                enabled: _canPageBack,
                onPressed: () => _page(false),
              ),
              const SizedBox(width: 2),
              Flexible(child: masked),
              const SizedBox(width: 2),
              _ShelfPageButton(
                tooltip: 'More apps',
                icon: Icons.chevron_right_rounded,
                enabled: _canPageForward,
                onPressed: () => _page(true),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShelfPageButton extends StatefulWidget {
  const _ShelfPageButton({
    required this.tooltip,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_ShelfPageButton> createState() => _ShelfPageButtonState();
}

class _ShelfPageButtonState extends State<_ShelfPageButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final fg = widget.enabled
        ? sys.onShelf.withValues(alpha: _hovered ? 0.96 : 0.78)
        : sys.onShelf.withValues(alpha: 0.24);
    final bg = widget.enabled && _hovered
        ? sys.onShelf.withValues(alpha: 0.12)
        : Colors.transparent;

    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        enabled: widget.enabled,
        label: widget.tooltip,
        child: ExcludeSemantics(
          child: MouseRegion(
            cursor: widget.enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.enabled ? widget.onPressed : null,
              child: Squash(
                enabled: widget.enabled,
                scaleX: 0.06,
                scaleY: 0.08,
                kick: 4,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                  child: Icon(widget.icon, size: 18, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinnedAppTile extends ConsumerStatefulWidget {
  const _PinnedAppTile({
    required this.app,
    required this.pinId,
    required this.signal,
    required this.monitorId,
    required this.onUnpin,
    required this.staggerIndex,
  });

  final LaunchableApplication app;
  final String pinId;
  final AppSignal? signal;
  final int monitorId;
  final VoidCallback onUnpin;
  final int staggerIndex;

  @override
  ConsumerState<_PinnedAppTile> createState() => _PinnedAppTileState();
}

class _PinnedAppTileState extends ConsumerState<_PinnedAppTile> {
  final _menu = MenuController();
  bool _hovered = false;
  int _launchTrigger = 0;

  void _launch(ShellServices services) {
    setState(() => _launchTrigger++);
    unawaited(
      services.launchApplication(widget.app.id, monitorId: widget.monitorId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sizes = ShelfSizesScope.of(context);
    final prefs = ref.watch(materialYouPreferencesProvider);
    final app = widget.app;

    final button = ShellMenuAnchor(
      controller: _menu,
      debugLabel: 'Pinned app menu',
      menuChildren: [
        AppMenuItems(
          id: widget.pinId,
          name: app.name,
          onOpen: () => _launch(services),
        ),
      ],
      builder: (context, menu, child) => Tooltip(
        message: app.name,
        child: Semantics(
          button: true,
          label: 'Launch ${app.name}',
          child: ExcludeSemantics(
            child: MouseRegion(
              cursor: services.linkCursor,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _launch(services),
                onSecondaryTap: () => menu.isOpen ? menu.close() : menu.open(),
                child: SizedBox(
                  width: sizes.slot,
                  height: sizes.barHeight,
                  child: Center(
                    child: Squash(
                      scaleX: 0.06,
                      scaleY: 0.08,
                      kick: 5,
                      child: ShelfIconMotion(
                        hoverEffect: prefs.shelfHoverEffect,
                        launchAnimation: prefs.shelfLaunchAnimation,
                        motionPreset: prefs.shelfMotionPreset,
                        slotWidth: sizes.slot,
                        hovered: _hovered,
                        needsAttention: widget.signal?.needsAttention ?? false,
                        launchTrigger: _launchTrigger,
                        previewStaggerIndex: widget.staggerIndex,
                        child: ShelfAppDisc(
                          appId: app.appId,
                          hovered: _hovered,
                          plateShape: prefs.shelfIconShape,
                          scaleOnHover: false,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final badged = _ShelfBadge(
      signal: widget.signal,
      enabled: prefs.shelfShowBadges,
      child: button,
    );
    return Draggable<AppPillDragData>(
      data: AppPillDragData(
        monitorId: widget.monitorId,
        windowIds: const [],
        pinId: widget.pinId,
        appId: app.appId,
        label: app.name,
      ),
      maxSimultaneousDrags: 1,
      // Built in the overlay, outside the shelf's scopes.
      feedback: ShellServicesScope(
        services: services,
        child: ShelfSizesScope(
          sizes: sizes,
          child: ShelfAppDisc(
            appId: app.appId,
            plateShape: prefs.shelfIconShape,
          ),
        ),
      ),
      child: badged,
    );
  }
}

/// A small accent dot on the disc's shoulder when the app wants attention or
/// has something unread.
class _ShelfBadge extends StatelessWidget {
  const _ShelfBadge({
    required this.signal,
    required this.enabled,
    required this.child,
  });
  final AppSignal? signal;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final scheme = Theme.of(context).colorScheme;
    final sizes = ShelfSizesScope.of(context);
    final count = signal?.count ?? signal?.unreadCount ?? 0;
    final urgent = signal?.needsAttention ?? false;
    final visible = count > 0 || urgent || (signal?.hasUnread ?? false);
    final inset = (sizes.slot - sizes.disc) / 2;
    final top = (sizes.barHeight - sizes.disc) / 2;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (visible)
          PositionedDirectional(
            end: inset - 1,
            top: top - 1,
            child: IgnorePointer(
              child: SpringValue(
                from: 0.2,
                value: 1.0,
                spring: LiquidSprings.growIn,
                builder: (context, scale, dot) =>
                    Transform.scale(scale: scale.clamp(0.0, 1.3), child: dot),
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: urgent ? scheme.error : scheme.tertiary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (urgent ? scheme.error : scheme.tertiary)
                            .withValues(alpha: 0.45),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Running-window indicator beneath an open app supporting `dash`, `dot`,
/// `pill`, `halo` (handled by disc), and `none`, with multi-window pips.
class _RunningIndicator extends StatelessWidget {
  const _RunningIndicator({
    required this.focused,
    required this.allMinimized,
    required this.style,
    required this.windowCount,
    required this.motionPreset,
  });

  final bool focused;
  final bool allMinimized;
  final String style;
  final int windowCount;
  final String motionPreset;

  @override
  Widget build(BuildContext context) {
    if (style == 'none' || style == 'halo') return const SizedBox.shrink();
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final spring = shelfMotionSpring(motionPreset);
    final active = focused && !allMinimized;
    final extraPips = math.min(windowCount - 1, 2);

    switch (style) {
      case 'dot':
        final color = active
            ? scheme.primary
            : sys.onShelf.withValues(alpha: allMinimized ? 0.30 : 0.52);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpringValue(
              value: active ? 6.0 : 4.5,
              spring: spring,
              builder: (context, size, _) {
                final d = size.clamp(3.0, 8.0);
                return Container(
                  width: d,
                  height: d,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.65),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                );
              },
            ),
            for (var i = 0; i < extraPips; i++) ...[
              const SizedBox(width: 3),
              Container(
                width: 3.5,
                height: 3.5,
                decoration: BoxDecoration(
                  color: sys.onShelf.withValues(alpha: 0.42),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        );
      case 'pill':
        final color = active
            ? scheme.primary
            : scheme.primary.withValues(alpha: allMinimized ? 0.32 : 0.55);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpringValue(
              value: active ? 22.0 : 9.0,
              spring: spring,
              builder: (context, w, _) => Container(
                height: 3.5,
                width: w.clamp(6.0, 26.0),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3.5),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: scheme.primary.withValues(alpha: 0.55),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            for (var i = 0; i < extraPips; i++) ...[
              const SizedBox(width: 2.5),
              Container(
                width: 3.5,
                height: 3.5,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        );
      case 'dash':
      default:
        final color = active
            ? sys.onShelf
            : sys.onShelf.withValues(alpha: allMinimized ? 0.30 : 0.48);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpringValue(
              value: focused
                  ? ShelfMetrics.dashFocusedWidth
                  : ShelfMetrics.dashWidth,
              spring: spring,
              builder: (context, w, _) => Container(
                height: ShelfMetrics.dashHeight,
                width: w.clamp(4.0, 22.0),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            for (var i = 0; i < extraPips; i++) ...[
              const SizedBox(width: 2.5),
              Container(
                width: 3,
                height: ShelfMetrics.dashHeight,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        );
    }
  }
}

class _AppPill extends ConsumerStatefulWidget {
  const _AppPill({
    required this.windows,
    required this.pinId,
    required this.onTogglePin,
    required this.catalogName,
    required this.signal,
    required this.monitorId,
    required this.onActivate,
    required this.staggerIndex,
  });

  /// Focuses a window, switching to its workspace first if needed.
  final ValueChanged<int> onActivate;

  final List<ApplicationWindow> windows;
  final String? pinId;
  final VoidCallback? onTogglePin;
  final String? catalogName;
  final AppSignal? signal;
  final int monitorId;
  final int staggerIndex;

  @override
  ConsumerState<_AppPill> createState() => _AppPillState();
}

class _AppPillState extends ConsumerState<_AppPill> {
  final _menu = MenuController();
  final _previewPortal = OverlayPortalController();
  final _pillKey = GlobalKey();
  var _next = 0;
  var _launchTrigger = 0;
  Timer? _hoverTimer;
  Timer? _closePreviewTimer;
  VoidCallback? _releaseEmphasis;
  var _pointerInCard = false;
  var _pointerInPill = false;
  var _hovered = false;
  DateTime _lastWheelCycle = DateTime(0);
  String? _registeredAppId;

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
      final appId = widget.windows.first.appId;
      if (_registeredAppId != null && _registeredAppId != appId) {
        AppPillGeometryRegistry.instance.unregister(
          monitorId: widget.monitorId,
          appId: _registeredAppId!,
        );
      }
      _registeredAppId = appId;
      final topLeft = box.localToGlobal(Offset.zero);
      AppPillGeometryRegistry.instance.register(
        monitorId: widget.monitorId,
        appId: appId,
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
    widget.onActivate(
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
    final regId = _registeredAppId ?? widget.windows.first.appId;
    AppPillGeometryRegistry.instance.unregister(
      monitorId: widget.monitorId,
      appId: regId,
    );
    super.dispose();
  }

  void _press(ShellServices services, String clickAction) {
    setState(() => _launchTrigger++);
    final focused = _focusAtPress ?? _focused;
    _focusAtPress = null;
    final windows = widget.windows;

    if (clickAction == 'preview' && (windows.length > 1 || focused != null)) {
      if (_previewPortal.isShowing) {
        _hidePreviewNow();
      } else {
        _hoverTimer?.cancel();
        _closePreviewTimer?.cancel();
        _previewPortal.show();
      }
      return;
    }

    _hidePreviewNow();
    if (clickAction == 'toggle' && focused != null && windows.length == 1) {
      services.minimizeWindow(focused.id);
      return;
    }
    if (windows.length > 1) {
      if (focused != null) {
        final i = windows.indexOf(focused);
        widget.onActivate(windows[(i + 1) % windows.length].id);
        return;
      }
    }
    final visible = windows.where((w) => !w.minimized).toList();
    final pick = visible.isNotEmpty
        ? visible.first
        : windows[_next++ % windows.length];
    widget.onActivate(pick.id);
  }

  void _stepWorkspace(ShellServices services, int step) {
    final status = ref.read(services.workspace(widget.monitorId));
    final next = (status.active + step).clamp(1, status.count);
    if (next != status.active) {
      services.switchWorkspace(monitorId: widget.monitorId, workspaceId: next);
    }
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
    // `_pillKey` tracks the 40×40 icon disc centered inside the 54 px dock
    // (7 px below the capsule top edge), so +15 keeps 8 px of clear air above
    // the floating dock rim.
    final bottom = screen.bottom - anchor.top + 15;

    return Positioned(
      left: left,
      bottom: bottom,
      child: AppPillPreviewCard(
        windows: widget.windows,
        appName: appName,
        onActivate: (w) {
          _hidePreviewNow();
          widget.onActivate(w.id);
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
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final shellState = ref.watch(shellControllerProvider);
    final monitorBounds = ref.watch(services.monitorBounds(widget.monitorId));
    final prefs = ref.watch(materialYouPreferencesProvider);
    final previewsEnabled = prefs.hoverWindowPreviews;
    final focused = _focused;
    final isFocused = focused != null;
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
    final needsAttention =
        (widget.signal?.needsAttention ?? false) ||
        widget.windows.any((w) => w.wantsAttention);
    final hasUnread = widget.signal?.hasUnread ?? false;

    final semanticsLabel = [
      expandedLabel.isEmpty ? first.appId : expandedLabel,
      if (widget.windows.length > 1) '${widget.windows.length} windows',
      if (progress != null) '${(progress * 100).round()}%',
      if (count != null) '$count items',
      if (needsAttention)
        'needs attention'
      else if (hasUnread)
        '${widget.signal!.unreadCount} unread',
    ].join(', ');

    final tip = previewsEnabled
        ? null
        : (activeOrFirst.title.trim().isNotEmpty
              ? activeOrFirst.title.trim()
              : appName);

    final sizes = ShelfSizesScope.of(context);
    final showHalo =
        prefs.shelfIndicatorStyle == 'halo' && isFocused && !allMinimized;
    final iconDisc = KeyedSubtree(
      key: _pillKey,
      child: ShelfIconMotion(
        hoverEffect: prefs.shelfHoverEffect,
        launchAnimation: prefs.shelfLaunchAnimation,
        motionPreset: prefs.shelfMotionPreset,
        slotWidth: sizes.slot,
        hovered: _hovered,
        active: isFocused && !allMinimized,
        needsAttention: needsAttention,
        launchTrigger: _launchTrigger,
        previewStaggerIndex: widget.staggerIndex,
        child: ShelfAppDisc(
          appId: first.appId,
          hovered: _hovered,
          dimmed: allMinimized && !_hovered,
          progress: progress,
          plateShape: prefs.shelfIconShape,
          focusedHalo: showHalo,
          scaleOnHover: false,
        ),
      ),
    );

    final showLabel = prefs.shelfShowLabels && expandedLabel.isNotEmpty;

    Widget slotBody;
    if (showLabel) {
      slotBody = AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        height: sizes.barHeight,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Center(
          child: Squash(
            scaleX: 0.04,
            scaleY: 0.06,
            kick: 4,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              height: math.max(sizes.disc + 4, 36.0).clamp(36.0, 44.0),
              padding: const EdgeInsets.only(left: 4, right: 12),
              decoration: BoxDecoration(
                color: isFocused && !allMinimized
                    ? scheme.primaryContainer.withValues(alpha: 0.90)
                    : sys.shelfButton.withValues(alpha: _hovered ? 0.95 : 0.72),
                borderRadius: BorderRadius.circular(999),
                border: isFocused && !allMinimized
                    ? Border.all(
                        color: scheme.primary.withValues(alpha: 0.55),
                        width: 1,
                      )
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: math.min(sizes.disc, 30.0),
                    child: ShelfSizesScope(
                      sizes: ShelfSizes.ofDisc(math.min(sizes.disc, 30.0)),
                      child: iconDisc,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Text(
                      expandedLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: isFocused && !allMinimized
                            ? scheme.onPrimaryContainer
                            : sys.onShelf,
                        fontWeight: isFocused
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      slotBody = SizedBox(
        width: sizes.slot,
        height: sizes.barHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(
              child: Squash(
                scaleX: 0.06,
                scaleY: 0.08,
                kick: 5,
                child: iconDisc,
              ),
            ),
            Positioned(
              bottom: ShelfMetrics.dashBottom,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: _RunningIndicator(
                    focused: isFocused,
                    allMinimized: allMinimized,
                    style: prefs.shelfIndicatorStyle,
                    windowCount: widget.windows.length,
                    motionPreset: prefs.shelfMotionPreset,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget slot = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _press(services, prefs.shelfClickAction),
      onSecondaryTap: () {
        _hidePreviewNow();
        _menu.isOpen ? _menu.close() : _menu.open();
      },
      child: slotBody,
    );

    slot = Semantics(
      button: true,
      selected: isFocused,
      label: semanticsLabel,
      child: ExcludeSemantics(child: slot),
    );
    if (tip != null) {
      slot = Tooltip(message: tip, child: slot);
    }

    final nativeWindows = [
      for (final w in widget.windows) ?shellState.windowByWindowId(w.id),
    ];

    final dragData = AppPillDragData(
      monitorId: widget.monitorId,
      windowIds: [for (final w in widget.windows) w.id],
      pinId: widget.pinId,
      appId: first.appId,
      label: appName,
    );

    final pillWithBadges = _ShelfBadge(
      signal: widget.signal,
      enabled: prefs.shelfShowBadges && !showLabel,
      child: slot,
    );

    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _previewPortal,
      overlayChildBuilder: (context, layout) =>
          _buildPreviewOverlay(context, layout, appName, monitorBounds),
      child: MouseRegion(
        cursor: services.linkCursor,
        onEnter: (_) {
          setState(() => _hovered = true);
          _pointerInPill = true;
          _closePreviewTimer?.cancel();
          _scheduleHoverPreview(previewsEnabled);
        },
        onExit: (_) {
          setState(() => _hovered = false);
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
            if (event is PointerScrollEvent &&
                prefs.shelfScrollAction != 'none') {
              final now = DateTime.now();
              if (now.difference(_lastWheelCycle) >
                  const Duration(milliseconds: 160)) {
                _lastWheelCycle = now;
                final step = event.scrollDelta.dy > 0 ? 1 : -1;
                if (prefs.shelfScrollAction == 'workspace') {
                  _stepWorkspace(services, step);
                } else if (widget.windows.length > 1) {
                  _cycleWindows(services, step);
                }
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
                solidFill: MaterialYouScope.of(context).sys.menu,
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
              alignmentOffset: const Offset(0, -10),
              menuChildren: [
                AppShortcutItems(id: first.appId, onRun: _hidePreviewNow),
                if (widget.onTogglePin != null) ...[
                  MenuItemButton(
                    leadingIcon: Icon(
                      widget.pinId != null
                          ? Icons.push_pin_outlined
                          : Icons.push_pin_rounded,
                      size: 18,
                    ),
                    onPressed: widget.onTogglePin,
                    child: Text(
                      widget.pinId != null
                          ? 'Unpin from taskbar'
                          : 'Pin to taskbar',
                    ),
                  ),
                  const Divider(),
                ],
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
                      widget.onActivate(w.id);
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
                  const Divider(),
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
                      widget.windows.length > 1 ? 'Minimize all' : 'Minimize',
                    ),
                  ),
                SendToPhoneItem(
                  window: nativeWindows
                      .where((w) => !w.minimized)
                      .firstOrNull,
                  onRun: _hidePreviewNow,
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
