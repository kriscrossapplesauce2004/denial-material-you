import 'dart:ui'
    show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:denial_flutter_sdk/input.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import 'dismiss_all.dart';

/// Menu contents that capture the whole scene's input while open, so a press
/// anywhere, over an app window too, reaches the menu and closes it.
///
/// A press on what the menu belongs to only closes it. With [reopens] a
/// right-click there brings it up again under the pointer, as on the desktop.
List<Widget> shellMenu(
  String debugLabel,
  List<Widget> children, {
  bool reopens = false,
}) => [
  ShellInputRegion(
    debugLabel: debugLabel,
    pointerPolicy: ShellPointerPolicy.fullScene,
    keyboardPolicy: ShellKeyboardPolicy.capture,
    child: _MenuCloser(
      reopens: reopens,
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
  ),
];

/// Puts its menu away on a press outside it, on Escape, when another menu
/// opens and with [OpenSurfaces]. It exists only while the menu is open.
///
/// Flutter's own outside-tap handling is not enough here: it takes what a menu
/// is attached to for a part of the menu, which for the desktop's is the whole
/// desktop, and it misses presses where nothing is drawn.
class _MenuCloser extends StatefulWidget {
  const _MenuCloser({required this.reopens, required this.child});

  final bool reopens;
  final Widget child;

  @override
  State<_MenuCloser> createState() => _MenuCloserState();
}

class _MenuCloserState extends State<_MenuCloser> {
  static final _open = <_MenuCloserState>{};

  MenuController? _menu;

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    HardwareKeyboard.instance.addHandler(_key);
    OpenSurfaces.register(this, _close, menu: true);
    final others = List.of(_open);
    _open.add(this);
    if (others.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final other in others) {
          other._close();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _menu = MenuController.maybeOf(context);
  }

  @override
  void dispose() {
    _open.remove(this);
    OpenSurfaces.unregister(this);
    HardwareKeyboard.instance.removeHandler(_key);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    super.dispose();
  }

  void _close() {
    if (mounted && (_menu?.isOpen ?? false)) _menu!.close();
  }

  bool _key(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !(_menu?.isOpen ?? false)) {
      return false;
    }
    _close();
    return true;
  }

  void _pointer(PointerEvent event) {
    if (event is! PointerDownEvent || !mounted) return;
    final panel = context.findAncestorRenderObjectOfType<RenderTapRegion>();
    if (panel == null) return;
    final anchor = _anchor(panel.groupId);
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, event.position, event.viewId);
    var onAnchor = false;
    for (final entry in hit.path) {
      final region = entry.target;
      if (region is! RenderTapRegion || region.groupId != panel.groupId) {
        continue;
      }
      // The menu itself or one of its submenus.
      if (!identical(region, anchor)) return;
      onAnchor = true;
    }
    _close();
    final again = widget.reopens && event.buttons & kSecondaryButton != 0;
    if (onAnchor && !again) {
      GestureBinding.instance.gestureArena
          .add(event.pointer, _Swallow())
          .resolve(GestureDisposition.accepted);
    }
  }

  /// What the menu belongs to, which shares the menu's tap group.
  RenderTapRegion? _anchor(Object? group) {
    RenderTapRegion? found;
    context.visitAncestorElements((element) {
      if (element.widget is! OverlayPortal) return true;
      RenderObject? at = element.renderObject;
      while (at != null && found == null) {
        if (at is RenderTapRegion && at.groupId == group) {
          found = at;
          break;
        }
        RenderObject? next;
        at.visitChildren((child) => next ??= child);
        at = next;
      }
      return false;
    });
    return found;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Wins a press, so nothing under it takes it for a click.
class _Swallow extends GestureArenaMember {
  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {}
}

/// A [MenuAnchor] with [shellMenu] around its entries.
class ShellMenuAnchor extends StatelessWidget {
  const ShellMenuAnchor({
    required this.debugLabel,
    required this.menuChildren,
    required this.builder,
    this.controller,
    this.alignmentOffset,
    this.onOpen,
    this.onClose,
    this.reopens = false,
    this.within,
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

  /// See [shellMenu].
  final bool reopens;

  /// The part of the scene the menu stays in, such as the work area, so it
  /// covers neither the top bar nor the taskbar.
  final Rect? within;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scene = Offset.zero & media.size;
    final within = this.within?.intersect(scene);
    final anchor = MenuAnchor(
      controller: controller,
      alignmentOffset: alignmentOffset,
      onOpen: onOpen,
      onClose: onClose,
      menuChildren: shellMenu(debugLabel, menuChildren, reopens: reopens),
      builder: within == null
          ? builder
          : (context, menu, child) =>
                MediaQuery(data: media, child: builder(context, menu, child)),
      child: child,
    );
    if (within == null || within.isEmpty) return anchor;
    // Flutter resets the padding for what floats, but it keeps menus, submenus
    // too, off the hinges of a display. So all the rest is a hinge.
    const far = 1e6;
    return MediaQuery(
      data: media.copyWith(
        displayFeatures: [
          for (final strip in [
            Rect.fromLTRB(-far, -far, far, within.top + 4),
            Rect.fromLTRB(-far, within.bottom - 4, far, far),
            if (within.left > scene.left)
              Rect.fromLTRB(-far, -far, within.left, far),
            if (within.right < scene.right)
              Rect.fromLTRB(within.right, -far, far, far),
          ])
            DisplayFeature(
              bounds: strip,
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.unknown,
            ),
        ],
      ),
      child: anchor,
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
