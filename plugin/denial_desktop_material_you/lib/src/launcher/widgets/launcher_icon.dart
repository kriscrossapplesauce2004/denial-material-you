import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/rendering.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';

import '../../widgets/google/google_look.dart';
import '../../widgets/symbols.dart';
import '../home_grid_geometry.dart';
import '../home_preferences.dart';
import '../shaped_icon_image.dart';

/// An application's home icon at the size its parent gives it: the desktop
/// icon file in the shape all icons share, or a local application's glyph on
/// an accent plate of that shape.
///
/// Every place that draws an app as an icon uses this, so a transition that
/// starts or ends on a home icon draws exactly the same pixels.
class LauncherIcon extends ConsumerWidget {
  const LauncherIcon({
    super.key,
    this.iconPath,
    this.icon,
    this.rasterize = false,
  });

  LauncherIcon.of(HomeGridItem item, {Key? key, bool rasterize = false})
    : this(
        key: key,
        iconPath: item.app?.iconPath,
        icon: item.localApp?.icon,
        rasterize: rasterize,
      );

  final String? iconPath;
  final IconData? icon;

  /// Draws a glyph icon from an image while it scales: a font glyph drawn at
  /// every animated size would be rasterized again for each.
  final bool rasterize;

  /// A glyph fills this share of its plate, and of the box without one.
  static const double plateGlyphFraction = 0.56;
  static const double glyphFraction = 72 / 85;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shape = ref.watch(homeIconShapeProvider);
    final glyph = icon;
    final path = iconPath;
    if (glyph != null) {
      return _LauncherGlyph(glyph, shape: shape, rasterize: rasterize);
    }
    if (shape == HomeIconShape.original) return AppIconImage(iconPath: path);
    final fallback = _LauncherGlyph(
      Symbols.apps,
      shape: shape,
      rasterize: rasterize,
    );
    if (path == null) return fallback;
    return Image(
      // One picture at home's size serves every smaller place too, so the
      // same icon looks the same everywhere and is prepared once.
      image: ShapedIconImage(
        path: path,
        pixels: (HomeTileMetrics.icon * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(85, 384),
        shape: shape,
        currentColor: context.shellColors.fallbackAppIcon,
      ),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _LauncherGlyph extends StatelessWidget {
  const _LauncherGlyph(
    this.glyph, {
    required this.shape,
    required this.rasterize,
  });

  final IconData glyph;
  final HomeIconShape shape;
  final bool rasterize;

  @override
  Widget build(BuildContext context) {
    final plated = shape != HomeIconShape.original;
    final look = GoogleLook.of(context);
    final symbol = ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide;
          final glyph = Icon(
            this.glyph,
            size:
                side *
                (plated
                    ? LauncherIcon.plateGlyphFraction
                    : LauncherIcon.glyphFraction),
            color: plated
                ? look.onPrimaryContainer
                : ShellTheme.of(context).accentPalette.primary,
          );
          return Center(
            child: !plated
                ? glyph
                : SizedBox.square(
                    dimension: side,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: look.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          side * shape.radiusFraction,
                        ),
                      ),
                      child: Center(child: glyph),
                    ),
                  ),
          );
        },
      ),
    );
    if (!rasterize) return symbol;
    return SnapshotWidget(
      controller: _alwaysSnapshot,
      mode: SnapshotMode.permissive,
      child: symbol,
    );
  }
}

final _alwaysSnapshot = SnapshotController(allowSnapshotting: true);
