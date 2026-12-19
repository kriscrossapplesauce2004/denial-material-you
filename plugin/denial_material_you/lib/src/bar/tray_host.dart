import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';

import '../widgets/motion.dart';
import 'bar.dart';
import 'bar_button.dart';

/// Compact horizontal system tray host with a collapsible `‹` drawer toggle
/// so tray icons beyond 4 slots (`~112 px`) never crowd the top bar.
class CollapsibleTrayHost extends StatefulWidget {
  const CollapsibleTrayHost({this.onScrim = false, super.key});

  final bool onScrim;

  /// Compact inline width holding up to ~4 tray icons.
  static const double compactMaxWidth = 112.0;

  /// Expanded inline width when the user opens the tray drawer.
  static const double expandedMaxWidth = 240.0;

  @override
  State<CollapsibleTrayHost> createState() => _CollapsibleTrayHostState();
}

class _CollapsibleTrayHostState extends State<CollapsibleTrayHost> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final foreground = widget.onScrim
        ? Colors.white.withValues(alpha: 0.92)
        : scheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BarButton(
          surface: BarButtonSurface.bare,
          onScrim: widget.onScrim,
          minWidth: metrics.pill - 4,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          label: _expanded ? 'Collapse system tray' : 'Expand system tray',
          tooltip: _expanded ? 'Hide extra tray icons' : 'Show all tray icons',
          onPressed: () => setState(() => _expanded = !_expanded),
          child: Icon(
            _expanded
                ? Icons.chevron_right_rounded
                : Icons.chevron_left_rounded,
            size: 16,
            color: foreground,
            shadows: widget.onScrim ? barScrimShadows : null,
          ),
        ),
        SpringValue(
          value: _expanded
              ? CollapsibleTrayHost.expandedMaxWidth
              : CollapsibleTrayHost.compactMaxWidth,
          spring: LiquidSprings.layout,
          builder: (context, maxW, child) => ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxW.clamp(
                CollapsibleTrayHost.compactMaxWidth,
                CollapsibleTrayHost.expandedMaxWidth,
              ),
            ),
            child: child,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: services.buildSystemTray(
                context,
                horizontal: true,
                foregroundColor: foreground,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
