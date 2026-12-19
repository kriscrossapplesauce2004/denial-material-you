import 'package:denial_flutter_sdk/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/motion.dart';
import 'snap_layout_math.dart';

export 'snap_layout_math.dart'
    show
        SnapLayoutSpec,
        SnapZoneFraction,
        extendedSnapLayoutSpecs,
        snapLayoutSpecs;

/// Flutter [Rect]-backed snap layout preset matching [snapLayoutSpecs].
@immutable
class SnapLayoutPreset {
  const SnapLayoutPreset({required this.label, required this.zones});

  final String label;
  final List<Rect> zones;
}

/// The four base Material You desktop snap layout presets.
final List<SnapLayoutPreset> snapLayoutPresets =
    List<SnapLayoutPreset>.unmodifiable(<SnapLayoutPreset>[
      for (final spec in snapLayoutSpecs)
        SnapLayoutPreset(
          label: spec.label,
          zones: <Rect>[
            for (final z in spec.zones)
              Rect.fromLTWH(z.left, z.top, z.width, z.height),
          ],
        ),
    ]);

/// Solid Material 3 Expressive 3 × 2 snap layout picker anchored beneath the
/// window caption's maximize button, with live zone readout, quick actions
/// (Center, Maximise/Restore, Fullscreen, Tile all), and keyboard shortcuts.
class SnapLayoutPopup extends StatefulWidget {
  const SnapLayoutPopup({
    required this.anchorGlobalRect,
    required this.screenSize,
    required this.onSelectZone,
    required this.onDismiss,
    this.windowTitle,
    this.maximized = false,
    this.fullscreen = false,
    this.onToggleMaximize,
    this.onToggleFullscreen,
    this.onCenterWindow,
    this.onTileAll,
    this.onPointerEntered,
    this.onPointerExited,
    super.key,
  });

  final Rect anchorGlobalRect;
  final Size screenSize;
  final ValueChanged<Rect> onSelectZone;
  final VoidCallback onDismiss;
  final String? windowTitle;
  final bool maximized;
  final bool fullscreen;
  final VoidCallback? onToggleMaximize;
  final VoidCallback? onToggleFullscreen;
  final VoidCallback? onCenterWindow;
  final VoidCallback? onTileAll;
  final VoidCallback? onPointerEntered;
  final VoidCallback? onPointerExited;

  @override
  State<SnapLayoutPopup> createState() => _SnapLayoutPopupState();
}

class _SnapLayoutPopupState extends State<SnapLayoutPopup> {
  static const int _columns = 3;
  static const int _rows = 2;
  static const double _cardWidth = 86;
  static const double _cardHeight = 54;
  static const double _cardGap = 8;
  static const double _headerHeight = 28;
  static const double _footerHeight = 44;
  static const double _outerPad = 14;

  SnapZoneFraction? _hoveredZone;

  void _pickZone(SnapZoneFraction zone) {
    widget.onSelectZone(
      Rect.fromLTWH(zone.left, zone.top, zone.width, zone.height),
    );
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final hasQuickActions =
        widget.onCenterWindow != null ||
        widget.onToggleMaximize != null ||
        widget.onToggleFullscreen != null ||
        widget.onTileAll != null;

    final bounds = computeSnapGridPopupBounds(
      anchorTop: widget.anchorGlobalRect.top,
      anchorBottom: widget.anchorGlobalRect.bottom,
      anchorRight: widget.anchorGlobalRect.right,
      screenWidth: widget.screenSize.width,
      screenHeight: widget.screenSize.height,
      columns: _columns,
      rows: _rows,
      cardWidth: _cardWidth,
      cardHeight: _cardHeight,
      cardGap: _cardGap,
      headerHeight: _headerHeight,
      footerHeight: hasQuickActions ? _footerHeight : 0,
      outerPad: _outerPad,
    );

    final defaultHeader = (widget.windowTitle?.trim().isNotEmpty ?? false)
        ? 'Snap ${widget.windowTitle!.trim()}'
        : 'Snap layout';
    final hovered = _hoveredZone;
    final headerText = hovered != null
        ? describeSnapZone(hovered)
        : defaultHeader;

    return ShellInputRegion(
      debugLabel: 'material_you_snap_layout',
      pointerPolicy: ShellPointerPolicy.fullScene,
      keyboardPolicy: ShellKeyboardPolicy.capture,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): widget.onDismiss,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _pickZone(const SnapZoneFraction(0, 0, 0.5, 1)),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _pickZone(const SnapZoneFraction(0.5, 0, 0.5, 1)),
          if (widget.onToggleMaximize != null)
            const SingleActivator(LogicalKeyboardKey.arrowUp): () {
              widget.onToggleMaximize!();
              widget.onDismiss();
            },
          if (widget.onCenterWindow != null)
            const SingleActivator(LogicalKeyboardKey.keyC): () {
              widget.onCenterWindow!();
              widget.onDismiss();
            },
          if (widget.onToggleFullscreen != null)
            const SingleActivator(LogicalKeyboardKey.keyF): () {
              widget.onToggleFullscreen!();
              widget.onDismiss();
            },
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.onDismiss,
                  onSecondaryTap: widget.onDismiss,
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned(
                left: bounds.left,
                top: bounds.top,
                width: bounds.width,
                child: MouseRegion(
                  onEnter: (_) => widget.onPointerEntered?.call(),
                  onExit: (_) => widget.onPointerExited?.call(),
                  child: SpringValue(
                    from: 0.88,
                    value: 1.0,
                    spring: LiquidSprings.bouncy,
                    builder: (context, scale, child) => Transform.scale(
                      scale: scale.clamp(0.8, 1.06),
                      alignment: bounds.placedBelow
                          ? Alignment.topRight
                          : Alignment.bottomRight,
                      child: child,
                    ),
                    child: Material(
                      color: sys.panel,
                      elevation: 10,
                      shadowColor: Colors.black.withValues(alpha: 0.42),
                      borderRadius: BorderRadius.circular(24),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.all(_outerPad),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            SizedBox(
                              height: _headerHeight,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        headerText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.2,
                                          color: hovered != null
                                              ? sys.controlOn
                                              : sys.onPanel,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                          fontVariations: const [
                                            FontVariation('wght', 600),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '← → ↑',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: sys.onPanelVariant.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            for (var r = 0; r < _rows; r++) ...[
                              if (r > 0) const SizedBox(height: _cardGap),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var c = 0; c < _columns; c++) ...[
                                    if (c > 0) const SizedBox(width: _cardGap),
                                    _SnapPresetCard(
                                      spec:
                                          extendedSnapLayoutSpecs[r * _columns +
                                              c],
                                      width: _cardWidth,
                                      height: _cardHeight,
                                      onHoverZone: (z) =>
                                          setState(() => _hoveredZone = z),
                                      onSelectZone: _pickZone,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                            if (hasQuickActions) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 32,
                                child: Row(
                                  children: [
                                    if (widget.onCenterWindow != null)
                                      Expanded(
                                        child: _SnapQuickActionPill(
                                          icon:
                                              Icons.center_focus_strong_rounded,
                                          label: 'Center',
                                          onPressed: () {
                                            widget.onCenterWindow!();
                                            widget.onDismiss();
                                          },
                                        ),
                                      ),
                                    if (widget.onToggleMaximize != null) ...[
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _SnapQuickActionPill(
                                          icon: widget.maximized
                                              ? Icons.close_fullscreen_rounded
                                              : Icons.open_in_full_rounded,
                                          label: widget.maximized
                                              ? 'Restore'
                                              : 'Full',
                                          onPressed: () {
                                            widget.onToggleMaximize!();
                                            widget.onDismiss();
                                          },
                                        ),
                                      ),
                                    ],
                                    if (widget.onToggleFullscreen != null) ...[
                                      const SizedBox(width: 6),
                                      _SnapQuickIconPill(
                                        icon: widget.fullscreen
                                            ? Icons.fullscreen_exit_rounded
                                            : Icons.fullscreen_rounded,
                                        tooltip: widget.fullscreen
                                            ? 'Exit fullscreen'
                                            : 'Fullscreen',
                                        onPressed: () {
                                          widget.onToggleFullscreen!();
                                          widget.onDismiss();
                                        },
                                      ),
                                    ],
                                    if (widget.onTileAll != null) ...[
                                      const SizedBox(width: 6),
                                      _SnapQuickIconPill(
                                        icon: Icons.dashboard_rounded,
                                        tooltip: 'Tile all windows',
                                        onPressed: () {
                                          widget.onTileAll!();
                                          widget.onDismiss();
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SnapPresetCard extends StatelessWidget {
  const _SnapPresetCard({
    required this.spec,
    required this.width,
    required this.height,
    required this.onHoverZone,
    required this.onSelectZone,
  });

  final SnapLayoutSpec spec;
  final double width;
  final double height;
  final ValueChanged<SnapZoneFraction?> onHoverZone;
  final ValueChanged<SnapZoneFraction> onSelectZone;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: sys.control,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return Stack(
                children: <Widget>[
                  for (var i = 0; i < spec.zones.length; i++)
                    _positionedZone(spec.zones[i], i, w, h),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _positionedZone(
    SnapZoneFraction zone,
    int index,
    double totalWidth,
    double totalHeight,
  ) {
    final left = zone.left * totalWidth + 1.5;
    final top = zone.top * totalHeight + 1.5;
    final width = (zone.width * totalWidth - 3.0).clamp(6.0, totalWidth);
    final height = (zone.height * totalHeight - 3.0).clamp(6.0, totalHeight);
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: _SnapZoneTile(
        semanticLabel: '${spec.label}: ${describeSnapZone(zone)}',
        onHoverChanged: (hovered) => onHoverZone(hovered ? zone : null),
        onTap: () => onSelectZone(zone),
      ),
    );
  }
}

class _SnapZoneTile extends StatefulWidget {
  const _SnapZoneTile({
    required this.semanticLabel,
    required this.onHoverChanged,
    required this.onTap,
  });

  final String semanticLabel;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onTap;

  @override
  State<_SnapZoneTile> createState() => _SnapZoneTileState();
}

class _SnapZoneTileState extends State<_SnapZoneTile> {
  var _hovered = false;
  var _focused = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final highlighted = _hovered || _focused;
    final restFill = sys.panel.withValues(alpha: sys.dark ? 0.92 : 0.72);

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Squash(
        scaleX: 0.05,
        scaleY: 0.07,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) {
            setState(() => _hovered = true);
            widget.onHoverChanged(true);
          },
          onExit: (_) {
            setState(() => _hovered = false);
            widget.onHoverChanged(false);
          },
          child: SpringValue(
            value: highlighted ? 1.0 : 0.0,
            spring: LiquidSprings.layout,
            builder: (context, t, _) {
              final k = t.clamp(0.0, 1.0);
              final fill = Color.lerp(restFill, sys.controlOn, k)!;
              final radius = 7.0 - 2.0 * k;
              return Material(
                color: fill,
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onTap,
                  onFocusChange: (focused) {
                    setState(() => _focused = focused);
                    widget.onHoverChanged(focused);
                  },
                  splashFactory: NoSplash.splashFactory,
                  child: const SizedBox.expand(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SnapQuickActionPill extends StatelessWidget {
  const _SnapQuickActionPill({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Squash(
      scaleX: 0.04,
      scaleY: 0.06,
      child: Material(
        color: sys.control,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          hoverColor: sys.onPanel.withValues(alpha: 0.09),
          splashFactory: NoSplash.splashFactory,
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 15, color: sys.onPanel),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: sys.onPanel,
                        fontVariations: const [FontVariation('wght', 560)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SnapQuickIconPill extends StatelessWidget {
  const _SnapQuickIconPill({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Tooltip(
      message: tooltip,
      child: Squash(
        scaleX: 0.05,
        scaleY: 0.06,
        child: Material(
          color: sys.control,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            hoverColor: sys.onPanel.withValues(alpha: 0.09),
            splashFactory: NoSplash.splashFactory,
            child: SizedBox(
              width: 38,
              height: 32,
              child: Center(child: Icon(icon, size: 16, color: sys.onPanel)),
            ),
          ),
        ),
      ),
    );
  }
}
