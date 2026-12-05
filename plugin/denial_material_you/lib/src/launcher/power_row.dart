import 'dart:async';

import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart';

import '../color/theme.dart';
import '../widgets/motion.dart';
import 'power_fab_menu.dart';
import 'launcher_math.dart';

/// Converge-style launcher footer row:
/// - Left: Calendar icon + real today's date & live status summary
/// - Right: 3 minimal M3E icon buttons (Settings, Lock, Power)
/// - Tapping Power smoothly expands a [SpringHeight] power strip with inline
///   [ButtonM3E] confirmation for Sleep, Restart, and Shut down.
class PowerRow extends ConsumerWidget {
  const PowerRow({
    required this.onActed,
    this.now,
    this.subtitle,
    this.onOpenSettings,
    this.onTapDate,
    super.key,
  });

  final VoidCallback onActed;
  final DateTime? now;
  final String? subtitle;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onTapDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final powerState = ref.watch(sessionPowerProvider);
    final controller = ref.read(sessionPowerProvider.notifier);
    final clockNow = now ?? ref.watch(clockProvider).value ?? DateTime.now();
    final theme = _ensureM3ETheme(Theme.of(context));

    return Theme(
      data: theme,
      child: _LauncherFooterBody(
        powerState: powerState,
        controller: controller,
        now: clockNow,
        subtitle: subtitle,
        onActed: onActed,
        onOpenSettings: onOpenSettings,
        onTapDate: onTapDate,
      ),
    );
  }
}

class _PowerActionSpec {
  const _PowerActionSpec({
    required this.action,
    required this.label,
    required this.confirmLabel,
    required this.icon,
    required this.destructive,
  });

  final SessionPowerAction action;
  final String label;
  final String confirmLabel;
  final IconData icon;
  final bool destructive;
}

const List<_PowerActionSpec> _powerMenuSpecs = <_PowerActionSpec>[
  _PowerActionSpec(
    action: SessionPowerAction.logout,
    label: 'Log out',
    confirmLabel: 'Log out',
    icon: Icons.logout_rounded,
    destructive: true,
  ),
  _PowerActionSpec(
    action: SessionPowerAction.suspend,
    label: 'Sleep',
    confirmLabel: 'Sleep',
    icon: Icons.bedtime_outlined,
    destructive: false,
  ),
  _PowerActionSpec(
    action: SessionPowerAction.reboot,
    label: 'Restart',
    confirmLabel: 'Restart',
    icon: Icons.restart_alt_rounded,
    destructive: true,
  ),
  _PowerActionSpec(
    action: SessionPowerAction.powerOff,
    label: 'Shut down',
    confirmLabel: 'Shut down',
    icon: Icons.power_settings_new_rounded,
    destructive: true,
  ),
];

class _LauncherFooterBody extends StatefulWidget {
  const _LauncherFooterBody({
    required this.powerState,
    required this.controller,
    required this.now,
    required this.onActed,
    this.subtitle,
    this.onOpenSettings,
    this.onTapDate,
  });

  final SessionPowerState powerState;
  final SessionPowerController controller;
  final DateTime now;
  final String? subtitle;
  final VoidCallback onActed;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onTapDate;

  @override
  State<_LauncherFooterBody> createState() => _LauncherFooterBodyState();
}

class _LauncherFooterBodyState extends State<_LauncherFooterBody> {
  Future<void> _execute(SessionPowerAction action) async {
    widget.onActed();
    await widget.controller.request(action);
    if (action.requiresConfirmation) {
      await widget.controller.confirm();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final dateText = formatLauncherFooterDate(widget.now);
    final subText = (widget.subtitle?.trim().isNotEmpty ?? false)
        ? widget.subtitle!.trim()
        : formatLauncherClock(widget.now);

    final lockEnabled = widget.powerState
        .availabilityFor(SessionPowerAction.lock)
        .enabled;
    final availablePower = <_PowerActionSpec>[
      for (final spec in _powerMenuSpecs)
        if (widget.powerState.availabilityFor(spec.action).enabled) spec,
    ];
    final effectivePowerSpecs = availablePower.isNotEmpty
        ? availablePower
        : _powerMenuSpecs;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark
            ? Colors.black.withValues(alpha: 0.16)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.34),
        border: Border(
          top: BorderSide(
            color: scheme.onSurface.withValues(alpha: dark ? 0.09 : 0.10),
            width: 0.75,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Squash(
                    scaleX: 0.03,
                    scaleY: 0.05,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        hoverColor: scheme.onSurface.withValues(alpha: 0.08),
                        onTap: widget.onTapDate ?? widget.onOpenSettings,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 17,
                                color: scheme.tertiary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      dateText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: scheme.onSurface,
                                            fontVariations:
                                                const <FontVariation>[
                                                  FontVariation('wght', 620),
                                                ],
                                          ),
                                    ),
                                    Text(
                                      subText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tabularFigures(
                                        theme.textTheme.labelSmall!.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Squash(
                  scaleX: 0.06,
                  scaleY: 0.08,
                  child: IconButtonM3E(
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    tooltip: 'Settings',
                    semanticLabel: 'Settings',
                    variant: IconButtonM3EVariant.standard,
                    size: IconButtonM3ESize.xs,
                    shape: IconButtonM3EShapeVariant.round,
                    onPressed: widget.onOpenSettings,
                  ),
                ),
                const SizedBox(width: 2),
                Squash(
                  scaleX: 0.06,
                  scaleY: 0.08,
                  child: IconButtonM3E(
                    icon: const Icon(Icons.lock_outline_rounded, size: 18),
                    tooltip: 'Lock',
                    semanticLabel: 'Lock',
                    variant: IconButtonM3EVariant.standard,
                    size: IconButtonM3ESize.xs,
                    shape: IconButtonM3EShapeVariant.round,
                    onPressed: widget.powerState.busy || !lockEnabled
                        ? null
                        : () => unawaited(_execute(SessionPowerAction.lock)),
                  ),
                ),
                const SizedBox(width: 2),
                PowerFabMenu(
                  enabled: !widget.powerState.busy,
                  items: <PowerFabItem>[
                    if (lockEnabled)
                      PowerFabItem(
                        icon: Icons.lock_outline_rounded,
                        label: 'Lock',
                        onPressed: () =>
                            unawaited(_execute(SessionPowerAction.lock)),
                      ),
                    for (final spec in effectivePowerSpecs)
                      PowerFabItem(
                        icon: spec.icon,
                        label: spec.label,
                        confirmLabel: spec.destructive
                            ? '${spec.confirmLabel} now'
                            : null,
                        onPressed:
                            widget.powerState
                                .availabilityFor(spec.action)
                                .enabled
                            ? () => unawaited(_execute(spec.action))
                            : null,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

ThemeData _ensureM3ETheme(ThemeData theme) {
  if (theme.extension<M3ETheme>() != null) return theme;
  return withM3ETheme(theme);
}
