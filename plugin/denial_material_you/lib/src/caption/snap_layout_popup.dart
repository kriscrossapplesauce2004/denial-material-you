import 'package:denial_flutter_sdk/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/scheme.dart' show GlassTier;
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'snap_layout_math.dart';

export 'snap_layout_math.dart'
    show SnapLayoutSpec, SnapZoneFraction, snapLayoutSpecs;

/// Flutter [Rect]-backed snap layout preset matching [snapLayoutSpecs].
@immutable
class SnapLayoutPreset {
  const SnapLayoutPreset({required this.label, required this.zones});

  final String label;
  final List<Rect> zones;
}

/// The four Converge Material You desktop snap layout presets.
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

/// Floating glass popup offering Converge's 4 snap-zone presets anchored
/// beneath the window caption's maximize button.
class SnapLayoutPopup extends StatelessWidget {
  const SnapLayoutPopup({
    required this.anchorGlobalRect,
    required this.screenSize,
    required this.onSelectZone,
    required this.onDismiss,
    this.windowTitle,
    this.onPointerEntered,
    this.onPointerExited,
    super.key,
  });

  final Rect anchorGlobalRect;
  final Size screenSize;
  final ValueChanged<Rect> onSelectZone;
  final VoidCallback onDismiss;
  final String? windowTitle;
  final VoidCallback? onPointerEntered;
  final VoidCallback? onPointerExited;

  static const double _cardWidth = 72;
  static const double _cardHeight = 48;
  static const double _cardGap = 8;
  static const double _headerHeight = 24;
  static const double _outerPad = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bounds = computeSnapPopupBounds(
      anchorTop: anchorGlobalRect.top,
      anchorBottom: anchorGlobalRect.bottom,
      anchorRight: anchorGlobalRect.right,
      screenWidth: screenSize.width,
      screenHeight: screenSize.height,
      presetCount: snapLayoutPresets.length,
      cardWidth: _cardWidth,
      cardHeight: _cardHeight,
      cardGap: _cardGap,
      headerHeight: _headerHeight,
      outerPad: _outerPad,
    );
    final headerLabel = (windowTitle?.trim().isNotEmpty ?? false)
        ? 'Snap ${windowTitle!.trim()}'
        : 'Snap layout';

    return ShellInputRegion(
      debugLabel: 'material_you_snap_layout',
      pointerPolicy: ShellPointerPolicy.fullScene,
      keyboardPolicy: ShellKeyboardPolicy.capture,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): onDismiss,
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: onDismiss,
                  onSecondaryTap: onDismiss,
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned(
                left: bounds.left,
                top: bounds.top,
                width: bounds.width,
                child: MouseRegion(
                  onEnter: (_) => onPointerEntered?.call(),
                  onExit: (_) => onPointerExited?.call(),
                  child: SpringValue(
                    from: 0.55,
                    value: 1.0,
                    spring: LiquidSprings.growIn,
                    builder: (context, scale, child) => Transform.scale(
                      scale: scale,
                      alignment: bounds.placedBelow
                          ? Alignment.topRight
                          : Alignment.bottomRight,
                      child: child,
                    ),
                    child: GlassBox(
                      radius: 20,
                      tier: GlassTier.menu,
                      shadow: true,
                      borderRadius: BorderRadius.circular(20),
                      padding: const EdgeInsets.all(_outerPad),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          SizedBox(
                            height: _headerHeight,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  headerLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontVariations: const <FontVariation>[
                                      FontVariation('wght', 620),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              for (
                                var i = 0;
                                i < snapLayoutPresets.length;
                                i++
                              ) ...<Widget>[
                                if (i > 0) const SizedBox(width: _cardGap),
                                _SnapPresetCard(
                                  preset: snapLayoutPresets[i],
                                  width: _cardWidth,
                                  height: _cardHeight,
                                  onSelectZone: (zone) {
                                    onSelectZone(zone);
                                    onDismiss();
                                  },
                                ),
                              ],
                            ],
                          ),
                        ],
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
    required this.preset,
    required this.width,
    required this.height,
    required this.onSelectZone,
  });

  final SnapLayoutPreset preset;
  final double width;
  final double height;
  final ValueChanged<Rect> onSelectZone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: scheme.onSurface.withValues(alpha: 0.10),
            width: 0.75,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return Stack(
                children: <Widget>[
                  for (var i = 0; i < preset.zones.length; i++)
                    _positionedZone(context, i, preset.zones[i], w, h),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _positionedZone(
    BuildContext context,
    int index,
    Rect zone,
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
        semanticLabel: '${preset.label} zone ${index + 1}',
        onTap: () => onSelectZone(zone),
      ),
    );
  }
}

class _SnapZoneTile extends StatefulWidget {
  const _SnapZoneTile({required this.semanticLabel, required this.onTap});

  final String semanticLabel;
  final VoidCallback onTap;

  @override
  State<_SnapZoneTile> createState() => _SnapZoneTileState();
}

class _SnapZoneTileState extends State<_SnapZoneTile> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlighted = _hovered || _focused;
    final fill = highlighted
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.18);

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Tooltip(
        message: widget.semanticLabel,
        waitDuration: const Duration(milliseconds: 480),
        child: Squash(
          scaleX: 0.05,
          scaleY: 0.07,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: widget.onTap,
              onFocusChange: (focused) => setState(() => _focused = focused),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(6),
                  border: highlighted
                      ? Border.all(
                          color: scheme.onPrimary.withValues(alpha: 0.35),
                          width: 1,
                        )
                      : null,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
