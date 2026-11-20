import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _actions = [
  (SessionPowerAction.lock, 'Lock', Icons.lock_outline_rounded),
  (SessionPowerAction.suspend, 'Sleep', Icons.bedtime_outlined),
  (SessionPowerAction.reboot, 'Restart', Icons.restart_alt_rounded),
  (SessionPowerAction.powerOff, 'Shut down', Icons.power_settings_new_rounded),
];

String _label(SessionPowerAction action) => switch (action) {
  SessionPowerAction.lock => 'Lock',
  SessionPowerAction.logout => 'Sign out',
  SessionPowerAction.restartDenial => 'Restart desktop',
  SessionPowerAction.suspend => 'Sleep',
  SessionPowerAction.hibernate => 'Hibernate',
  SessionPowerAction.reboot => 'Restart',
  SessionPowerAction.powerOff => 'Shut down',
};

/// Lock, sleep, restart and shut down, right-aligned. Actions that need a
/// second word turn the row into a confirm strip in place.
class PowerRow extends ConsumerWidget {
  const PowerRow({required this.onActed, super.key});

  /// Called once an action is under way, so the launcher can close.
  final VoidCallback onActed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionPowerProvider);
    final power = ref.read(sessionPowerProvider.notifier);
    final text = Theme.of(context).textTheme;
    final pending = state.confirmationAction;

    if (pending != null) {
      return SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text('${_label(pending)}?', style: text.titleSmall),
            ),
            TextButton(
              onPressed: power.cancelConfirmation,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: state.busy
                  ? null
                  : () {
                      onActed();
                      power.confirm();
                    },
              child: Text(_label(pending)),
            ),
          ],
        ),
      );
    }

    final available = [
      for (final a in _actions)
        if (state.availabilityFor(a.$1).enabled) a,
    ];
    if (available.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 48,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (action, label, icon) in available)
            IconButton(
              tooltip: label,
              onPressed: state.busy
                  ? null
                  : () {
                      if (!action.requiresConfirmation) onActed();
                      power.request(action);
                    },
              icon: Icon(icon),
            ),
        ],
      ),
    );
  }
}
