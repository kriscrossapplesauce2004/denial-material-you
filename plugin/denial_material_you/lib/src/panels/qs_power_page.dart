import 'dart:async';
import 'dart:io';

import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import 'qs_catalog.dart' show qsBatteryNote;
import 'qs_math.dart';
import 'qs_page.dart';

/// The power page: the battery, then lock, sleep and what ends the session.
/// Those last ones turn the page into a question that shows what is open.
class QsPowerPage extends ConsumerStatefulWidget {
  const QsPowerPage({
    required this.onBack,
    required this.onClose,
    required this.buildIcon,
    super.key,
  });

  final VoidCallback onBack;

  /// Closes the whole panel.
  final VoidCallback onClose;

  /// The icon of a window's app.
  final Widget Function(BuildContext context, String appId) buildIcon;

  @override
  ConsumerState<QsPowerPage> createState() => _QsPowerPageState();
}

class _QsPowerPageState extends ConsumerState<QsPowerPage> {
  /// What the page asks about.
  QsPowerChoice? _asking;

  /// Read once: it only says roughly how long.
  final String? _uptime = _readUptime();

  static String? _readUptime() {
    try {
      final text = File('/proc/uptime').readAsStringSync();
      return qsUptimeLabel(
        Duration(seconds: double.parse(text.split(' ').first).floor()),
      );
    } on Object {
      return null;
    }
  }

  static SessionPowerAction _action(QsPowerChoice choice) => switch (choice) {
    QsPowerChoice.lock => SessionPowerAction.lock,
    QsPowerChoice.suspend => SessionPowerAction.suspend,
    QsPowerChoice.hibernate => SessionPowerAction.hibernate,
    QsPowerChoice.logout => SessionPowerAction.logout,
    QsPowerChoice.restartDenial => SessionPowerAction.restartDenial,
    QsPowerChoice.reboot => SessionPowerAction.reboot,
    QsPowerChoice.powerOff => SessionPowerAction.powerOff,
  };

  static IconData _icon(QsPowerChoice choice) => switch (choice) {
    QsPowerChoice.lock => Icons.lock_outline_rounded,
    QsPowerChoice.suspend => Icons.bedtime_outlined,
    QsPowerChoice.hibernate => Icons.ac_unit_rounded,
    QsPowerChoice.logout => Icons.logout_rounded,
    QsPowerChoice.restartDenial => Icons.refresh_rounded,
    QsPowerChoice.reboot => Icons.restart_alt_rounded,
    QsPowerChoice.powerOff => Icons.power_settings_new_rounded,
  };

  void _choose(QsPowerChoice choice) {
    if (choice.alwaysConfirm || _action(choice).requiresConfirmation) {
      setState(() => _asking = choice);
    } else {
      _run(choice);
    }
  }

  void _run(QsPowerChoice choice) {
    final action = _action(choice);
    if (!ref.read(sessionPowerProvider).availabilityFor(action).enabled) return;
    final controller = ref.read(sessionPowerProvider.notifier);
    // The panel, and this page with it, is gone before the answer comes.
    final read = ProviderScope.containerOf(context).read;
    widget.onClose();
    unawaited(() async {
      await controller.request(action);
      if (read(sessionPowerProvider).confirmationAction == action) {
        await controller.confirm();
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionPowerProvider);
    final asking = _asking;
    return QsPage(
      title: asking == null ? 'Power' : asking.label,
      onBack: asking == null
          ? widget.onBack
          : () => setState(() => _asking = null),
      error: state.error,
      children: asking == null ? _choices(state) : _question(asking, state),
    );
  }

  List<Widget> _choices(SessionPowerState state) {
    final battery = ref.watch(upowerProvider).snapshot?.batteries.firstOrNull;
    final charge = battery?.percentage;
    final uptime = _uptime;
    SessionActionAvailability of(QsPowerChoice choice) =>
        state.availabilityFor(_action(choice));
    VoidCallback? tap(QsPowerChoice choice) =>
        !state.busy && of(choice).enabled ? () => _choose(choice) : null;
    Widget button(QsPowerChoice choice) => Expanded(
      child: _PowerCircle(
        icon: _icon(choice),
        label: choice.label,
        destructive: choice == QsPowerChoice.powerOff,
        why: of(choice).enabled ? null : of(choice).unavailableReason,
        onTap: tap(choice),
      ),
    );
    return [
      if (battery != null && charge != null) ...[
        QsPageHero(
          value: '${charge.round()}%',
          note: [
            qsBatteryNote(battery),
            if (uptime != null) 'on for $uptime',
          ].join(' · '),
        ),
        QsPageLevel(level: charge / 100),
      ] else if (uptime != null)
        QsPageHero(value: uptime, note: 'Since this computer was started'),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            button(QsPowerChoice.lock),
            button(QsPowerChoice.suspend),
            button(QsPowerChoice.logout),
            button(QsPowerChoice.reboot),
            button(QsPowerChoice.powerOff),
          ],
        ),
      ),
      const QsPageSection('More'),
      // Most computers are not set up for it.
      if (of(QsPowerChoice.hibernate).enabled)
        QsPageRow(
          icon: _icon(QsPowerChoice.hibernate),
          title: QsPowerChoice.hibernate.label,
          subtitle: 'Uses no power and keeps apps open',
          onTap: tap(QsPowerChoice.hibernate),
        ),
      QsPageRow(
        icon: _icon(QsPowerChoice.restartDenial),
        title: QsPowerChoice.restartDenial.label,
        subtitle: 'Starts only the desktop again',
        onTap: tap(QsPowerChoice.restartDenial),
      ),
    ];
  }

  List<Widget> _question(QsPowerChoice choice, SessionPowerState state) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final windows = ref.watch(userAppWindowsProvider);
    final apps = {for (final window in windows) window.appId}.toList();
    const shown = 6;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                _icon(choice),
                size: 34,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              choice.confirmPrompt,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(color: sys.onPanel),
            ),
            const SizedBox(height: 4),
            Text(
              switch (windows.length) {
                0 => 'No windows are open',
                1 => 'This window will close. Save your work first.',
                final n => '$n windows will close. Save your work first.',
              },
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(
                color: sys.onPanel.withValues(alpha: 0.75),
              ),
            ),
            if (apps.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  for (final app in apps.take(shown))
                    SizedBox.square(
                      dimension: 32,
                      child: FittedBox(child: widget.buildIcon(context, app)),
                    ),
                  if (apps.length > shown)
                    Text(
                      '+${apps.length - shown}',
                      style: text.labelLarge?.copyWith(color: sys.onPanel),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Row(
              spacing: QsLayoutMetrics.gap,
              children: [
                Expanded(
                  child: _PowerButton(
                    label: 'Cancel',
                    // Enter must not end the session by accident.
                    autofocus: true,
                    onTap: () => setState(() => _asking = null),
                  ),
                ),
                Expanded(
                  child: _PowerButton(
                    label: choice.verb,
                    destructive: true,
                    onTap: state.busy ? null : () => _run(choice),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }
}

/// A round button with its name under it. All of them are the same size.
class _PowerCircle extends StatelessWidget {
  const _PowerCircle({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.why,
  });

  static const double size = 60;

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  /// Why it can't be used now.
  final String? why;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final red = destructive && onTap != null;
    final alpha = onTap == null ? 0.38 : 1.0;
    final ink = (red ? scheme.onErrorContainer : sys.onPanel).withValues(
      alpha: alpha,
    );
    final button = Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Material(
              color: red ? scheme.errorContainer : sys.control,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                hoverColor: ink.withValues(alpha: 0.08),
                focusColor: ink.withValues(alpha: 0.12),
                child: SizedBox.square(
                  dimension: size,
                  child: Icon(icon, size: 26, color: ink),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13.5,
                color: sys.onPanel.withValues(alpha: alpha),
              ),
            ),
          ],
        ),
      ),
    );
    return why == null ? button : Tooltip(message: why, child: button);
  }
}

/// An answer to the page's question.
class _PowerButton extends StatelessWidget {
  const _PowerButton({
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool destructive;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final ink =
        (destructive && onTap != null ? scheme.onErrorContainer : sys.onPanel)
            .withValues(alpha: onTap == null ? 0.38 : 1);
    final name = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontSize: 15,
        color: ink,
        fontVariations: const [FontVariation('wght', 500)],
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: destructive && onTap != null
            ? scheme.errorContainer
            : sys.control,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          autofocus: autofocus,
          onTap: onTap,
          hoverColor: ink.withValues(alpha: 0.08),
          focusColor: ink.withValues(alpha: 0.12),
          child: SizedBox(height: 56, child: Center(child: name)),
        ),
      ),
    );
  }
}
