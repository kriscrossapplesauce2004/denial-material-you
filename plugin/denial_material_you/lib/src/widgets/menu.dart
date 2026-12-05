import 'package:denial_flutter_sdk/input.dart';
import 'package:flutter/material.dart';

import 'dismiss_all.dart';

/// Menu contents that capture the whole scene's input while open, so a click
/// anywhere — over an app window too — reaches the menu and closes it cleanly.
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

/// A Material 3 [MenuAnchor] pre-wired with Denial's full-scene input capture
/// so desktop context menus, app-pill menus, and caption menus dismiss cleanly
/// when clicking any window or pressing Escape.
class ShellMenuAnchor extends StatefulWidget {
  const ShellMenuAnchor({
    required this.debugLabel,
    required this.menuChildren,
    required this.builder,
    this.controller,
    this.alignmentOffset,
    this.onOpen,
    this.onClose,
    this.child,
    super.key,
  });

  final String debugLabel;
  final List<Widget> menuChildren;
  final MenuAnchorChildBuilder builder;
  final MenuController? controller;
  final Offset? alignmentOffset;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;
  final Widget? child;

  @override
  State<ShellMenuAnchor> createState() => _ShellMenuAnchorState();
}

class _ShellMenuAnchorState extends State<ShellMenuAnchor> {
  final _own = MenuController();
  MenuController get _controller => widget.controller ?? _own;

  @override
  void initState() {
    super.initState();
    OpenSurfaces.register(this, () {
      if (_controller.isOpen) _controller.close();
    });
  }

  @override
  void dispose() {
    OpenSurfaces.unregister(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _controller,
      alignmentOffset: widget.alignmentOffset,
      onOpen: widget.onOpen,
      onClose: widget.onClose,
      menuChildren: shellMenu(widget.debugLabel, widget.menuChildren),
      builder: widget.builder,
      child: widget.child,
    );
  }
}
