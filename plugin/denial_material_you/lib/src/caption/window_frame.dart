import 'dart:async';

import 'package:denial_flutter_sdk/state.dart' show denialBridgeProvider;
import 'package:denial_flutter_sdk/window_frames.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences.dart';
import 'caption_context.dart';
import 'mosaic_tiler.dart';
import 'snap_layout_math.dart';
import 'snap_preview_overlay.dart';
import 'window_caption.dart';

/// The Material You window frame on Denial's own frame contract: touch-adaptive
/// `36 px` (mouse) / `44 px` (touch-first) title bar on top, no side border,
/// and an invisible `8 px` outer resize reach band.
class MaterialYouWindowFrame implements ShellWindowFrame {
  const MaterialYouWindowFrame({this.touchFirst = false});

  /// The title bar height with a mouse (`36 px`).
  static const double captionHeight = 36;

  /// The title bar height on touch-first profiles (`44 px`).
  static const double touchCaptionHeight = 44;

  /// How far outside the window a press still resizes it.
  static const double resizeReach = 8;

  final bool touchFirst;

  /// Computes dynamic margins for [touchFirst] profiles (`36 px` vs `44 px`).
  static DenialWindowFrameMargins marginsForProfile({
    required bool touchFirst,
  }) => DenialWindowFrameMargins(top: captionHeightFor(touchFirst: touchFirst));

  @override
  DenialWindowFrameMargins get margins =>
      marginsForProfile(touchFirst: touchFirst);

  /// A maximized window keeps its title bar.
  @override
  DenialWindowFrameMargins get maximizedMargins =>
      marginsForProfile(touchFirst: touchFirst);

  @override
  DenialWindowFrameMargins get reach =>
      const DenialWindowFrameMargins.all(resizeReach);

  @override
  Widget build(
    BuildContext context, {
    required ShellWindowFrameContext frame,
  }) => MaterialYouScope(child: _Frame(frame: frame));

  @override
  Widget buildReach(
    BuildContext context, {
    required ShellWindowFrameContext frame,
  }) => _Reach(frame: frame);
}

class _Frame extends ConsumerWidget {
  const _Frame({required this.frame});

  final ShellWindowFrameContext frame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bridge = ref.read(denialBridgeProvider);
    final window = frame.window;
    final services = frame.services;
    final workspaces = ref.watch(services.workspace(window.monitorId));
    final margins = frame.margins;

    void toggleMaximized() => unawaited(
      bridge.placeWindow(
        window,
        frame.maximized
            ? const DenialWindowPlace.restore()
            : const DenialWindowPlace.maximized(),
      ),
    );

    final prefs = ref.watch(materialYouPreferencesProvider);
    final density = MaterialYouScope.of(context).density;
    final touchFirst = prefs.touchDensity ?? density.touch;
    final captionHeight = margins.top > 0
        ? margins.top
        : captionHeightFor(touchFirst: touchFirst);

    void snapZone(Rect share) =>
        unawaited(bridge.placeWindow(window, DenialWindowPlace.area(share)));

    final caption = WindowCaptionContext(
      windowId: window.objectId,
      title: window.title,
      appId: window.appId,
      active: frame.active,
      maximized: frame.maximized,
      touchFirst: touchFirst,
      height: captionHeight,
      onMinimize: () => bridge.minimizeWindow(window),
      onToggleMaximize: toggleMaximized,
      onClose: () => bridge.closeWindow(window),
      // The compositor takes the drag over and moves the window itself.
      onMoveStart: () => bridge.beginWindowMove(window),
      onActivate: () {
        if (!frame.active) bridge.focusWindow(window);
      },
      onMoveUpdate: (_) {},
      onMoveEnd: snapDragPreviewController.endDrag,
      onDragGlobalUpdate: (globalPos) {
        if (!snapDragPreviewController.dragging) {
          snapDragPreviewController.beginDrag(
            cursor: globalPos,
            onCommitZone: snapZone,
          );
        }
        snapDragPreviewController.updateDrag(
          cursor: globalPos,
          screenSize: MediaQuery.sizeOf(context),
          barHeight: density.barHeight,
        );
      },
      onOpenWindowMenu: (_) {},
      workspaceId: window.workspaceId,
      workspaceCount: workspaces.count,
      onSnapZone: snapZone,
      onTileWorkspace: (layout) => unawaited(
        tileActiveWorkspace(
          ref,
          layout: layout,
          monitorId: window.monitorId,
          workspaceId: window.workspaceId,
        ),
      ),
      onMoveToWorkspace: (workspace) =>
          bridge.moveWindowToWorkspace(window, workspaceId: workspace),
      buildAppIcon: (context, size) => SizedBox.square(
        dimension: size,
        child: services.buildApplicationIcon(context, window.appId),
      ),
    );

    // Only the margins are painted: a see-through window shows what lies
    // under its content. The bar's colour fills behind the content's rounded
    // upper corners so they meet the title bar instead of leaving a notch.
    return IgnorePointer(
      ignoring: !frame.interactive,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (margins.top > 0)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: margins.top,
              child: MaterialYouWindowCaption(caption: caption),
            ),
          if (margins.top > 0 && !frame.maximized) ...[
            for (final left in const [true, false])
              Positioned(
                left: left ? 0 : null,
                right: left ? null : 0,
                top: margins.top,
                width: _contentCorner,
                height: _contentCorner,
                child: ColoredBox(color: _barColor(context, frame.active)),
              ),
          ],
          if (!frame.maximized) ..._topEdgeResize(window),
        ],
      ),
    );
  }

  /// Denial's window radius, plus a pixel for rounding to whole pixels.
  static const _contentCorner = 15.0;

  /// The title bar's own colour, as [MaterialYouWindowCaption] paints it.
  static Color _barColor(BuildContext context, bool active) {
    final scheme = Theme.of(context).colorScheme;
    return active
        ? scheme.surfaceContainerLow
        : Color.lerp(scheme.surfaceContainerLow, scheme.surface, 0.45)!;
  }

  /// A thin band along the top of the title bar resizes, as on every desktop.
  List<Widget> _topEdgeResize(DenialWindow window) => [
    _ResizeZone(
      window: window,
      edge: DenialWindowResizeEdge.top,
      left: 0,
      top: 0,
      right: 0,
      height: 4,
    ),
  ];
}

/// The invisible band around the window where a press resizes it.
class _Reach extends StatelessWidget {
  const _Reach({required this.frame});

  final ShellWindowFrameContext frame;

  static const _corner = 16.0;

  @override
  Widget build(BuildContext context) {
    final w = frame.window;
    final r = frame.reach;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (r.top > 0)
          _ResizeZone(
            window: w,
            edge: DenialWindowResizeEdge.top,
            left: 0,
            top: 0,
            right: 0,
            height: r.top,
          ),
        if (r.bottom > 0)
          _ResizeZone(
            window: w,
            edge: DenialWindowResizeEdge.bottom,
            left: 0,
            right: 0,
            bottom: 0,
            height: r.bottom,
          ),
        if (r.left > 0)
          _ResizeZone(
            window: w,
            edge: DenialWindowResizeEdge.left,
            left: 0,
            top: 0,
            bottom: 0,
            width: r.left,
          ),
        if (r.right > 0)
          _ResizeZone(
            window: w,
            edge: DenialWindowResizeEdge.right,
            top: 0,
            right: 0,
            bottom: 0,
            width: r.right,
          ),
        // Corners last, over the edges they join.
        _ResizeZone(
          window: w,
          edge: DenialWindowResizeEdge.topLeft,
          left: 0,
          top: 0,
          width: r.left + _corner,
          height: r.top + _corner,
        ),
        _ResizeZone(
          window: w,
          edge: DenialWindowResizeEdge.topRight,
          top: 0,
          right: 0,
          width: r.right + _corner,
          height: r.top + _corner,
        ),
        _ResizeZone(
          window: w,
          edge: DenialWindowResizeEdge.bottomLeft,
          left: 0,
          bottom: 0,
          width: r.left + _corner,
          height: r.bottom + _corner,
        ),
        _ResizeZone(
          window: w,
          edge: DenialWindowResizeEdge.bottomRight,
          right: 0,
          bottom: 0,
          width: r.right + _corner,
          height: r.bottom + _corner,
        ),
      ],
    );
  }
}

class _ResizeZone extends ConsumerWidget {
  const _ResizeZone({
    required this.window,
    required this.edge,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
  });

  final DenialWindow window;
  final DenialWindowResizeEdge edge;
  final double? left, top, right, bottom, width, height;

  MouseCursor get _cursor => switch (edge) {
    DenialWindowResizeEdge.top ||
    DenialWindowResizeEdge.bottom => SystemMouseCursors.resizeUpDown,
    DenialWindowResizeEdge.left ||
    DenialWindowResizeEdge.right => SystemMouseCursors.resizeLeftRight,
    DenialWindowResizeEdge.topLeft || DenialWindowResizeEdge.bottomRight =>
      SystemMouseCursors.resizeUpLeftDownRight,
    DenialWindowResizeEdge.topRight || DenialWindowResizeEdge.bottomLeft =>
      SystemMouseCursors.resizeUpRightDownLeft,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => Positioned(
    left: left,
    top: top,
    right: right,
    bottom: bottom,
    width: width,
    height: height,
    child: MouseRegion(
      cursor: _cursor,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) =>
            ref.read(denialBridgeProvider).beginWindowResize(window, edge),
      ),
    ),
  );
}
