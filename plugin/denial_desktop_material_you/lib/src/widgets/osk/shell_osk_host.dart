import 'package:denial_flutter_sdk/models.dart'
    show DenialKeyboardConfiguration;
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/osk_fit.dart';
import '../../state/osk_split.dart';
import '../../state/osk_typing.dart';
import '../../state/phone_desk.dart';
import '../../state/reference_shell_controller.dart';
import '../../state/reference_shell_profile.dart';
import '../input_deck/input_deck_touchpad.dart';
import 'osk_brain.dart';
import 'osk_clipboard.dart';
import 'osk_edit.dart';
import 'osk_emoji.dart';
import 'osk_layouts.dart';
import 'osk_more.dart';
import 'osk_offers.dart';
import 'osk_options.dart';
import 'osk_text.dart';
import 'osk_tools.dart';
import 'shell_osk_panel.dart';

/// Connects [ShellOskPanel] to the compositor bridge, haptics, active layout,
/// predictions, glide typing, and fcitx5 input methods.
///
/// Shared by both the slide-in edge sheet and the input-deck keyboard so both
/// presentations behave identically and differ only in layout and chrome.
class ShellOskHost extends ConsumerWidget {
  const ShellOskHost({
    super.key,
    this.presentation = ShellOskPresentation.sheet,
    this.bridge,
    this.shortcuts = false,
    this.onShortcutsChanged,
    this.onStripDragStart,
    this.onStripDragUpdate,
    this.onStripDragEnd,
    this.onStripDragCancel,
  });

  final ShellOskPresentation presentation;
  final DenialBridge? bridge;
  final bool shortcuts;
  final ValueChanged<bool>? onShortcutsChanged;
  final VoidCallback? onStripDragStart;
  final ValueChanged<double>? onStripDragUpdate;
  final ValueChanged<double>? onStripDragEnd;
  final VoidCallback? onStripDragCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DenialBridge activeBridge = bridge ?? ref.read(denialBridgeProvider);
    final brain = ref.watch(oskBrainProvider(activeBridge));
    final habits = ref.watch(oskTypingProvider);
    final haptics = ref.read(hapticsServiceProvider);
    // Read now: the keyboard lets go of Super as it closes, after this
    // widget is gone.
    final shell = ref.read(referenceShellProvider.notifier);
    final (vibrate, swipeVibrate, osk) = ref.watch(
      shellSettingsProvider.select(
        (settings) => (
          settings.sound.keyboardVibration,
          settings.sound.swipeVibration,
          settings.osk,
        ),
      ),
    );
    final keyboard =
        ref.watch(
          keyboardConfigurationProvider.select((state) => state.configuration),
        ) ??
        const DenialKeyboardConfiguration.defaults();
    final layout = keyboard.active;
    // In desktop mode the sheet carries the input deck's touchpad, where
    // its split board has the room.
    final desktop =
        presentation == ShellOskPresentation.sheet &&
        ref.watch(effectiveShellPresentationProvider) ==
            ReferenceShellProfile.desktop;
    final touchpadSettings = desktop
        ? ref.watch(
            shellSettingsProvider.select((settings) => settings.inputDeck),
          )
        : null;
    final settingsController = ref.read(shellSettingsProvider.notifier);

    // Nothing copied, and no code from a message, shows on a locked phone.
    final tools =
        presentation == ShellOskPresentation.sheet &&
            !ref.watch(referenceShellProvider.select((state) => state.locked))
        ? _tools
        : null;

    final String? layoutName;
    final VoidCallback? onNextLayout;
    if (osk.canCyclePredictionLanguage) {
      layoutName = osk.predictionLanguageLabel;
      onNextLayout = settingsController.cycleOskPredictionLanguage;
    } else if (keyboard.layouts.length > 1) {
      layoutName = layout.label;
      onNextLayout = activeBridge.nextKeyboardLayout;
    } else {
      layoutName = null;
      onNextLayout = null;
    }

    return ShellOskPanel(
      presentation: presentation,
      layout: oskLetterLayout(layout.layout, layout.variant),
      layoutName: layoutName,
      onNextLayout: onNextLayout,
      onKeyDown: vibrate ? haptics.tick : null,
      onControlDown: vibrate ? haptics.pulse : null,
      onHold: vibrate ? haptics.pulse : null,
      onSwipeKey: vibrate && swipeVibrate ? haptics.textureTick : null,
      onSlide: vibrate ? haptics.textureTick : null,
      fit: ref.watch(oskFitProvider),
      onHand: (hand) {
        final fit = ref.read(oskFitProvider);
        ref.read(oskFitProvider.notifier).change(fit.copyWith(hand: hand));
      },
      autocorrect: habits.autocorrect == null
          ? osk.autocorrect
          : habits.autocorrect != OskAutocorrect.off,
      showKeyPopup: osk.keyPopup,
      split: ref.watch(oskSplitProvider),
      onKey: (intent) => sendShellOskIntent(activeBridge, intent),
      onSuperChanged: (pressed) {
        shell.noteKeyboardSuper(pressed);
        if (pressed) {
          activeBridge.pressKeyboardKey('Super');
        } else {
          activeBridge.releaseKeyboardKey('Super');
        }
      },
      tools: tools,
      shortcuts: shortcuts,
      onShortcutsChanged: onShortcutsChanged,
      onStripDragStart: onStripDragStart,
      onStripDragUpdate: onStripDragUpdate,
      onStripDragEnd: onStripDragEnd,
      onStripDragCancel: onStripDragCancel,
      onClose: presentation == ShellOskPresentation.sheet
          ? shell.dismissEdgePanel
          : null,
      touchpad: touchpadSettings == null
          ? null
          : InputDeckTouchpad(bridge: activeBridge, settings: touchpadSettings),
      textInputState: activeBridge.currentTextInputState,
      textInputStates: activeBridge.textInputStates,
      predictions: brain.answers,
      onPredict: brain.question,
      odds: habits.likelyKeys ? () => brain.odds : null,
      onLearn: brain.learn,
      onSwipe: (swipe) => activeBridge.requestSwipePrediction(
        serial: swipe.serial,
        x: swipe.x,
        y: swipe.y,
        milliseconds: swipe.milliseconds,
      ),
      inputMethodPanels: activeBridge.inputMethodPanels,
      inputMethodPanel: activeBridge.currentInputMethodPanel,
      onInputMethod: activeBridge.switchInputMethod,
      onCandidate: activeBridge.selectInputMethodCandidate,
      onCandidatePage: (forward) =>
          activeBridge.turnInputMethodPage(forward: forward),
    );
  }
}

final _tools = OskTools(
  tray: (context, tray, typing) => switch (tray) {
    OskTray.more => OskMoreTray(typing: typing),
    OskTray.emoji => OskEmojiTray(typing: typing),
    OskTray.clipboard => OskClipboardTray(typing: typing),
    OskTray.edit => OskEditTray(typing: typing),
    OskTray.options => OskOptionsTray(typing: typing),
    OskTray.text => OskTextTray(typing: typing),
  },
  offer: (context, typing, idle) => OskOffer(typing: typing, idle: idle),
  search: (context, query, typing) =>
      OskEmojiSearch(query: query, typing: typing),
);

void sendShellOskIntent(DenialBridge bridge, ShellOskKeyIntent intent) {
  // Alt is held around the key; Ctrl travels with it. Super is already
  // down: the keyboard holds it between two taps.
  if (intent.alt) bridge.pressKeyboardKey('Alt');
  switch (intent.action) {
    case ShellOskKeyAction.text:
      bridge.sendKeyboardText(intent.text ?? '');
    case ShellOskKeyAction.key:
      bridge.sendKeyboardKey(intent.key ?? '', ctrl: intent.ctrl);
    case ShellOskKeyAction.space:
      if (intent.ctrl || intent.alt || intent.superKey) {
        bridge.sendKeyboardKey(intent.key ?? 'space', ctrl: intent.ctrl);
      } else {
        bridge.sendKeyboardText(' ');
      }
    case ShellOskKeyAction.backspace:
      bridge.sendKeyboardKey(intent.key ?? 'BackSpace', ctrl: intent.ctrl);
    case ShellOskKeyAction.enter:
      bridge.sendKeyboardKey(intent.key ?? 'Return', ctrl: intent.ctrl);
    case ShellOskKeyAction.replace:
      bridge.sendKeyboardReplace(intent.replaced ?? '', intent.text ?? '');
  }
  if (intent.alt) bridge.releaseKeyboardKey('Alt');
}
