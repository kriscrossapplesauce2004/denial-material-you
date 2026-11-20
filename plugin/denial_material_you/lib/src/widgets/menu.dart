import 'package:denial_flutter_sdk/input.dart';
import 'package:flutter/widgets.dart';

/// Menu contents that take the whole scene's input while open, so a click
/// anywhere, over an app window too, reaches the menu and closes it.
List<Widget> shellMenu(String debugLabel, List<Widget> children) => [
  ShellInputRegion(
    debugLabel: debugLabel,
    pointerPolicy: ShellPointerPolicy.fullScene,
    keyboardPolicy: ShellKeyboardPolicy.capture,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
];
