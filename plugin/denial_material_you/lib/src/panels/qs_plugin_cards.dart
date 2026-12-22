import 'dart:math' as math;

import 'package:denial_flutter_sdk/dashboard.dart';
import 'package:denial_flutter_sdk/glass_configuration.dart';
import 'package:denial_flutter_sdk/shell_color_scheme.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../color/theme.dart';

/// Cards other plugins add to Denial's dashboard. Denial injects them when it
/// builds the shell; the bar surface hands them over here.
List<ShellDashboardCard> shellDashboardCards = const [];

/// The card's ID among the tiles. A plugin may give a card and a switch the
/// same one.
String qsCardTileId(ShellDashboardCard card) => 'card:${card.id}';

/// The name of a card, which only has an ID: what follows the package, in
/// words.
String qsCardLabel(String id) {
  final words = id
      .split('.')
      .last
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp('[_-]+'), ' ')
      .trim()
      .toLowerCase();
  return words.isEmpty ? id : words[0].toUpperCase() + words.substring(1);
}

/// A plugin's card as a tile of two by two. What the card does not take
/// presses for itself opens all of it.
class QsCardTile extends StatelessWidget {
  const QsCardTile({required this.card, this.onOpen, super.key});

  final ShellDashboardCard card;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: qsCardLabel(card.id),
      child: Material(
        color: sys.control,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          onLongPress: onOpen,
          onSecondaryTap: onOpen,
          hoverColor: sys.onPanel.withValues(alpha: 0.06),
          highlightColor: sys.onPanel.withValues(alpha: 0.08),
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: PluginCardFit(child: QsCardContent(card: card)),
          ),
        ),
      ),
    );
  }
}

/// What a plugin draws, in the colours, font and flat surfaces of this panel
/// as far as it takes them from Denial's theme or Material's. Colours a
/// plugin wrote out itself stay as they are.
class QsCardContent extends StatelessWidget {
  const QsCardContent({required this.card, super.key});

  final ShellDashboardCard card;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final theme = Theme.of(context);
    final shell = ShellTheme.of(context);
    return ShellTheme(
      data: shell.copyWith(
        accent: sys.controlOn,
        fontFamily: shell.fontFamily.isEmpty
            ? 'packages/denial_material_you/GoogleSansFlex'
            : null,
        transparencyMode: ShellTransparencyMode.off,
        panelOpacity: 1,
        cardOpacity: 1,
        colors: _shellColors(sys, shell.colors),
      ),
      child: Theme(
        data: theme.copyWith(
          colorScheme: _materialColors(sys, theme.colorScheme),
          textTheme: theme.textTheme.apply(
            bodyColor: sys.onPanel,
            displayColor: sys.onPanel,
          ),
          splashFactory: NoSplash.splashFactory,
        ),
        child: Material(
          type: MaterialType.transparency,
          textStyle: theme.textTheme.bodyMedium?.copyWith(color: sys.onPanel),
          child: IconTheme.merge(
            data: IconThemeData(color: sys.onPanel, size: 22),
            child: Builder(builder: card.build),
          ),
        ),
      ),
    );
  }

  /// A surface on the tile, [step] of the way to its ink.
  static Color _raised(SystemRoles sys, double step) =>
      Color.lerp(sys.control, sys.onPanel, step)!;

  static ColorScheme _materialColors(SystemRoles sys, ColorScheme base) =>
      base.copyWith(
        primary: sys.controlOn,
        onPrimary: sys.onControlOn,
        primaryContainer: _raised(sys, 0.18),
        onPrimaryContainer: sys.onPanel,
        secondaryContainer: _raised(sys, 0.14),
        onSecondaryContainer: sys.onPanel,
        surface: sys.control,
        onSurface: sys.onPanel,
        onSurfaceVariant: sys.onPanelVariant,
        surfaceContainerLowest: sys.control,
        surfaceContainerLow: _raised(sys, 0.05),
        surfaceContainer: _raised(sys, 0.08),
        surfaceContainerHigh: _raised(sys, 0.11),
        surfaceContainerHighest: _raised(sys, 0.14),
      );

  static ShellColorScheme _shellColors(
    SystemRoles sys,
    ShellColorScheme base,
  ) => ShellColorScheme(
    brightness: sys.dark ? Brightness.dark : Brightness.light,
    background: sys.control,
    surfaceContainerLow: _raised(sys, 0.05),
    surfaceContainer: _raised(sys, 0.08),
    surfaceContainerHigh: _raised(sys, 0.11),
    surfaceContainerHighest: _raised(sys, 0.14),
    textPrimary: sys.onPanel,
    panelText: sys.onPanel,
    textSecondary: sys.onPanelVariant,
    textTertiary: Color.lerp(sys.onPanelVariant, sys.control, 0.2)!,
    panelBackground: sys.control,
    panelBackgroundBottom: sys.control,
    panelHighlight: _raised(sys, 0.08),
    tileOff: _raised(sys, 0.11),
    tileIcon: _raised(sys, 0.14),
    chip: _raised(sys, 0.11),
    overviewScrim: base.overviewScrim,
    hairline: Colors.transparent,
    hairlineSoft: Colors.transparent,
    hairlineWindow: base.hairlineWindow,
    windowFrameSurface: base.windowFrameSurface,
    shadow: base.shadow,
    shadowSoft: base.shadowSoft,
    sliderThumb: sys.controlOn,
    brightnessTrack: _raised(sys, 0.14),
    volumeTrack: _raised(sys, 0.14),
    wallpaperEffectTrack: _raised(sys, 0.14),
    gestureArmed: sys.controlOn,
    gesturePill: base.gesturePill,
    launchSurface: sys.control,
    fallbackAppIcon: base.fallbackAppIcon,
    performanceGood: base.performanceGood,
    performanceWarning: base.performanceWarning,
    performanceBad: base.performanceBad,
    glyphInactive: sys.onPanel.withValues(alpha: 0.4),
  );
}

/// Lays a plugin's card out for a dashboard and shows all of it in a tile.
///
/// The card gets the width its content asks for, up to a point, and as much
/// height as it wants, then shrinks to the tile. One that would become too
/// small to read is cut off at the bottom instead.
class PluginCardFit extends SingleChildRenderObjectWidget {
  const PluginCardFit({required Widget super.child, super.key});

  @override
  RenderPluginCardFit createRenderObject(BuildContext context) =>
      RenderPluginCardFit();
}

class RenderPluginCardFit extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  /// The smallest a card is drawn.
  static const double minScale = 0.55;

  /// How much wider than the tile a card is laid out for its content's sake.
  static const double _roomy = 1.6;

  double _scale = 1;
  Offset _shift = Offset.zero;

  double get scale => _scale;

  Matrix4 get _transform => Matrix4.identity()
    ..translateByDouble(_shift.dx, _shift.dy, 0, 1)
    ..scaleByDouble(_scale, _scale, 1, 1);

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null || size.isEmpty) return;
    var width = _contentWidth(child).clamp(size.width, size.width * _roomy);
    final widest = size.width / minScale;
    while (true) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      _scale = size.width / width;
      if (child.size.height * _scale <= size.height || width >= widest) break;
      width = math.min(width + size.width * 0.15, widest);
    }
    _shift = Offset(
      0,
      math.max(0, (size.height - child.size.height * _scale) / 2),
    );
  }

  /// The width at which nothing wraps; none for content that cannot tell.
  static double _contentWidth(RenderBox child) {
    try {
      return child.getMaxIntrinsicWidth(double.infinity);
    } on Object {
      return 0;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || size.isEmpty) return;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child != null &&
      result.addWithPaintTransform(
        transform: _transform,
        position: position,
        hitTest: (result, position) =>
            child!.hitTest(result, position: position),
      );
}
