import 'package:denial_flutter_sdk/input.dart';
import 'package:flutter/material.dart';

import '../color/theme.dart';
import 'dismiss_all.dart';

/// Menu contents that capture the whole scene's input while open, so a click
/// anywhere — over an app window too — reaches the menu and closes it cleanly.
List<Widget> shellMenu(String debugLabel, List<Widget> children) => [
  ShellInputRegion(
    debugLabel: debugLabel,
    pointerPolicy: ShellPointerPolicy.fullScene,
    keyboardPolicy: ShellKeyboardPolicy.capture,
    // Dividers inside menus run edge to edge with air above and below.
    child: Builder(
      builder: (context) {
        final fg = Theme.of(context).menuButtonTheme.style?.foregroundColor
            ?.resolve(const <WidgetState>{});
        return DividerTheme(
          data: DividerThemeData(
            color: (fg ?? Colors.white).withValues(alpha: 0.16),
            thickness: 1,
            space: 13,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        );
      },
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

/// The right-click menu of every text field, in the same style as the other
/// menus. Pass it as `contextMenuBuilder`. It is built in the host's overlay,
/// outside the plugin's theme and strings, so it brings its own scope.
Widget shellTextMenu(BuildContext context, EditableTextState field) {
  final items = field.contextMenuButtonItems;
  if (items.isEmpty) return const SizedBox.shrink();
  final anchor = field.contextMenuAnchors.primaryAnchor;
  return MaterialYouScope(
    child: CustomSingleChildLayout(
      delegate: DesktopTextSelectionToolbarLayoutDelegate(anchor: anchor),
      child: ShellInputRegion(
        debugLabel: 'Material You text menu',
        child: Builder(
          builder: (context) {
            final sys = MaterialYouScope.of(context).sys;
            final text = Theme.of(context).textTheme.bodyMedium;
            return Material(
              color: sys.menu,
              elevation: 6,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items)
                        InkWell(
                          // The field keeps its focus and selection.
                          canRequestFocus: false,
                          onTap: item.onPressed,
                          hoverColor: sys.onPanel.withValues(alpha: 0.08),
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 160,
                              minHeight: 40,
                            ),
                            alignment: AlignmentDirectional.centerStart,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Text(
                              AdaptiveTextSelectionToolbar.getButtonLabel(
                                context,
                                item,
                              ),
                              style: text?.copyWith(
                                fontSize: 15,
                                color: sys.onPanel,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
