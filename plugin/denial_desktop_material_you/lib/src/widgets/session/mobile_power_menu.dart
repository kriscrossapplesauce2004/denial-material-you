import 'dart:async';

import 'package:material_ui/material_ui.dart'
    show CircularProgressIndicator, Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/effects.dart';
import 'package:denial_flutter_sdk/glass_configuration.dart';
import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/popups.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart'
    show hapticsServiceProvider;
import 'package:denial_flutter_sdk/tokens.dart';

import '../google/google_look.dart';
import '../google/google_motion.dart';

/// The phone's power menu: lock, restart Denial, restart and power off as four
/// large circles in a card, two by two. All but lock ask for a second tap on
/// the same button, which lights up and says what will close. Restarting
/// Denial is left out while locked: Denial starts unlocked.
void showMobilePowerMenu(WidgetRef ref) {
  final controller = ref.read(sessionPowerProvider.notifier);
  // A confirmation left from a menu closed while it asked starts over.
  controller.cancelConfirmation();
  unawaited(controller.refresh());
  ref
      .read(shellPopupControllerProvider.notifier)
      .show(
        keyName: 'mobile-power-menu',
        debugLabel: 'Mobile power menu',
        pointerPolicy: ShellPointerPolicy.fullScene,
        keyboardPolicy: ShellKeyboardPolicy.capture,
        dismissPolicy: ShellDismissPolicy.outsideTapAndEscape,
        builder: (_, handle) => _MobilePowerMenu(onClose: handle.close),
      );
}

class _MobilePowerMenu extends ConsumerWidget {
  const _MobilePowerMenu({required this.onClose});

  final VoidCallback onClose;

  static const List<SessionPowerAction> _actions = [
    SessionPowerAction.lock,
    SessionPowerAction.restartDenial,
    SessionPowerAction.reboot,
    SessionPowerAction.powerOff,
  ];

  static const double _radius = 36;
  static const double _gap = 24;
  static double _width(int columns) =>
      _MobilePowerButton.width * columns + 4 * (columns - 1);

  void _press(WidgetRef ref, SessionPowerAction action) {
    final state = ref.read(sessionPowerProvider);
    final controller = ref.read(sessionPowerProvider.notifier);
    if (state.busy) return;
    ref.read(hapticsServiceProvider).pulse();
    if (state.confirmationAction == action) {
      unawaited(controller.confirm());
      return;
    }
    controller.cancelConfirmation();
    unawaited(controller.request(action));
    if (!action.requiresConfirmation) onClose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionPowerProvider);
    final locked = ref.watch(
      shellControllerProvider.select((shell) => shell.locked),
    );
    final actions = locked
        ? _actions.where((action) => action != SessionPowerAction.restartDenial)
        : _actions;
    final l10n = context.l10n;
    final armed = state.confirmationAction;
    final note = switch (armed) {
      SessionPowerAction.restartDenial => l10n.mobilePowerTapToRestartDenial,
      SessionPowerAction.reboot => l10n.mobilePowerTapToRestart,
      SessionPowerAction.powerOff => l10n.mobilePowerTapToPowerOff,
      _ when state.error != null => l10n.powerSessionRequestError,
      _ when state.initialized && !state.snapshot.serviceAvailable =>
        l10n.powerSessionUnavailable,
      _ => null,
    };
    // On its side a phone has no room for two rows and what they ask.
    final view = MediaQuery.sizeOf(context);
    final columns = view.height < 480 && view.width >= _width(4) + 64 ? 4 : 2;
    // How much is open is nobody's business on the lock screen.
    final open = locked ? 0 : ref.watch(userAppWindowsProvider).length;
    final scheme = GoogleLook.of(context);
    // Only the card itself is glass; what lies on it is solid, as elsewhere.
    final solid = ShellTheme.of(context);
    final material = GoogleLook.glassOf(context);
    final glass = material.transparencyMode != ShellTransparencyMode.off;
    final radius = BorderRadius.circular(_radius);
    return SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Center(
        // Taps on the island stay on it; the scrim around it closes.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: l10n.mobilePowerMenuSemantics,
            child: ShellTheme(
              data: material,
              child: ShellBackdropBlur(
                blur: glass,
                borderRadius: radius,
                child: ShellTheme(
                  data: solid,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: glass
                          ? scheme.surfaceContainer.withValues(alpha: 0.86)
                          : scheme.surfaceContainer,
                      borderRadius: radius,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, _gap, 14, _gap),
                      child: SizedBox(
                        width: _width(columns),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 4,
                              runSpacing: 20,
                              children: [
                                for (final action in actions)
                                  _MobilePowerButton(
                                    action: action,
                                    enabled:
                                        !state.busy &&
                                        state.availabilityFor(action).enabled,
                                    armed: armed == action,
                                    busy: state.busyAction == action,
                                    onPressed: () => _press(ref, action),
                                  ),
                              ],
                            ),
                            AnimatedSize(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : Motion.cardSettle,
                              curve: Motion.md3EmphasizedDecelerate,
                              child: note == null
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 18),
                                      child: Text(
                                        armed == null || open == 0
                                            ? note
                                            : '$note\n${open == 1 ? '1 open app closes' : '$open open apps close'}',
                                        textAlign: TextAlign.center,
                                        style: ShellText.base.copyWith(
                                          color: armed == null
                                              ? context
                                                    .shellColors
                                                    .textSecondary
                                              : context.shellColors.panelText,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                            ),
                          ],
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
  }
}

class _MobilePowerButton extends StatefulWidget {
  const _MobilePowerButton({
    required this.action,
    required this.enabled,
    required this.armed,
    required this.busy,
    required this.onPressed,
  });

  static const double size = 96;

  /// Room for a name longer than the circle is wide.
  static const double width = size + 20;

  final SessionPowerAction action;

  final bool enabled;

  /// Tapped once: the next tap does it.
  final bool armed;
  final bool busy;
  final VoidCallback onPressed;

  @override
  State<_MobilePowerButton> createState() => _MobilePowerButtonState();
}

class _MobilePowerButtonState extends State<_MobilePowerButton> {
  static const double _size = _MobilePowerButton.size;
  static const double _iconSize = 32;

  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final l10n = context.l10n;
    final powerOff = widget.action == SessionPowerAction.powerOff;
    // They look alike until one is armed, which fills it with its color.
    final (Color fill, Color foreground) = !widget.enabled
        ? (
            scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            scheme.onSurface.withValues(alpha: 0.4),
          )
        : widget.armed
        ? powerOff
              ? (scheme.error, scheme.onError)
              : (scheme.primary, scheme.onPrimary)
        : (scheme.secondaryContainer, scheme.onSecondaryContainer);
    final label = switch (widget.action) {
      SessionPowerAction.lock => l10n.powerActionLock,
      SessionPowerAction.restartDenial => l10n.powerActionRestartDenial,
      SessionPowerAction.reboot => l10n.powerActionRestart,
      _ => l10n.powerActionPowerOff,
    };
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled ? (_) => _setPressed(true) : null,
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.enabled ? widget.onPressed : null,
        child: GoogleSpring(
          value: _pressed ? 0.95 : 1,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: SizedBox(
            width: _MobilePowerButton.width,
            child: Column(
              children: [
                GoogleSurface(
                  width: _size,
                  height: _size,
                  color: fill,
                  radius: _size / 2,
                  child: Center(
                    child: SizedBox.square(
                      dimension: _iconSize,
                      child: widget.busy
                          ? Padding(
                              padding: const EdgeInsets.all(3),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: foreground,
                              ),
                            )
                          : Icon(
                              _icon(widget.action),
                              size: _iconSize,
                              color: foreground,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: ShellText.base.copyWith(
                    color: scheme.onSurface.withValues(
                      alpha: widget.enabled ? 1 : 0.4,
                    ),
                    fontSize: 15,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _icon(SessionPowerAction action) => switch (action) {
    SessionPowerAction.lock => Icons.lock_rounded,
    SessionPowerAction.restartDenial => Icons.refresh_rounded,
    SessionPowerAction.reboot => Icons.restart_alt_rounded,
    _ => Icons.power_settings_new_rounded,
  };
}
