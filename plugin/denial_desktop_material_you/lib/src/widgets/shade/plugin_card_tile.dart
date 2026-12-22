import 'dart:math' as math;

import 'package:denial_flutter_sdk/dashboard.dart' show ShellDashboardCard;
import 'package:denial_flutter_sdk/shell_theme.dart';
// Plugins may still draw with it.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../google/google_look.dart';
import '../google/google_motion.dart';
import 'shade_live_scope.dart';

/// The card's ID among the tiles. A plugin may give a card and a switch the
/// same one.
String pluginCardTileId(ShellDashboardCard card) => 'card:${card.id}';

/// The name of a card, which only has an ID: what follows the package, in
/// words.
String pluginCardLabel(String id) {
  final words = id
      .split('.')
      .last
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp('[_-]+'), ' ')
      .trim()
      .toLowerCase();
  return words.isEmpty ? id : words[0].toUpperCase() + words.substring(1);
}

/// A plugin's dashboard card as a tile of two by two. What the card does not
/// take presses for itself opens all of it.
class PluginCardTile extends StatelessWidget {
  const PluginCardTile({required this.card, required this.onOpen, super.key});

  static const double _radius = 28;

  final ShellDashboardCard card;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: pluginCardLabel(card.id),
    onTap: onOpen,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onOpen,
      onLongPress: onOpen,
      onSecondaryTap: onOpen,
      child: RepaintBoundary(
        child: GoogleSurface(
          color: GoogleLook.of(context).surfaceContainerHighest,
          radius: _radius,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_radius),
            child: Padding(
              padding: const EdgeInsets.all(12),
              // As in the dashboard, it is only there while it is seen.
              child: ShadeLiveScope.of(context)
                  ? PluginCardFit(child: PluginCardContent(card: card))
                  : null,
            ),
          ),
        ),
      ),
    ),
  );
}

/// What a plugin draws, in Google's colours and font as far as it takes them
/// from the shell's theme or Material's, of either package. Colours a plugin
/// wrote out itself stay as they are.
class PluginCardContent extends StatelessWidget {
  const PluginCardContent({required this.card, super.key});

  final ShellDashboardCard card;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final shell = ShellTheme.of(context);
    final font = GoogleLook.fontOf(context);
    final text = shell.text.base.copyWith(
      color: scheme.onSurface,
      fontSize: 14,
      fontVariations: GoogleLook.rounded,
      decoration: TextDecoration.none,
    );
    return Theme(
      data: ThemeData(
        colorScheme: scheme,
        fontFamily: font,
        splashFactory: NoSplash.splashFactory,
      ),
      child: flutter.Theme(
        data: flutter.ThemeData(
          colorScheme: _flutterScheme(scheme),
          fontFamily: font,
          splashFactory: flutter.NoSplash.splashFactory,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: flutter.Material(
            type: flutter.MaterialType.transparency,
            textStyle: text,
            child: IconTheme.merge(
              data: IconThemeData(color: scheme.onSurface, size: 22),
              child: Builder(builder: card.build),
            ),
          ),
        ),
      ),
    );
  }

  /// The same scheme for widgets of Flutter's own Material library.
  static flutter.ColorScheme _flutterScheme(ColorScheme scheme) =>
      flutter.ColorScheme(
        brightness: scheme.brightness,
        primary: scheme.primary,
        onPrimary: scheme.onPrimary,
        primaryContainer: scheme.primaryContainer,
        onPrimaryContainer: scheme.onPrimaryContainer,
        secondary: scheme.secondary,
        onSecondary: scheme.onSecondary,
        secondaryContainer: scheme.secondaryContainer,
        onSecondaryContainer: scheme.onSecondaryContainer,
        tertiary: scheme.tertiary,
        onTertiary: scheme.onTertiary,
        tertiaryContainer: scheme.tertiaryContainer,
        onTertiaryContainer: scheme.onTertiaryContainer,
        error: scheme.error,
        onError: scheme.onError,
        errorContainer: scheme.errorContainer,
        onErrorContainer: scheme.onErrorContainer,
        surface: scheme.surface,
        onSurface: scheme.onSurface,
        onSurfaceVariant: scheme.onSurfaceVariant,
        surfaceDim: scheme.surfaceDim,
        surfaceBright: scheme.surfaceBright,
        surfaceContainerLowest: scheme.surfaceContainerLowest,
        surfaceContainerLow: scheme.surfaceContainerLow,
        surfaceContainer: scheme.surfaceContainer,
        surfaceContainerHigh: scheme.surfaceContainerHigh,
        surfaceContainerHighest: scheme.surfaceContainerHighest,
        outline: scheme.outline,
        outlineVariant: scheme.outlineVariant,
        inverseSurface: scheme.inverseSurface,
        onInverseSurface: scheme.onInverseSurface,
        inversePrimary: scheme.inversePrimary,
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
