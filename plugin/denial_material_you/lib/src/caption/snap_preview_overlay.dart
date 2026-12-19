/// Interactive Drag-to-Edge/Corner Material 3 Expressive Snap Preview Ghosts
/// driven directly by Denial's native compositor move stream.
///
/// Mounted on `ShellSurfaceLayer.aboveWindows` via
/// [MaterialYouSnapOverlaySurface].
library;

import 'dart:async';

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart' show DesktopWindowLayout;
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart'
    show denialBridgeProvider, displayLayoutProvider;
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bar/bar.dart' show barThickness, shelfHeight;
import '../color/theme.dart';
import '../widgets/motion.dart';
import 'snap_layout_math.dart';
import 'snap_preview_math.dart';

export 'snap_preview_math.dart';

/// Shared drag-snap state coordinating dragged windows (both SSD captions and
/// CSD / `Super+Drag` windows) and [SnapPreviewOverlay].
class SnapDragPreviewController extends ChangeNotifier {
  bool _dragging = false;
  int? _monitorId;
  Offset _cursor = Offset.zero;
  DragSnapTarget? _target;
  SnapZoneFraction? _hoveredBarZone;
  ValueChanged<Rect>? _onCommitZone;

  int? _pendingGrabWindowId;
  Offset? _pendingGrabCursor;
  DateTime? _pendingGrabTime;

  bool get active => _dragging && (_target != null || _hoveredBarZone != null);
  bool get dragging => _dragging;
  int? get monitorId => _monitorId;
  Offset get cursor => _cursor;
  DragSnapTarget? get target => _target;
  SnapZoneFraction? get effectiveZone =>
      _hoveredBarZone ?? _target?.normalizedZone;

  bool activeForMonitor(int monitorId) =>
      active && (_monitorId == null || _monitorId == monitorId);

  /// Records the exact global pointer position where a title-bar drag began
  /// so the compositor move stream can reconstruct pixel-exact cursor coords.
  void recordCaptionGrab({
    required int windowId,
    required Offset globalCursor,
  }) {
    _pendingGrabWindowId = windowId;
    _pendingGrabCursor = globalCursor;
    _pendingGrabTime = DateTime.now();
  }

  /// Returns the cursor-to-window offset if [recordCaptionGrab] matched
  /// [windowId] recently, otherwise `null` (triggering edge-push fallback).
  Offset? consumeCaptionGrabOffset({
    required int windowId,
    required Offset startContentTopLeft,
  }) {
    final recordedId = _pendingGrabWindowId;
    final recordedCursor = _pendingGrabCursor;
    final recordedTime = _pendingGrabTime;
    _pendingGrabWindowId = null;
    _pendingGrabCursor = null;
    _pendingGrabTime = null;
    if (recordedId != windowId ||
        recordedCursor == null ||
        recordedTime == null) {
      return null;
    }
    if (DateTime.now().difference(recordedTime) >
        const Duration(milliseconds: 500)) {
      return null;
    }
    return recordedCursor - startContentTopLeft;
  }

  /// Updates the live snap target from Denial's native compositor drag stream.
  void updateNativeDrag({
    required int monitorId,
    required Offset localCursor,
    required DragSnapTarget? target,
  }) {
    final changed =
        !_dragging ||
        _monitorId != monitorId ||
        _target != target ||
        (_target != null && (_cursor - localCursor).distanceSquared > 4.0);
    _dragging = true;
    _monitorId = monitorId;
    _cursor = localCursor;
    _target = target;
    _hoveredBarZone = null;
    if (changed) notifyListeners();
  }

  /// Clears any active drag-snap preview without committing.
  void clearDrag() {
    if (!_dragging && _target == null && _monitorId == null) return;
    _dragging = false;
    _monitorId = null;
    _target = null;
    _hoveredBarZone = null;
    _onCommitZone = null;
    notifyListeners();
  }

  void beginDrag({
    required Offset cursor,
    required ValueChanged<Rect> onCommitZone,
    int? monitorId,
  }) {
    _dragging = true;
    _monitorId = monitorId;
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
    int? monitorId,
  }) {
    if (!_dragging) return;
    _cursor = cursor;
    if (monitorId != null) _monitorId = monitorId;
    final next = detectDragSnapZone(
      cursorX: cursor.dx,
      cursorY: cursor.dy,
      screenWidth: screenSize.width,
      screenHeight: screenSize.height,
      barHeight: barHeight,
      enableTopCenterSnapBar: false,
    );
    if (next != _target) {
      _target = next;
      _hoveredBarZone = null;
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
    _monitorId = null;
    _target = null;
    _hoveredBarZone = null;
    _onCommitZone = null;
    notifyListeners();
    if (zone != null && commit != null) {
      commit(Rect.fromLTWH(zone.left, zone.top, zone.width, zone.height));
    }
  }
}

/// Global singleton controller shared between caption drags, native window
/// move events, and [MaterialYouSnapOverlaySurface].
final snapDragPreviewController = SnapDragPreviewController();

/// Above-windows `ShellSurface` that observes Denial's native compositor move
/// stream (`bridge.windowEvents`), drives live edge/corner snap ghosts, and
/// commits `bridge.placeWindow(...)` on drop.
class MaterialYouSnapOverlaySurface implements ShellSurface {
  const MaterialYouSnapOverlaySurface();

  @override
  String get id => 'denial_material_you.snap_preview';

  @override
  ShellSurfaceLayer get layer => ShellSurfaceLayer.aboveWindows;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) {
    if (environment.settings.layout.windowLayout !=
        DesktopWindowLayout.stacking) {
      return null;
    }
    return ShellSurfacePlacement(
      bounds: environment.output.logicalRect,
      occupiesDesktop: false,
      visible:
          !environment.locked &&
          !environment.overview &&
          !environment.wallpaperSelectorVisible,
    );
  }

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) {
    final layout = surface.environment.settings.layout;
    final barVisible =
        layout.systemBarSide != PanelEdge.hidden &&
        surface.environment.outputSelected(layout.systemBarOutputNames);
    final topInset = barVisible ? barThickness(layout) : 0.0;
    final bottomInset = barVisible ? shelfHeight : 0.0;
    return MaterialYouScope(
      child: _NativeDragSnapHost(
        monitorId: surface.environment.output.monitorId,
        barHeight: topInset,
        shelfHeight: bottomInset,
      ),
    );
  }
}

/// Singleton subscription guard so multi-monitor setups only process each
/// `DenialWindowPlacementEvent` once while every monitor renders its own
/// [SnapPreviewOverlay].
class _NativeDragSnapCoordinator {
  StreamSubscription<DenialWindowEvent>? _sub;
  int _refCount = 0;

  int? _activeWindowId;
  Offset? _grabOffset;
  int? _activeMonitorId;
  DragSnapTarget? _activeTarget;

  void attach(WidgetRef ref, {required double barHeight}) {
    _refCount++;
    if (_sub != null) return;
    final bridge = ref.read(denialBridgeProvider);
    _sub = bridge.windowEvents.listen(
      (event) => _handleWindowEvent(ref, event, defaultBarHeight: barHeight),
    );
  }

  void detach() {
    _refCount--;
    if (_refCount <= 0) {
      _refCount = 0;
      unawaited(_sub?.cancel());
      _sub = null;
      _reset();
    }
  }

  void _reset() {
    _activeWindowId = null;
    _grabOffset = null;
    _activeMonitorId = null;
    _activeTarget = null;
    snapDragPreviewController.clearDrag();
  }

  void _handleWindowEvent(
    WidgetRef ref,
    DenialWindowEvent event, {
    required double defaultBarHeight,
  }) {
    if (event is! DenialWindowPlacementEvent) return;
    if (event.change != DenialWindowPlacementChange.move) return;

    switch (event.phase) {
      case DenialWindowPlacementPhase.begin:
        _activeWindowId = event.windowId;
        _activeMonitorId = event.monitorId;
        _activeTarget = null;
        _grabOffset = snapDragPreviewController.consumeCaptionGrabOffset(
          windowId: event.windowId,
          startContentTopLeft: event.contentRect.topLeft,
        );
        snapDragPreviewController.clearDrag();

      case DenialWindowPlacementPhase.update:
        if (_activeWindowId != event.windowId) {
          _activeWindowId = event.windowId;
          _grabOffset = snapDragPreviewController.consumeCaptionGrabOffset(
            windowId: event.windowId,
            startContentTopLeft: event.contentRect.topLeft,
          );
        }
        final outputs =
            ref.read(displayLayoutProvider)?.outputs ?? const <DisplayOutput>[];
        DisplayOutput? targetOutput;
        final grabOffset = _grabOffset;
        final Offset? globalCursor = grabOffset != null
            ? event.contentRect.topLeft + grabOffset
            : null;

        if (globalCursor != null) {
          for (final out in outputs) {
            if (!out.inputOnly && out.logicalRect.contains(globalCursor)) {
              targetOutput = out;
              break;
            }
          }
        }
        if (targetOutput == null) {
          for (final out in outputs) {
            if (!out.inputOnly && out.monitorId == event.monitorId) {
              targetOutput = out;
              break;
            }
          }
        }
        targetOutput ??= outputs.isNotEmpty ? outputs.first : null;
        if (targetOutput == null) return;

        final outRect = targetOutput.logicalRect;
        final DragSnapTarget? snap;
        final Offset localCursor;
        if (globalCursor != null) {
          localCursor = globalCursor - outRect.topLeft;
          snap = detectDragSnapZone(
            cursorX: localCursor.dx,
            cursorY: localCursor.dy,
            screenWidth: outRect.width,
            screenHeight: outRect.height,
            barHeight: defaultBarHeight,
            enableTopCenterSnapBar: false,
          );
        } else {
          final localWindowLeft = event.contentRect.left - outRect.left;
          final localWindowTop = event.contentRect.top - outRect.top;
          localCursor = Offset(
            (localWindowLeft + event.contentRect.width / 2).clamp(
              0.0,
              outRect.width,
            ),
            localWindowTop.clamp(0.0, outRect.height),
          );
          snap = detectWindowEdgeSnapZone(
            windowLeft: localWindowLeft,
            windowTop: localWindowTop,
            windowWidth: event.contentRect.width,
            windowHeight: event.contentRect.height,
            screenWidth: outRect.width,
            screenHeight: outRect.height,
            barHeight: defaultBarHeight,
          );
        }

        _activeMonitorId = targetOutput.monitorId;
        _activeTarget = snap;
        snapDragPreviewController.updateNativeDrag(
          monitorId: targetOutput.monitorId,
          localCursor: localCursor,
          target: snap,
        );

      case DenialWindowPlacementPhase.end:
        if (_activeWindowId != event.windowId) return;
        final target = _activeTarget;
        final targetMonitorId = _activeMonitorId;
        final windowId = event.windowId;
        _reset();

        final zone = target?.normalizedZone;
        if (target == null || zone == null) return;

        DenialWindow? window;
        for (final w in ref.read(userAppWindowsProvider)) {
          if (w.windowId == windowId || w.objectId == windowId) {
            window = w;
            break;
          }
        }
        if (window == null) return;

        final bridge = ref.read(denialBridgeProvider);
        final place = target.kind == DragSnapZoneKind.maximize
            ? DenialWindowPlace.maximized(monitorId: targetMonitorId)
            : DenialWindowPlace.area(
                Rect.fromLTWH(zone.left, zone.top, zone.width, zone.height),
                monitorId: targetMonitorId,
              );
        unawaited(bridge.placeWindow(window, place));
    }
  }
}

final _nativeDragSnapCoordinator = _NativeDragSnapCoordinator();

class _NativeDragSnapHost extends ConsumerStatefulWidget {
  const _NativeDragSnapHost({
    required this.monitorId,
    required this.barHeight,
    required this.shelfHeight,
  });

  final int monitorId;
  final double barHeight;
  final double shelfHeight;

  @override
  ConsumerState<_NativeDragSnapHost> createState() =>
      _NativeDragSnapHostState();
}

class _NativeDragSnapHostState extends ConsumerState<_NativeDragSnapHost> {
  @override
  void initState() {
    super.initState();
    _nativeDragSnapCoordinator.attach(ref, barHeight: widget.barHeight);
  }

  @override
  void dispose() {
    _nativeDragSnapCoordinator.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SnapPreviewOverlay(
        controller: snapDragPreviewController,
        monitorId: widget.monitorId,
        barHeight: widget.barHeight,
        shelfHeight: widget.shelfHeight,
      ),
    );
  }
}

/// Material 3 Expressive snap preview ghost smoothly morphing to the target
/// snap zone with a clear zone label pill.
class SnapPreviewOverlay extends StatelessWidget {
  const SnapPreviewOverlay({
    required this.controller,
    required this.barHeight,
    this.monitorId,
    this.shelfHeight = 0.0,
    super.key,
  });

  final SnapDragPreviewController controller;
  final double barHeight;
  final int? monitorId;
  final double shelfHeight;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final visible = monitorId != null
            ? controller.activeForMonitor(monitorId!)
            : controller.active;
        if (!visible) return const SizedBox.shrink();

        final zone = controller.effectiveZone;
        final target = controller.target;
        if (zone == null) return const SizedBox.shrink();

        return LayoutBuilder(
          builder: (context, constraints) {
            final targetRect = computeSnapGhostPixelRect(
              zone: zone,
              screenWidth: constraints.maxWidth,
              screenHeight: constraints.maxHeight,
              barHeight: barHeight,
              bottomInset: shelfHeight,
            );
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _GhostRect(
                  targetRect: targetRect,
                  label: target?.label ?? describeSnapZone(zone),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _GhostRect extends StatelessWidget {
  const _GhostRect({required this.targetRect, required this.label});

  final ({double left, double top, double width, double height}) targetRect;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 190),
      curve: Curves.easeOutCubic,
      left: targetRect.left,
      top: targetRect.top,
      width: targetRect.width,
      height: targetRect.height,
      child: SpringValue(
        from: 0.0,
        value: 1.0,
        spring: LiquidSprings.slide,
        builder: (context, t, child) {
          final p = t.clamp(0.0, 1.0);
          final scale = 0.94 + 0.06 * p;
          return Opacity(
            opacity: p,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: sys.controlOn.withValues(alpha: sys.dark ? 0.22 : 0.18),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: sys.controlOn.withValues(alpha: 0.88),
                width: 2.0,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: sys.panel.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: sys.controlOn.withValues(alpha: 0.55),
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.grid_view_rounded,
                        size: 15,
                        color: sys.controlOn,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.15,
                          color: sys.onPanel,
                          decoration: TextDecoration.none,
                          fontVariations: const [FontVariation('wght', 580)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
