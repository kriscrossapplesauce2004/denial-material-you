import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/motion.dart';
import 'bar.dart';

/// Workspace dots. The current one stretches into a pill on a spring; the
/// old one shrinks back at the same time, so the colour seems to flow
/// across. A dot with windows on it is brighter than an empty one. The
/// scroll wheel moves between workspaces.
double _scrollSum = 0;
DateTime _lastStep = DateTime(0);

class WorkspaceDots extends ConsumerWidget {
  const WorkspaceDots({required this.monitorId, super.key});

  final int monitorId;

  static const _dot = 8.0;
  static const _active = 26.0;
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final status = ref.watch(services.workspace(monitorId));
    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final metrics = BarMetrics.of(context);
    void go(int id) {
      if (id < 1 || id > status.count || id == status.active) return;
      services.switchWorkspace(monitorId: monitorId, workspaceId: id);
    }

    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          // Trackpads send many small deltas: one step per notch's worth.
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
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var id = 1; id <= status.count; id++)
              _Dot(
                active: id == status.active,
                occupied: status.occupied.contains(id),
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
    required this.height,
    required this.label,
    required this.cursor,
    required this.scheme,
    required this.onTap,
  });

  final bool active;
  final bool occupied;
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
        ? s.onSurfaceVariant
        : widget.occupied
        ? s.outline
        : s.outlineVariant;
    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.label,
      onTap: widget.onTap,
      child: MouseRegion(
        cursor: widget.cursor,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            height: widget.height,
            child: Padding(
              // The gap belongs to the hit area, so there is no dead space
              // between dots.
              padding: const EdgeInsets.symmetric(
                horizontal: WorkspaceDots._gap / 2,
              ),
              child: Center(
                child: SpringValue(
                  value: widget.active
                      ? WorkspaceDots._active
                      : WorkspaceDots._dot,
                  spring: LiquidSprings.stretch,
                  builder: (context, width, _) => Container(
                    width: width.clamp(4.0, 40.0),
                    height: WorkspaceDots._dot,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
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
