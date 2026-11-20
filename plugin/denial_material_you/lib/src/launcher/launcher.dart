import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/popups.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/scheme.dart' show glassOpacity;
import '../color/theme.dart';
import '../preferences.dart';
import 'launcher_body.dart';

/// The launcher. As a panel it fills the place Denial gives it, whose glass
/// Denial draws; full screen it covers the output it was opened on. The
/// button beside the search box switches between them, and the choice is
/// remembered.
class MaterialYouLauncher extends ConsumerStatefulWidget {
  const MaterialYouLauncher({required this.launcher, super.key});

  final LauncherContext launcher;

  @override
  ConsumerState<MaterialYouLauncher> createState() =>
      _MaterialYouLauncherState();
}

class _MaterialYouLauncherState extends ConsumerState<MaterialYouLauncher> {
  final _body = GlobalKey<LauncherBodyState>();
  ShellPopupHandle? _fullScreen;
  final _fullFocus = FocusNode(debugLabel: 'Full-screen launcher search');

  @override
  void didUpdateWidget(MaterialYouLauncher old) {
    super.didUpdateWidget(old);
    if (!old.launcher.visible && widget.launcher.visible) {
      _body.currentState?.reset();
      if (ref.read(materialYouPreferencesProvider).launcherFullScreen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openFullScreen();
        });
      }
    }
  }

  @override
  void dispose() {
    _fullScreen?.close();
    _fullFocus.dispose();
    super.dispose();
  }

  /// The output under the panel, so the full-screen grid opens there.
  Rect? _outputRect() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final centre = box.localToGlobal(box.size.center(Offset.zero));
    final outputs =
        ref.read(displayLayoutProvider)?.outputs ?? const <DisplayOutput>[];
    for (final output in outputs) {
      if (!output.inputOnly && output.logicalRect.contains(centre)) {
        return output.logicalRect;
      }
    }
    return outputs.isEmpty ? null : outputs.first.logicalRect;
  }

  void _openFullScreen() {
    final rect = _outputRect();
    final data = LauncherData.of(widget.launcher);
    widget.launcher.onDismiss();
    // The launcher key pressed again while it is open closes it.
    if (_fullScreen case final open?) {
      open.close();
      _fullScreen = null;
      return;
    }
    final popups = ref.read(shellPopupControllerProvider.notifier);
    late final ShellPopupHandle handle;
    void close() {
      handle.close();
      if (identical(_fullScreen, handle)) _fullScreen = null;
    }

    handle = _fullScreen = popups.show(
      debugLabel: 'Full-screen launcher',
      keyName: 'denial_material_you.fullscreen_launcher',
      barrierColor: Colors.transparent,
      builder: (context, _) => _FullScreenLauncher(
        rect: rect,
        data: LauncherData(
          applications: data.applications,
          recentIds: data.recentIds,
          buildIcon: data.buildIcon,
          strings: data.strings,
          linkCursor: data.linkCursor,
          textCursor: data.textCursor,
          onLaunch: (id) {
            close();
            data.onLaunch(id);
          },
        ),
        focusNode: _fullFocus,
        onClose: close,
        onSmaller: () {
          close();
          _setFullScreen(false);
          showHostLauncher?.call();
        },
      ),
    );
  }

  void _setFullScreen(bool value) {
    final controller = ref.read(materialYouPreferencesProvider.notifier);
    controller.update(
      ref
          .read(materialYouPreferencesProvider)
          .copyWith(launcherFullScreen: value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shell = context.shellTheme;
    return MaterialYouScope(
      child: Builder(
        builder: (context) {
          final look = MaterialYouScope.of(context);
          final fill = look.scheme.surfaceContainer.withValues(
            alpha: glassOpacity(
              userOpacity: shell.effectivePanelOpacity,
              floor: look.glassFloor,
            ),
          );
          return MouseRegion(
            onEnter: (_) => widget.launcher.onEnter(),
            onExit: (_) => widget.launcher.onExit(),
            child: DecoratedBox(
              // Denial blurs behind the panel with this same radius.
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(shell.panelRadius),
                border: Border.all(
                  color: look.scheme.onSurface.withValues(alpha: 0.12),
                  width: 0.75,
                ),
              ),
              child: LauncherBody(
                key: _body,
                data: LauncherData.of(widget.launcher),
                fullScreen: false,
                searchFocusNode: widget.launcher.searchFocusNode,
                onClose: widget.launcher.onDismiss,
                onToggleFullScreen: () {
                  _setFullScreen(true);
                  _openFullScreen();
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Opens Denial's launcher panel. The bar sets it, since only surfaces get
/// the shell's services; null before any bar has mounted.
VoidCallback? showHostLauncher;

class _FullScreenLauncher extends StatelessWidget {
  const _FullScreenLauncher({
    required this.rect,
    required this.data,
    required this.focusNode,
    required this.onClose,
    required this.onSmaller,
  });

  final Rect? rect;
  final LauncherData data;
  final FocusNode focusNode;
  final VoidCallback onClose;
  final VoidCallback onSmaller;

  @override
  Widget build(BuildContext context) {
    final content = MaterialYouScope(
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          // No blur at full screen: a near-solid surface reads better over
          // windows, and costs nothing while the popup fades.
          return ColoredBox(
            color: scheme.surfaceContainerLowest.withValues(alpha: 0.94),
            child: LauncherBody(
              data: data,
              fullScreen: true,
              searchFocusNode: focusNode,
              onClose: onClose,
              onToggleFullScreen: onSmaller,
            ),
          );
        },
      ),
    );
    final r = rect;
    if (r == null) return content;
    return Stack(
      children: [Positioned.fromRect(rect: r, child: content)],
    );
  }
}
