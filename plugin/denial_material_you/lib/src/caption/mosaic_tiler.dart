/// 1-click & `Super+T` Workspace Mosaic Auto-Tiler bridging [computeMosaicLayout]
/// to Denial's `denialBridgeProvider.placeWindow(...)`.
library;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/shell.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mosaic_tiler_math.dart';

export 'mosaic_tiler_math.dart';

/// Optional global callback invoked by the `denial_material_you.tileWorkspace`
/// `ShellAction` (`Super+T`) when invoked outside a widget build context.
Future<void> Function({MosaicLayout layout})? onTileWorkspaceAction;

/// Tiles all visible non-minimized user windows on the active workspace (or
/// specified [workspaceId]/[monitorId]) using [layout].
Future<int> tileActiveWorkspace(
  WidgetRef ref, {
  MosaicLayout layout = MosaicLayout.smartMosaic,
  int? monitorId,
  int? workspaceId,
}) async {
  final bridge = ref.read(denialBridgeProvider);
  final allWindows = ref.read(userAppWindowsProvider);
  if (allWindows.isEmpty) return 0;

  // Determine target monitor & workspace from focused window or first window.
  final anchor =
      ref.read(shellControllerProvider).foregroundWindow ?? allWindows.first;
  final targetMonitor = monitorId ?? anchor.monitorId;
  final targetWorkspace = workspaceId ?? anchor.workspaceId;

  final targets = <DenialWindow>[
    for (final w in allWindows)
      if (!w.minimized &&
          w.monitorId == targetMonitor &&
          w.workspaceId == targetWorkspace)
        w,
  ];
  if (targets.isEmpty) return 0;

  // Resolve output logical rect for exact 8px inner/outer gap math.
  final outputs =
      ref.read(displayLayoutProvider)?.outputs ?? const <DisplayOutput>[];
  var area = const MosaicRect(0, 0, 1920, 1080);
  for (final out in outputs) {
    if (out.monitorId == targetMonitor) {
      final r = out.logicalRect;
      area = MosaicRect(r.left, r.top, r.width, r.height);
      break;
    }
  }

  final rects = computeMosaicLayout(
    count: targets.length,
    workArea: area,
    layout: layout,
  );

  for (var i = 0; i < targets.length && i < rects.length; i++) {
    final norm = rects[i].normalizeWithin(area);
    await bridge.placeWindow(
      targets[i],
      DenialWindowPlace.area(
        Rect.fromLTWH(norm.left, norm.top, norm.width, norm.height),
      ),
    );
  }
  return targets.length;
}
