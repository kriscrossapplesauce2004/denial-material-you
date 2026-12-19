import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/motion.dart';
import 'app_pill_geometry.dart';
import 'bar.dart';

/// Workspace stretch dots seated on the right before Media:
/// - Empty (`35%`), occupied (`65%`), active stretches to `28 px` `primary`
///   capsule on `LiquidSprings.stretch`.
/// - Click active dot -> toggle Denial Overview.
/// - Click other dot -> switch workspace.
/// - Scroll wheel -> step workspaces.
/// - Drop target for `AppPillDragData` -> moves dragged window(s) to that workspace!
class WorkspaceDots extends ConsumerStatefulWidget {
  const WorkspaceDots({
    required this.monitorId,
    this.onScrim = false,
    super.key,
  });

  final int monitorId;
  final bool onScrim;

  static const _dot = 7.0;
  static const _active = 28.0;
  static const _gap = 6.0;

  @override
  ConsumerState<WorkspaceDots> createState() => _WorkspaceDotsState();
}

class _WorkspaceDotsState extends ConsumerState<WorkspaceDots> {
  double _scrollSum = 0;
  DateTime _lastStep = DateTime(0);

  void _moveDraggedApp(AppPillDragData data, int targetWorkspaceId) {
    final shellState = ref.read(shellControllerProvider);
    final bridge = ref.read(denialBridgeProvider);
    for (final winId in data.windowIds) {
      final nativeWin = shellState.windowByWindowId(winId);
      if (nativeWin == null) continue;
      bridge.moveWindowToWorkspace(
        nativeWin,
        monitorId: widget.monitorId,
        workspaceId: targetWorkspaceId,
        follow: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final status = ref.watch(services.workspace(widget.monitorId));
    if (status.count <= 0) return const SizedBox.shrink();
    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final metrics = BarMetrics.of(context);
    final dotSize = metrics.touch ? 9.0 : WorkspaceDots._dot;
    final activeWidth = metrics.touch ? 34.0 : WorkspaceDots._active;

    void tapDot(int id) {
      if (id < 1 || id > status.count) return;
      if (id == status.active) {
        services.toggleDashboard();
        return;
      }
      services.switchWorkspace(monitorId: widget.monitorId, workspaceId: id);
    }

    void stepTo(int id) {
      if (id < 1 || id > status.count || id == status.active) return;
      services.switchWorkspace(monitorId: widget.monitorId, workspaceId: id);
    }

    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          _scrollSum += event.scrollDelta.dy + event.scrollDelta.dx;
          final now = DateTime.now();
          if (_scrollSum.abs() >= 20 &&
              now.difference(_lastStep) > const Duration(milliseconds: 180)) {
            stepTo(status.active + (_scrollSum > 0 ? 1 : -1));
            _scrollSum = 0;
            _lastStep = now;
          }
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var id = 1; id <= status.count; id++)
              _Dot(
                workspaceId: id,
                active: id == status.active,
                occupied: status.occupied.contains(id),
                dotSize: dotSize,
                activeWidth: activeWidth,
                height: metrics.pill,
                label:
                    '${strings.workspaceLabel(id)}, '
                    '${status.occupied.contains(id) ? strings.workspaceOccupied : strings.workspaceEmpty}'
                    '${id == status.active ? ', ${strings.workspaceActive}' : ''}',
                cursor: services.linkCursor,
                scheme: scheme,
                onScrim: widget.onScrim,
                onTap: () => tapDot(id),
                onAcceptDrag: (data) => _moveDraggedApp(data, id),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({
    required this.workspaceId,
    required this.active,
    required this.occupied,
    required this.dotSize,
    required this.activeWidth,
    required this.height,
    required this.label,
    required this.cursor,
    required this.scheme,
    required this.onScrim,
    required this.onTap,
    required this.onAcceptDrag,
  });

  final int workspaceId;
  final bool active;
  final bool occupied;
  final double dotSize;
  final double activeWidth;
  final double height;
  final String label;
  final MouseCursor cursor;
  final ColorScheme scheme;
  final bool onScrim;
  final VoidCallback onTap;
  final ValueChanged<AppPillDragData> onAcceptDrag;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.scheme;
    return DragTarget<AppPillDragData>(
      onWillAcceptWithDetails: (details) => details.data.windowIds.isNotEmpty,
      onAcceptWithDetails: (details) => widget.onAcceptDrag(details.data),
      builder: (context, candidates, rejected) {
        final dragHover = candidates.isNotEmpty;
        final activeColor = widget.onScrim
            ? (s.brightness == Brightness.dark
                  ? s.primary
                  : Color.lerp(s.primary, Colors.white, 0.45)!)
            : s.primary;
        final color = dragHover || widget.active
            ? activeColor
            : widget.onScrim
            ? (_hover
                  ? Colors.white.withValues(alpha: 0.94)
                  : widget.occupied
                  ? Colors.white.withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.36))
            : _hover
            ? s.onSurface.withValues(alpha: 0.78)
            : widget.occupied
            ? s.onSurface.withValues(alpha: 0.65)
            : s.onSurface.withValues(alpha: 0.35);

        return Semantics(
          button: true,
          selected: widget.active,
          label: widget.label,
          onTap: widget.onTap,
          child: MouseRegion(
            cursor: widget.cursor,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: Squash(
              scaleX: 0.06,
              scaleY: 0.08,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: SizedBox(
                  height: widget.height,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: WorkspaceDots._gap / 2,
                    ),
                    child: Center(
                      child: SpringValue(
                        value: (widget.active || dragHover)
                            ? widget.activeWidth
                            : widget.dotSize,
                        spring: LiquidSprings.stretch,
                        builder: (context, width, _) => Container(
                          width: width.clamp(4.0, 44.0),
                          height: dragHover
                              ? widget.dotSize + 3
                              : widget.dotSize,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(
                              (dragHover
                                      ? widget.dotSize + 3
                                      : widget.dotSize) /
                                  2,
                            ),
                            border: dragHover
                                ? Border.all(color: s.onPrimary, width: 1.2)
                                : null,
                            boxShadow: widget.onScrim
                                ? const [
                                    BoxShadow(
                                      color: Color(0x4D000000),
                                      blurRadius: 2.5,
                                      offset: Offset(0, 0.5),
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ),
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
