import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_menu.dart' show MenuEntry, MenuHeading;
import '../color/theme.dart';
import '../live/live_activities.dart';
import '../panels/clock_math.dart' show PanelShellMetrics;
import '../panels/live_panel.dart';
import '../preferences.dart';
import '../widgets/flyout.dart';
import '../widgets/live_ring.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'bar.dart';
import 'bar_button.dart';

/// What is going on right now, as small rings in the top bar: downloads,
/// copies, timers, USB drives, an open microphone. A click shows them all with
/// their buttons, a right click hides a kind.
class LivePills extends ConsumerWidget {
  const LivePills({required this.monitorId, super.key});

  final int monitorId;

  /// More than these share one pill with a number.
  static const most = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activities = ref.watch(liveActivitiesProvider);
    final services = ShellServicesScope.of(context);
    if (activities.isEmpty) return const SizedBox.shrink();
    final bounds = ref.watch(services.monitorBounds(monitorId));
    final shown = activities.length > most
        ? activities.take(most - 1).toList()
        : activities;
    final more = activities.length - shown.length;
    return BarFlyout(
      actionKey: 'live',
      size: const Size(PanelShellMetrics.width, 640),
      radius: PanelShellMetrics.panelRadius,
      solidFill: MaterialYouScope.of(context).sys.panel,
      monitorBounds: bounds,
      debugLabel: 'Material You live activities',
      contentBuilder: (context, handle) => LivePanel(handle: handle),
      anchorBuilder: (context, open, toggle) => LivePillsMenu(
        builder: (context, menu) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final activity in shown)
              _LivePill(
                key: ValueKey(activity.id),
                activity: activity,
                open: open,
                onPressed: toggle,
                onSecondaryTap: menu,
              ),
            if (more > 0)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: BarButton(
                  onScrim: true,
                  selected: open,
                  surface: BarButtonSurface.tinted,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  label: '$more more',
                  onPressed: toggle,
                  onSecondaryTap: menu,
                  child: Text('+$more'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The menu that picks which kinds show. The clock has it too, for when no
/// pill is there to click.
class LivePillsMenu extends ConsumerWidget {
  const LivePillsMenu({required this.builder, super.key});

  final Widget Function(BuildContext context, VoidCallback open) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hiddenLiveKindsProvider);
    return ShellMenuAnchor(
      debugLabel: 'Material You live pills menu',
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        const MenuHeading('Show in the top bar'),
        for (final kind in LiveKind.values)
          MenuEntry(
            kind.label,
            hidden.contains(kind)
                ? Symbols.checkBoxOutlineBlank
                : Symbols.checkBoxFilled,
            () {
              final next = {...hidden};
              if (!next.remove(kind)) next.add(kind);
              final preferences = ref.read(materialYouPreferencesProvider);
              ref
                  .read(materialYouPreferencesProvider.notifier)
                  .update(
                    preferences.copyWith(
                      hiddenPills: [for (final k in next) k.name],
                    ),
                  );
            },
          ),
      ],
      builder: (context, menu, _) =>
          builder(context, () => menu.isOpen ? menu.close() : menu.open()),
    );
  }
}

class _LivePill extends StatefulWidget {
  const _LivePill({
    required this.activity,
    required this.open,
    required this.onPressed,
    required this.onSecondaryTap,
    super.key,
  });

  final LiveActivity activity;
  final bool open;
  final VoidCallback onPressed;
  final VoidCallback onSecondaryTap;

  @override
  State<_LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<_LivePill> {
  /// Long enough to read what just started or ended.
  static const _introduction = Duration(seconds: 4);

  Timer? _fold;
  var _new = true;
  var _hovered = false;

  @override
  void initState() {
    super.initState();
    _introduce();
  }

  @override
  void didUpdateWidget(_LivePill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activity.state != widget.activity.state) _introduce();
  }

  void _introduce() {
    _new = true;
    _fold?.cancel();
    _fold = Timer(_introduction, () {
      if (mounted) setState(() => _new = false);
    });
  }

  @override
  void dispose() {
    _fold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final sys = MaterialYouScope.of(context).sys;
    final open = widget.open;
    // A countdown is the point of a timer; the others say it on demand.
    final wide =
        activity.short.isNotEmpty &&
        (activity.kind == LiveKind.timer ||
            _new ||
            _hovered ||
            activity.state == LiveState.failed);
    // The bar lies on the wallpaper, so the accent has to be a light one.
    final accent = HSLColor.fromColor(scheme.primary);
    final color = open
        ? sys.onControlOn
        : accent.withLightness(accent.lightness.clamp(0.78, 0.88)).toColor();
    final ink = open ? sys.onControlOn : Colors.white;
    final ring = metrics.pill - (metrics.touch ? 10 : 6);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: SpringValue(
        from: 0.4,
        value: 1,
        spring: LiquidSprings.bouncy,
        builder: (context, s, child) =>
            Transform.scale(scale: s.clamp(0.0, 1.2), child: child),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: BarButton(
            onScrim: true,
            selected: open,
            surface: BarButtonSurface.tinted,
            minWidth: metrics.pill,
            padding: EdgeInsets.symmetric(horizontal: metrics.touch ? 5 : 3),
            label: '${activity.title}, ${activity.detail}',
            tooltip: activity.title,
            onPressed: widget.onPressed,
            onSecondaryTap: widget.onSecondaryTap,
            child: AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiveRing(
                    activity: activity,
                    size: ring,
                    color: color,
                    track: ink.withValues(alpha: 0.26),
                    ink: activity.kind == LiveKind.microphone && !open
                        ? activity.state == LiveState.paused
                              ? ink.withValues(alpha: 0.7)
                              // Android's green for "an app is listening".
                              : const Color(0xFF7BE38B)
                        : ink,
                    onColor: open ? sys.controlOn : const Color(0xFF10202E),
                    error: open ? sys.onControlOn : const Color(0xFFFFB4AB),
                  ),
                  if (wide)
                    Padding(
                      padding: const EdgeInsets.only(left: 5, right: 5),
                      child: Text(activity.short),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
