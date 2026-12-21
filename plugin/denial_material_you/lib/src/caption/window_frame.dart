import 'dart:async';

import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/state.dart'
    show denialBridgeProvider, displayLayoutProvider;
import 'package:denial_flutter_sdk/window_frames.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bar/bar_math.dart' show formatAppDisplayName, normalizeBarAppId;
import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/motion.dart';
import 'caption_context.dart';
import 'mosaic_tiler.dart';
import 'snap_layout_math.dart';
import 'snap_preview_overlay.dart';
import 'window_caption.dart';

/// Material You + Googlebook OS window frame on Denial's frame contract:
/// - `1 px` neutral hairline on every side, the same focused or not: focus
///   shows in the title bar's colour, as on a Googlebook. It stays a whole
///   pixel because `deniald` rounds margins to integers.
/// - `37 px` (mouse) / `45 px` (touch) top chrome on windows with a
///   server-side title bar, edge-to-edge when maximized.
/// - Corners take Denial's own window rounding setting. Stock Denial keeps the
///   content and shadow of a plugin-framed window square, so the bottom
///   corners need `patches/denial-desktop-plugin-frame-corners.patch`.
/// - Invisible `10 px` outer resize reach band around floating windows.
class MaterialYouWindowFrame implements ShellWindowFrame {
  const MaterialYouWindowFrame({this.touchFirst = false});

  /// Outer focus border thickness on floating windows (left, right, bottom,
  /// and above the title bar). Must stay an integer logical pixel value so
  /// `deniald`'s `round() as i32` matches Flutter's `Padding` exactly.
  static const double borderWidth = 1.0;

  /// The total top frame height with a mouse (`36 px` caption + `1 px` border).
  static const double captionHeight = 37;

  /// The total top frame height on touch-first profiles (`44 px` + `1 px`).
  static const double touchCaptionHeight = 45;

  /// How far outside the window a press still resizes it.
  static const double resizeReach = 10;

  final bool touchFirst;

  /// Computes floating margins (`left/right/bottom: 1 px`, `top: 37 / 45`).
  static DenialWindowFrameMargins marginsForProfile({
    required bool touchFirst,
  }) => DenialWindowFrameMargins(
    left: borderWidth,
    top: captionHeightFor(touchFirst: touchFirst) + borderWidth,
    right: borderWidth,
    bottom: borderWidth,
  );

  /// Maximized windows stay edge-to-edge (no side/bottom border) and keep the
  /// title bar (`36 / 44 px`) on SSD windows.
  static DenialWindowFrameMargins maximizedMarginsForProfile({
    required bool touchFirst,
  }) => DenialWindowFrameMargins(top: captionHeightFor(touchFirst: touchFirst));

  @override
  DenialWindowFrameMargins get margins =>
      marginsForProfile(touchFirst: touchFirst);

  @override
  DenialWindowFrameMargins get maximizedMargins =>
      maximizedMarginsForProfile(touchFirst: touchFirst);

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
    final apps = ref.watch(services.applications);
    final allWindows = ref.watch(userAppWindowsProvider);
    final displayOutputs =
        ref.watch(displayLayoutProvider)?.outputs ?? const [];
    final margins = frame.margins;
    final topBorder = margins.left;
    final hasTitleBar = margins.top > topBorder + 1.0;

    final look = MaterialYouScope.of(context);
    final density = look.density;
    final sys = look.sys;
    final prefs = ref.watch(materialYouPreferencesProvider);
    final touchFirst = prefs.touchDensity ?? density.touch;

    // Only build the full title-bar caption context when this window actually
    // has a server-side title bar (`margins.top > margins.left`).
    WindowCaptionContext? caption;
    if (hasTitleBar) {
      final normalizedId = normalizeBarAppId(window.appId);
      String? catalogName;
      String? launchableId;
      if (normalizedId.isNotEmpty) {
        for (final app in apps) {
          if (normalizeBarAppId(app.appId) == normalizedId ||
              normalizeBarAppId(app.id) == normalizedId) {
            catalogName = app.name;
            launchableId = app.id;
            break;
          }
        }
      }
      final resolvedAppName = formatAppDisplayName(
        catalogName: catalogName,
        appId: window.appId,
        windowTitle: window.title,
      );

      final siblings = <DenialWindow>[
        if (normalizedId.isNotEmpty)
          for (final w in allWindows)
            if (normalizeBarAppId(w.appId) == normalizedId) w,
      ];
      final siblingModels = <CaptionSiblingWindow>[
        for (final w in siblings)
          CaptionSiblingWindow(
            objectId: w.objectId,
            title: w.title.trim().isNotEmpty ? w.title.trim() : resolvedAppName,
            current: w.objectId == window.objectId,
            minimized: w.minimized,
          ),
      ];

      final otherWorkspaceWindows = <DenialWindow>[
        for (final w in allWindows)
          if (w.objectId != window.objectId &&
              !w.minimized &&
              w.monitorId == window.monitorId &&
              w.workspaceId == window.workspaceId)
            w,
      ];

      final outputs = <CaptionOutputTarget>[
        for (final out in displayOutputs)
          if (!out.inputOnly)
            CaptionOutputTarget(
              monitorId: out.monitorId,
              label: out.name.trim().isNotEmpty
                  ? out.name.trim()
                  : 'Display ${out.monitorId + 1}',
              current: out.monitorId == window.monitorId,
            ),
      ];

      void toggleMaximized() => unawaited(
        bridge.placeWindow(
          window,
          frame.maximized
              ? const DenialWindowPlace.restore()
              : const DenialWindowPlace.maximized(),
        ),
      );

      void toggleFullscreen() => unawaited(
        bridge.placeWindow(
          window,
          window.fullscreen
              ? const DenialWindowPlace.restore()
              : const DenialWindowPlace.fullscreen(),
        ),
      );

      void snapZone(Rect share) =>
          unawaited(bridge.placeWindow(window, DenialWindowPlace.area(share)));

      void centerWindow() => snapZone(
        Rect.fromLTWH(
          centeredWindowFraction.left,
          centeredWindowFraction.top,
          centeredWindowFraction.width,
          centeredWindowFraction.height,
        ),
      );

      void focusSibling(int objectId) {
        for (final w in siblings) {
          if (w.objectId == objectId) {
            bridge.focusWindow(w);
            return;
          }
        }
      }

      void cycleSibling(double deltaY) {
        if (siblings.length <= 1 || deltaY.abs() < 4) return;
        final index = siblings.indexWhere((w) => w.objectId == window.objectId);
        if (index < 0) return;
        final step = deltaY > 0 ? 1 : -1;
        final next = siblings[(index + step) % siblings.length];
        bridge.focusWindow(next);
      }

      final titleBarHeight = (margins.top - topBorder).clamp(
        24.0,
        double.infinity,
      );

      caption = WindowCaptionContext(
        windowId: window.objectId,
        title: window.title,
        appId: window.appId,
        appName: resolvedAppName,
        active: frame.active,
        maximized: frame.maximized,
        fullscreen: window.fullscreen,
        touchFirst: touchFirst,
        height: titleBarHeight,
        onMinimize: () => bridge.minimizeWindow(window),
        onToggleMaximize: toggleMaximized,
        onToggleFullscreen: toggleFullscreen,
        onCenterWindow: centerWindow,
        onMinimizeOthers: otherWorkspaceWindows.isNotEmpty
            ? () {
                for (final other in otherWorkspaceWindows) {
                  bridge.minimizeWindow(other);
                }
              }
            : null,
        onNewWindow: launchableId != null
            ? () => unawaited(
                services.launchApplication(
                  launchableId!,
                  monitorId: window.monitorId,
                ),
              )
            : null,
        onNavigateBack: () => bridge.navigateBack(window),
        onClose: () => bridge.closeWindow(window),
        onMoveStart: () => bridge.beginWindowMove(window),
        onMoveStartAt: (globalPos) {
          snapDragPreviewController.recordCaptionGrab(
            windowId: window.windowId,
            globalCursor: globalPos,
          );
          bridge.beginWindowMove(window);
        },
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
        onMoveToWorkspace: (workspace) => bridge.moveWindowToWorkspace(
          window,
          workspaceId: workspace,
          follow: true,
        ),
        onMoveToWorkspaceQuiet: (workspace) => bridge.moveWindowToWorkspace(
          window,
          workspaceId: workspace,
          follow: false,
        ),
        outputs: outputs,
        onMoveToOutput: outputs.length > 1
            ? (monitorId) =>
                  bridge.moveWindowToOutput(window, monitorId: monitorId)
            : null,
        siblingWindows: siblingModels,
        onFocusSibling: siblings.length > 1 ? focusSibling : null,
        middleClickAction: CaptionMiddleClickAction.minimize,
        scrollAction: siblings.length > 1
            ? CaptionScrollAction.switchTab
            : CaptionScrollAction.none,
        onScroll: siblings.length > 1 ? cycleSibling : null,
        buildAppIcon: (context, size) => SizedBox.square(
          dimension: size,
          child: services.buildApplicationIcon(context, window.appId),
        ),
      );
    }

    // A maximized window is square against the edges of the screen.
    final radius = frame.maximized ? 0.0 : ShellTheme.of(context).windowRadius;

    // Only the margins are painted: a see-through window shows what lies
    // under its content.
    return IgnorePointer(
      ignoring: !frame.interactive,
      child: SpringValue(
        value: frame.active ? 1.0 : 0.0,
        spring: LiquidSprings.layout,
        builder: (context, activeT, _) {
          final k = activeT.clamp(0.0, 1.0);
          return ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (caption != null) ...[
                  // The content's own upper corners are rounded too; the
                  // title bar's colour carries on behind them.
                  if (radius > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: margins.top,
                      height: radius,
                      child: CustomPaint(
                        painter: _ContentCornerPainter(
                          color: Color.lerp(sys.headerInactive, sys.header, k)!,
                          radius: radius,
                        ),
                      ),
                    ),
                  Positioned(
                    left: margins.left,
                    right: margins.right,
                    top: topBorder,
                    height: (margins.top - topBorder).clamp(
                      0.0,
                      double.infinity,
                    ),
                    child: MaterialYouWindowCaption(caption: caption),
                  ),
                ],
                if (!frame.maximized && margins.left > 0)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _WindowBorderPainter(
                        color: Color.alphaBlend(
                          sys.onPanel.withValues(alpha: sys.dark ? 0.16 : 0.12),
                          sys.headerInactive,
                        ),
                        strokeWidth: margins.left,
                        radius: radius,
                      ),
                    ),
                  ),
                if (hasTitleBar && !frame.maximized) ..._topEdgeResize(window),
              ],
            ),
          );
        },
      ),
    );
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

/// Fills the two slivers left by the content's rounded upper corners.
class _ContentCornerPainter extends CustomPainter {
  const _ContentCornerPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas
      ..drawRect(Rect.fromLTWH(0, 0, radius, size.height), paint)
      ..drawRect(
        Rect.fromLTWH(size.width - radius, 0, radius, size.height),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ContentCornerPainter old) =>
      old.color != color || old.radius != radius;
}

class _WindowBorderPainter extends CustomPainter {
  const _WindowBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  final Color color;
  final double strokeWidth;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - strokeWidth).clamp(0.0, double.infinity),
      (size.height - strokeWidth).clamp(0.0, double.infinity),
    );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular((radius - inset).clamp(0.0, double.infinity)),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(_WindowBorderPainter old) =>
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.radius != radius;
}

/// The invisible band around the window where a press resizes it.
class _Reach extends StatelessWidget {
  const _Reach({required this.frame});

  final ShellWindowFrameContext frame;

  static const _corner = 18.0;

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
