/// Interactive Drag-to-Edge/Corner Liquid Glass Snap Preview Ghosts and
/// Top-Center 4-Layout `SnapBar`.
///
/// Mounted on `ShellSurfaceLayer.aboveWindows` (or local overlay) and driven
/// by [SnapDragPreviewController] during window title-bar drags.
library;

import 'package:flutter/material.dart';

import '../color/scheme.dart' show GlassTier;
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'snap_layout_math.dart';
import 'snap_preview_math.dart';

export 'snap_preview_math.dart';

/// Shared drag-snap state coordinating dragged captions and
/// [SnapPreviewOverlay].
class SnapDragPreviewController extends ChangeNotifier {
  bool _dragging = false;
  Offset _cursor = Offset.zero;
  DragSnapTarget? _target;
  SnapZoneFraction? _hoveredBarZone;
  ValueChanged<Rect>? _onCommitZone;

  bool get active => _dragging && (_target != null || _hoveredBarZone != null);
  bool get dragging => _dragging;
  Offset get cursor => _cursor;
  DragSnapTarget? get target => _target;
  SnapZoneFraction? get effectiveZone =>
      _hoveredBarZone ?? _target?.normalizedZone;

  void beginDrag({
    required Offset cursor,
    required ValueChanged<Rect> onCommitZone,
  }) {
    _dragging = true;
    _cursor = cursor;
    _target = null;
    _hoveredBarZone = null;
    _onCommitZone = onCommitZone;
    notifyListeners();
  }

  void updateDrag({
    required Offset cursor,
    required Size screenSize,
    required double barHeight,
  }) {
    if (!_dragging) return;
    _cursor = cursor;
    final next = detectDragSnapZone(
      cursorX: cursor.dx,
      cursorY: cursor.dy,
      screenWidth: screenSize.width,
      screenHeight: screenSize.height,
      barHeight: barHeight,
    );
    if (next != _target) {
      _target = next;
      if (next?.kind != DragSnapZoneKind.topCenterSnapBar) {
        _hoveredBarZone = null;
      }
      notifyListeners();
    }
  }

  void hoverSnapBarZone(SnapZoneFraction? zone) {
    if (_hoveredBarZone == zone) return;
    _hoveredBarZone = zone;
    notifyListeners();
  }

  /// Commits the active snap zone (if any) when the drag ends and clears the
  /// preview ghost.
  void endDrag() {
    if (!_dragging) return;
    final zone = effectiveZone;
    final commit = _onCommitZone;
    _dragging = false;
    _target = null;
    _hoveredBarZone = null;
    _onCommitZone = null;
    notifyListeners();
    if (zone != null && commit != null) {
      commit(Rect.fromLTWH(zone.left, zone.top, zone.width, zone.height));
    }
  }
}

/// Global singleton controller shared between `MaterialYouWindowCaption` drags
/// and `MaterialYouAboveWindowsSurface`.
final snapDragPreviewController = SnapDragPreviewController();

/// Translucent Liquid Glass snap preview ghost growing from the cursor to the
/// target snap rectangle on `LiquidSprings.slide` (`k=520, zeta=0.74`), plus
/// the drop-down 4-layout top-center `SnapBar`.
class SnapPreviewOverlay extends StatelessWidget {
  const SnapPreviewOverlay({
    required this.controller,
    required this.barHeight,
    super.key,
  });

  final SnapDragPreviewController controller;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.active) return const SizedBox.shrink();
        final screen = MediaQuery.sizeOf(context);
        final zone = controller.effectiveZone;
        final showTopBar =
            controller.target?.kind == DragSnapZoneKind.topCenterSnapBar;

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (zone != null)
              _GhostRect(
                cursor: controller.cursor,
                targetRect: computeSnapGhostPixelRect(
                  zone: zone,
                  screenWidth: screen.width,
                  screenHeight: screen.height,
                  barHeight: barHeight,
                ),
              ),
            if (showTopBar)
              Positioned(
                top: barHeight + 8,
                left: 0,
                right: 0,
                child: Center(
                  child: _TopCenterSnapBar(
                    onHoverZone: controller.hoverSnapBarZone,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _GhostRect extends StatelessWidget {
  const _GhostRect({required this.cursor, required this.targetRect});

  final Offset cursor;
  final ({double left, double top, double width, double height}) targetRect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SpringValue(
      from: 0.0,
      value: 1.0,
      spring: LiquidSprings.slide,
      builder: (context, t, child) {
        final p = t.clamp(0.0, 1.0);
        final left = cursor.dx + (targetRect.left - cursor.dx) * p;
        final top = cursor.dy + (targetRect.top - cursor.dy) * p;
        final width = 44.0 + (targetRect.width - 44.0) * p;
        final height = 44.0 + (targetRect.height - 44.0) * p;
        return Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: IgnorePointer(
            child: GlassBox(
              radius: 18,
              tier: GlassTier.panel,
              tint: scheme.primary.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(18),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TopCenterSnapBar extends StatelessWidget {
  const _TopCenterSnapBar({required this.onHoverZone});

  final ValueChanged<SnapZoneFraction?> onHoverZone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SpringValue(
      from: 0.6,
      value: 1.0,
      spring: LiquidSprings.slide,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        alignment: Alignment.topCenter,
        child: child,
      ),
      child: GlassBox(
        radius: 18,
        tier: GlassTier.menu,
        shadow: true,
        padding: const EdgeInsets.all(10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < snapLayoutSpecs.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 8),
              SizedBox(
                width: 68,
                height: 44,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: LayoutBuilder(
                      builder: (context, c) => Stack(
                        children: <Widget>[
                          for (final z in snapLayoutSpecs[i].zones)
                            Positioned(
                              left: z.left * c.maxWidth + 1.5,
                              top: z.top * c.maxHeight + 1.5,
                              width: (z.width * c.maxWidth - 3).clamp(
                                6.0,
                                c.maxWidth,
                              ),
                              height: (z.height * c.maxHeight - 3).clamp(
                                6.0,
                                c.maxHeight,
                              ),
                              child: MouseRegion(
                                onEnter: (_) => onHoverZone(z),
                                onExit: (_) => onHoverZone(null),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: 0.35,
                                    ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
