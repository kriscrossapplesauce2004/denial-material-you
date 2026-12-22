import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'widgets/dismiss_all.dart';

/// Runs beside each bar, one per output, and does two things for tools that
/// draw over the whole screen, such as rishot:
///
/// * When a full-screen overlay layer appears, every plugin panel, menu and
///   the launcher close. An open one holds the keyboard, so the overlay
///   would never see Escape.
/// * It keeps `$XDG_RUNTIME_DIR/denial-windows.json` up to date: the windows
///   showing on each output, so a screenshot tool can grab one by clicking it.
class DesktopWatch extends ConsumerStatefulWidget {
  const DesktopWatch({
    required this.environment,
    required this.child,
    super.key,
  });

  final ShellSurfaceEnvironment environment;
  final Widget child;

  @override
  ConsumerState<DesktopWatch> createState() => _DesktopWatchState();
}

class _DesktopWatchState extends ConsumerState<DesktopWatch> {
  /// Every output with a bar, by monitor id. The first watch to start does
  /// the work for all of them.
  static final _outputs = <int, ShellSurfaceEnvironment>{};
  static _DesktopWatchState? _leader;
  static Timer? _write;
  static String? _written;

  Set<int> _overlays = {};

  int get _monitorId => widget.environment.output.monitorId;

  @override
  void initState() {
    super.initState();
    _outputs[_monitorId] = widget.environment;
    _leader ??= this;
    _overlays = _fullScreenOverlays(
      ref.read(shellControllerProvider).layerSurfaces,
    );
    _scheduleWrite(ref);
  }

  @override
  void didUpdateWidget(covariant DesktopWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.environment.output.monitorId;
    if (old != _monitorId) _outputs.remove(old);
    _outputs[_monitorId] = widget.environment;
    if (oldWidget.environment.workspaceId != widget.environment.workspaceId ||
        oldWidget.environment.output.logicalRect !=
            widget.environment.output.logicalRect) {
      _scheduleWrite(ref);
    }
    final before = oldWidget.environment, now = widget.environment;
    if (before.workspaceId != now.workspaceId ||
        before.overview != now.overview ||
        before.desktopVisible != now.desktopVisible ||
        before.locked != now.locked ||
        before.wallpaperSelectorVisible != now.wallpaperSelectorVisible) {
      _closeMenus();
    }
  }

  /// After the frame: a menu can't close while others are building.
  static void _closeMenus() => WidgetsBinding.instance.addPostFrameCallback(
    (_) => OpenSurfaces.closeMenus(),
  );

  @override
  void dispose() {
    _outputs.remove(_monitorId);
    if (identical(_leader, this)) _leader = null;
    super.dispose();
  }

  /// Overlay-layer surfaces covering at least half of their output.
  static Set<int> _fullScreenOverlays(List<DenialWindow> layers) {
    final found = <int>{};
    for (final layer in layers) {
      if (layer.contentKind != DenialWindowContentKind.layerShellOverlay) {
        continue;
      }
      final output = _outputs[layer.monitorId]?.output.logicalRect;
      final area = output == null ? 0.0 : output.width * output.height;
      final size = [
        layer.surfaceWidth * layer.surfaceHeight,
        layer.geometryWidth * layer.geometryHeight,
        (layer.width * layer.height).toDouble(),
      ].reduce((a, b) => a > b ? a : b);
      if (area > 0 && size >= area / 2) found.add(layer.objectId);
    }
    return found;
  }

  static void _scheduleWrite(WidgetRef ref) {
    _write?.cancel();
    _write = Timer(const Duration(milliseconds: 120), () {
      final leader = _leader;
      if (leader == null || !leader.mounted) return;
      _writeWindows(leader.ref.read(shellControllerProvider));
    });
  }

  static void _writeWindows(ShellState state) {
    final runtime = Platform.environment['XDG_RUNTIME_DIR'];
    if (runtime == null || runtime.isEmpty) return;
    final apps = state.openAppWindows;
    final windows = <Map<String, Object?>>[];
    for (var i = 0; i < apps.length; i++) {
      final w = apps[i];
      final env = _outputs[w.monitorId];
      if (env == null || w.minimized) continue;
      if (w.workspaceId != env.workspaceId && !w.pinned) continue;
      if (w.geometryWidth <= 0 || w.geometryHeight <= 0) continue;
      final origin = env.output.logicalRect.topLeft;
      windows.add({
        'output': env.output.name,
        // Logical pixels from the output's top-left corner.
        'x': (w.geometryX - origin.dx).round(),
        'y': (w.geometryY - origin.dy).round(),
        'w': w.geometryWidth.round(),
        'h': w.geometryHeight.round(),
        // Lower is nearer the front; the focused window is frontmost.
        'z': w.objectId == state.foregroundObjectId ? -1 : apps.length - 1 - i,
        'appId': w.appId,
        'title': w.title,
      });
    }
    final text = const JsonEncoder.withIndent(' ')
        .convert({'version': 1, 'windows': windows});
    if (text == _written) return;
    _written = text;
    try {
      final target = File('$runtime/denial-windows.json');
      final temporary = File('${target.path}.tmp')..writeAsStringSync(text);
      temporary.renameSync(target.path);
    } on FileSystemException {
      // A screenshot tool falls back to region and monitor capture.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (identical(_leader, this)) {
      ref.listen(shellControllerProvider.select((s) => s.layerSurfaces), (
        _,
        layers,
      ) {
        final now = _fullScreenOverlays(layers);
        if (now.difference(_overlays).isNotEmpty) OpenSurfaces.closeAll();
        _overlays = now;
      });
      ref.listen(
        shellControllerProvider.select(
          (s) => (s.openAppWindows, s.foregroundObjectId),
        ),
        (_, _) => _scheduleWrite(ref),
      );
      // Another window came forward, by a shortcut or on its own.
      ref.listen(shellControllerProvider.select((s) => s.foregroundObjectId), (
        before,
        now,
      ) {
        if (now != before && now != null && now != 0) _closeMenus();
      });
    }
    return widget.child;
  }
}
