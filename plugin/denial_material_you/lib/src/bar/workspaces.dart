import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/motion.dart';
import 'bar.dart';

/// Workspace stretch dots (`.wsd`), seated on the right before Media.
///
/// The active workspace smoothly stretches into a luminous primary pill on a
/// spring while the previous one shrinks back. Dots with windows are brighter
/// than empty ones, and scroll wheel / trackpad gestures step workspaces.
class WorkspaceDots extends ConsumerStatefulWidget {
  const WorkspaceDots({required this.monitorId, super.key});

  final int monitorId;

  static const _dot = 7.0;
  static const _active = 26.0;
  static const _gap = 6.0;

  @override
  ConsumerState<WorkspaceDots> createState() => _WorkspaceDotsState();
}

class _WorkspaceDotsState extends ConsumerState<WorkspaceDots> {
  double _scrollSum = 0;
  DateTime _lastStep = DateTime(0);

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final status = ref.watch(services.workspace(widget.monitorId));
    if (status.count <= 0) return const SizedBox.shrink();
    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final metrics = BarMetrics.of(context);
    final dotSize = metrics.touch ? 9.0 : WorkspaceDots._dot;
    final activeWidth = metrics.touch ? 32.0 : WorkspaceDots._active;

    void go(int id) {
      if (id < 1 || id > status.count || id == status.active) return;
      services.switchWorkspace(monitorId: widget.monitorId, workspaceId: id);
    }

    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          // Trackpads emit many fine deltas: step once per notch's worth.
          _scrollSum += event.scrollDelta.dy + event.scrollDelta.dx;
          final now = DateTime.now();
          if (_scrollSum.abs() >= 20 &&
              now.difference(_lastStep) > const Duration(milliseconds: 180)) {
            go(status.active + (_scrollSum > 0 ? 1 : -1));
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
                onTap: () => go(id),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({
    required this.active,
    required this.occupied,
    required this.dotSize,
    required this.activeWidth,
    required this.height,
    required this.label,
    required this.cursor,
    required this.scheme,
    required this.onTap,
  });

  final bool active;
  final bool occupied;
  final double dotSize;
  final double activeWidth;
  final double height;
  final String label;
  final MouseCursor cursor;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.scheme;
    final color = widget.active
        ? s.primary
        : _hover
        ? s.onSurface.withValues(alpha: 0.78)
        : widget.occupied
        ? s.onSurface.withValues(alpha: 0.62)
        : s.onSurface.withValues(alpha: 0.30);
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
                // The gap belongs to the hit area so there is no dead space.
                padding: const EdgeInsets.symmetric(
                  horizontal: WorkspaceDots._gap / 2,
                ),
                child: Center(
                  child: SpringValue(
                    value: widget.active ? widget.activeWidth : widget.dotSize,
                    spring: LiquidSprings.stretch,
                    builder: (context, width, _) => Container(
                      width: width.clamp(4.0, 44.0),
                      height: widget.dotSize,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(widget.dotSize / 2),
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
  }
}
