import 'dart:math' as math;

import 'package:denial_flutter_sdk/effects.dart';
import 'package:denial_flutter_sdk/materials.dart' show DenialSurfaceGeometry;
import 'package:denial_flutter_sdk/theme.dart';
import 'package:flutter/material.dart';

import '../color/theme.dart';
import 'glass_light_field.dart';
import 'motion.dart';

export 'glass_light_field.dart';
export 'glossy_fill.dart';

/// Luminous tinted liquid glass in the wallpaper's Material 3 palette.
///
/// Combines Denial's real Impeller `ImageFilterConfig.glass` /
/// `ShellBackdropBlur(separateChild: true)` with a translucent primary-tinted
/// optical veil, a living directional specular rim catchlight driven by
/// [GlassLightField] (zero Riverpod rebuilds; auto-sleeps when hidden/idle),
/// and layered floating elevation shadows.
class GlassBox extends StatefulWidget {
  const GlassBox({
    required this.child,
    this.radius,
    this.borderRadius,
    this.tier = GlassTier.panel,
    this.tint,
    this.grouped = false,
    this.shadow = false,
    this.showBorder = true,
    this.specularRim = true,
    this.rimTracking = true,
    this.rimIntensity = 1.0,
    this.bottomHairlineOnly = false,
    this.opacity,
    this.padding,
    this.blur = true,
    this.solidFill,
    super.key,
  });

  final Widget child;

  /// An opaque fill that replaces the glass entirely: no blur, gradient,
  /// rim or sheen. System panels (Quick Settings, notifications, menus) use
  /// this; the shadow still applies.
  final Color? solidFill;

  /// False when a host already blurs behind this box; avoids a second,
  /// costly backdrop pass over the same pixels.
  final bool blur;

  /// Uniform corner radius in logical pixels (defaults to `tier.defaultRadius`
  /// and is published to [DenialSurfaceGeometry] for nested children).
  final double? radius;

  /// Optional custom [BorderRadius] (e.g. top-only sheet corners). Defaults to
  /// `BorderRadius.circular(radius ?? tier.defaultRadius)`.
  final BorderRadius? borderRadius;

  /// Visual elevation tier picking the tinted backing, radius, and floor.
  final GlassTier tier;

  /// Optional explicit colour role to tint with; defaults to the tier's
  /// scheme-tinted glass backing.
  final Color? tint;

  /// Share one engine blur pass across non-overlapping siblings inside a
  /// `BackdropGroup`. Never enable for overlapping windows or flyouts.
  final bool grouped;

  /// Paint the floating-surface layered drop shadow behind the glass.
  final bool shadow;

  /// Paint the rim edge around the surface.
  final bool showBorder;

  /// Paint the living directional specular catchlight rim.
  final bool specularRim;

  /// Subscribe to [GlassLightScope] for live pointer-tracked / idle-drifting
  /// specular rim and Impeller refraction angles.
  final bool rimTracking;

  /// Scalar (`0.0` to `1.5`) tuning specular rim brilliance.
  final double rimIntensity;

  /// Paint only the top sheen + bottom specular hairline (ideal for the
  /// full-bleed desktop top bar).
  final bool bottomHairlineOnly;

  /// Presentation opacity from the surface host (`ShellSurfacePresentation`).
  final Animation<double>? opacity;

  final EdgeInsetsGeometry? padding;

  @override
  State<GlassBox> createState() => _GlassBoxState();
}

class _GlassBoxState extends State<GlassBox> {
  GlassLightField? _field;
  bool _registered = false;

  bool get _wantsTracking =>
      widget.specularRim && widget.rimTracking && !widget.bottomHairlineOnly;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncField(GlassLightScope.maybeOf(context));
  }

  @override
  void didUpdateWidget(covariant GlassBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncField(_field);
  }

  void _syncField(GlassLightField? next) {
    final shouldRegister = next != null && _wantsTracking;
    if (_registered && (!shouldRegister || !identical(_field, next))) {
      _field?.unregisterSurface();
      _registered = false;
    }
    _field = next;
    if (shouldRegister && !_registered) {
      next.registerSurface();
      _registered = true;
    }
  }

  Offset? _globalCenter() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    return renderObject.localToGlobal(renderObject.size.center(Offset.zero));
  }

  GlassLightSample _sampleLight() {
    final field = _field;
    if (field == null || !_wantsTracking) {
      return GlassLightSample.fallback;
    }
    return field.sampleForCenter(_globalCenter());
  }

  @override
  void dispose() {
    if (_registered) {
      _field?.unregisterSurface();
      _registered = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = context.shellTheme;
    final look = MaterialYouScope.of(context);
    final scheme = look.scheme;
    final tokens = look.tokens;
    final dark = scheme.brightness == Brightness.dark;
    final effectiveRadius = widget.radius ?? widget.tier.defaultRadius;

    final alpha = widget.tint == null
        ? look.glassOpacityFor(widget.tier, shell.effectivePanelOpacity)
        : glassOpacity(
            userOpacity: shell.effectivePanelOpacity,
            floor: look.glassFloorFor(widget.tier),
          );

    final shape = widget.borderRadius ?? BorderRadius.circular(effectiveRadius);
    final baseColor = widget.tint ?? look.glassFillFor(widget.tier);
    // Subtle optical gradient: slightly brighter/primary-lifted toward the top
    // catchlight edge, tapering to the pure tinted backing below.
    final topColor = Color.lerp(
      baseColor,
      dark ? scheme.primary : Colors.white,
      dark ? 0.08 : 0.18,
    )!.withValues(alpha: (alpha * (dark ? 1.03 : 1.04)).clamp(0.0, 1.0));
    final bottomColor = baseColor.withValues(alpha: alpha);

    Widget content = widget.padding == null
        ? widget.child
        : Padding(padding: widget.padding!, child: widget.child);

    content = DenialSurfaceGeometry(radius: effectiveRadius, child: content);

    if (widget.solidFill case final fill?) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: shape,
          boxShadow: widget.shadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.36 : 0.12),
                    blurRadius: 24,
                    spreadRadius: -6,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: content,
      );
    }

    final double intensity = widget.rimIntensity.clamp(0.0, 1.5);
    final lightField = _wantsTracking ? _field : null;

    final Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
        borderRadius: widget.bottomHairlineOnly ? null : shape,
      ),
      child: widget.showBorder
          ? CustomPaint(
              foregroundPainter: _SpecularRimPainter(
                repaint: lightField,
                sampleLight: _sampleLight,
                borderRadius: widget.bottomHairlineOnly
                    ? BorderRadius.zero
                    : shape,
                bottomHairlineOnly: widget.bottomHairlineOnly,
                specularRim: widget.specularRim,
                dark: dark,
                intensity: intensity,
                highlightColor: tokens.glassRimHighlight,
                bounceColor: tokens.glassRimBounce,
                hairlineColor: tokens.glassRimHairline,
                topSheenColor: tokens.glassInnerTopSheen,
                bottomBevelColor: tokens.glassInnerBottomBevel,
                primaryColor: scheme.primary,
              ),
              child: content,
            )
          : content,
    );

    // Note: ShellBackdropBlur asserts `blendMode == BlendMode.src` whenever
    // `separateChild: true` (and switches internally to srcOver when `opacity`
    // is non-null). Leaving blendMode at its default keeps debug & release safe.
    final glassMode =
        widget.blur &&
        alpha < 1 &&
        !widget.grouped &&
        widget.opacity == null &&
        shell.transparencyMode == ShellTransparencyMode.glass;
    Widget box = glassMode
        ? _EngineGlass(
            borderRadius: shape,
            config: shell.glass,
            sigma: math.max(
              shell.glass.blurSigma,
              _mockupBlurSigma(widget.tier),
            ),
            tint: scheme.primary,
            lightField: lightField,
            sampleLight: _sampleLight,
            child: surface,
          )
        : ShellBackdropBlur(
            blur: widget.blur && shell.backdropBlurEnabled && alpha < 1,
            grouped: widget.grouped,
            borderRadius: shape,
            separateChild: true,
            opacity: widget.opacity,
            child: surface,
          );

    if (widget.shadow) {
      box = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.44 : 0.14),
              blurRadius: 34,
              spreadRadius: -10,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.22 : 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: box,
      );
    }
    return box;
  }
}

/// Custom painter rendering Denial's living directional conic rim catchlight
/// (`1.3 px` `SweepGradient` rotated by live light angle), `1 px` top inner
/// sheen, and `1.5 px` bottom dark bevel. Repaints directly off
/// [GlassLightField] with zero widget rebuilds.
class _SpecularRimPainter extends CustomPainter {
  const _SpecularRimPainter({
    required this.sampleLight,
    required this.borderRadius,
    required this.bottomHairlineOnly,
    required this.specularRim,
    required this.dark,
    required this.intensity,
    required this.highlightColor,
    required this.bounceColor,
    required this.hairlineColor,
    required this.topSheenColor,
    required this.bottomBevelColor,
    required this.primaryColor,
    super.repaint,
  });

  final GlassLightSample Function() sampleLight;
  final BorderRadius borderRadius;
  final bool bottomHairlineOnly;
  final bool specularRim;
  final bool dark;
  final double intensity;
  final Color highlightColor;
  final Color bounceColor;
  final Color hairlineColor;
  final Color topSheenColor;
  final Color bottomBevelColor;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    if (bottomHairlineOnly) {
      if (specularRim && intensity > 0) {
        canvas.drawLine(
          const Offset(0, 0.5),
          Offset(size.width, 0.5),
          Paint()
            ..strokeWidth = 1.0
            ..color = topSheenColor.withValues(
              alpha: (topSheenColor.a * 0.55 * intensity).clamp(0.0, 1.0),
            ),
        );
      }
      final bottomShader = LinearGradient(
        colors: [
          hairlineColor,
          Color.lerp(
            hairlineColor,
            highlightColor,
            0.35 * intensity.clamp(0.0, 1.0),
          )!,
          Color.lerp(
            hairlineColor,
            primaryColor.withValues(alpha: dark ? 0.34 : 0.24),
            0.35 * intensity.clamp(0.0, 1.0),
          )!,
          hairlineColor,
        ],
        stops: const [0.0, 0.3, 0.7, 1.0],
      ).createShader(Rect.fromLTWH(0, size.height - 1, size.width, 1));
      canvas.drawLine(
        Offset(0, size.height - 0.5),
        Offset(size.width, size.height - 0.5),
        Paint()
          ..strokeWidth = 0.9
          ..shader = bottomShader,
      );
      return;
    }

    final rrect = borderRadius.toRRect(rect);

    if (!specularRim || intensity <= 0) {
      canvas.drawRRect(
        rrect.deflate(0.45),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = hairlineColor,
      );
      return;
    }

    final sample = sampleLight();
    final effectiveIntensity = (intensity * sample.intensity).clamp(0.0, 1.5);

    // 1. Living 1.3 px directional conic specular rim catchlight rotated by
    //    `sample.angle`: bright peak at 0°, soft falloff, counter-bounce at 180°.
    final peak = highlightColor.withValues(
      alpha: (highlightColor.a * effectiveIntensity).clamp(0.0, 1.0),
    );
    final soft = highlightColor.withValues(
      alpha: (highlightColor.a * 0.22 * effectiveIntensity).clamp(0.0, 1.0),
    );
    final quiet = hairlineColor.withValues(
      alpha: (hairlineColor.a * 0.55).clamp(0.0, 1.0),
    );
    final bounce = bounceColor.withValues(
      alpha: (bounceColor.a * effectiveIntensity).clamp(0.0, 1.0),
    );

    final sweep = SweepGradient(
      center: Alignment.center,
      transform: GradientRotation(sample.angle),
      colors: [peak, soft, quiet, bounce, quiet, soft, peak],
      stops: const [0.0, 0.16, 0.32, 0.50, 0.68, 0.84, 1.0],
    );

    canvas.drawRRect(
      rrect.deflate(0.65),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..shader = sweep.createShader(rect),
    );

    // 2. 1 px top inner sheen.
    final topSheen = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        topSheenColor.withValues(
          alpha: (topSheenColor.a * 0.60 * effectiveIntensity).clamp(0.0, 1.0),
        ),
        Colors.transparent,
      ],
      stops: const [0.0, 0.12],
    );
    canvas.drawRRect(
      rrect.deflate(1.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = topSheen.createShader(rect),
    );

    // 3. 1.5 px bottom dark bevel giving optical lens thickness.
    final bottomBevel = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.transparent, bottomBevelColor],
      stops: const [0.88, 1.0],
    );
    canvas.drawRRect(
      rrect.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = bottomBevel.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SpecularRimPainter old) =>
      old.borderRadius != borderRadius ||
      old.bottomHairlineOnly != bottomHairlineOnly ||
      old.specularRim != specularRim ||
      old.dark != dark ||
      old.intensity != intensity ||
      old.highlightColor != highlightColor ||
      old.bounceColor != bounceColor ||
      old.hairlineColor != hairlineColor ||
      old.topSheenColor != topSheenColor ||
      old.bottomBevelColor != bottomBevelColor ||
      old.primaryColor != primaryColor;
}

/// Lightweight translucent card/tile surface for controls living *inside* a
/// [GlassBox] (zero nested backdrop blurs).
///
/// Uses `MaterialYouTokens.glassCardFill` / `glassTileFill` (`onSurface @ 8–10%`)
/// with a delicate hairline rim and optional spring press squash.
class GlassSurfaceCard extends StatefulWidget {
  const GlassSurfaceCard({
    required this.child,
    this.radius = 20,
    this.padding,
    this.color,
    this.hoverColor,
    this.borderColor,
    this.selected = false,
    this.onTap,
    this.onSecondaryTap,
    this.squashOnPress = true,
    super.key,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? hoverColor;
  final Color? borderColor;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final bool squashOnPress;

  @override
  State<GlassSurfaceCard> createState() => _GlassSurfaceCardState();
}

class _GlassSurfaceCardState extends State<GlassSurfaceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final interactive = widget.onTap != null || widget.onSecondaryTap != null;
    final shape = BorderRadius.circular(widget.radius);

    final Color bg;
    if (widget.selected) {
      bg = widget.color ?? scheme.secondaryContainer;
    } else if (_hovered && interactive) {
      bg = widget.hoverColor ?? tokens.glassTileHoverFill;
    } else {
      bg = widget.color ?? tokens.glassCardFill;
    }

    final border =
        widget.borderColor ??
        (widget.selected
            ? scheme.primary.withValues(alpha: 0.35)
            : tokens.glassRimHairline.withValues(alpha: 0.65));

    Widget card = DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: shape,
        border: Border.all(color: border, width: 0.75),
      ),
      child: widget.padding == null
          ? widget.child
          : Padding(padding: widget.padding!, child: widget.child),
    );

    if (!interactive) return card;

    card = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onSecondaryTap: widget.onSecondaryTap,
        child: card,
      ),
    );

    if (widget.squashOnPress) {
      card = Squash(scaleX: 0.03, scaleY: 0.05, kick: 4, child: card);
    }
    return card;
  }
}

/// Per-surface frost from the mockup: airy bars, deeper sheets.
double _mockupBlurSigma(GlassTier tier) => switch (tier) {
  GlassTier.bar => 10,
  GlassTier.pill => 6,
  GlassTier.menu => 20,
  GlassTier.panel => 26,
  GlassTier.scrim => 34,
};

/// Denial's engine glass (refraction, rim light, dispersion from the user's
/// glass settings) with the mockup's per-surface blur and its x1.8 saturation,
/// fed live `(angle, intensity)` from [GlassLightField] when present.
class _EngineGlass extends StatelessWidget {
  const _EngineGlass({
    required this.borderRadius,
    required this.config,
    required this.sigma,
    required this.tint,
    required this.lightField,
    required this.sampleLight,
    required this.child,
  });

  final BorderRadius borderRadius;
  final ShellGlassConfiguration config;
  final double sigma;
  final Color tint;
  final GlassLightField? lightField;
  final GlassLightSample Function() sampleLight;
  final Widget child;

  Widget _buildBackdrop(double angle, double lightIntensity) {
    final r = borderRadius;
    final g = config;
    return BackdropFilter(
      filterConfig: ImageFilterConfig.glass(
        sigmaX: sigma,
        sigmaY: sigma,
        topLeft: r.topLeft,
        topRight: r.topRight,
        bottomRight: r.bottomRight,
        bottomLeft: r.bottomLeft,
        downsampleScale: g.quality,
        thickness: g.thickness,
        refraction: g.refraction,
        dispersion: g.dispersion,
        saturation: math.max(g.saturation, 1.8),
        tint: tint,
        tintStrength: g.tintStrength,
        brightness: g.brightness,
        lightAngle: angle,
        lightIntensity: lightIntensity,
        edgeStrength: g.edgeStrength,
        bevelWidthScale: g.bevelWidthScale,
        refractionDepthScale: g.refractionDepthScale,
        rimWidth: g.rimWidth,
        rimFalloff: g.rimFalloff,
        oppositeLightStrength: g.oppositeLightStrength,
      ),
      blendMode: BlendMode.src,
      child: const SizedBox.expand(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = config;
    final field = lightField;
    final Widget backdrop = field == null
        ? _buildBackdrop(g.lightAngle * math.pi / 180, g.lightIntensity)
        : ListenableBuilder(
            listenable: field,
            builder: (context, _) {
              final sample = sampleLight();
              return _buildBackdrop(
                sample.angle,
                g.lightIntensity * sample.intensity,
              );
            },
          );

    return ClipRRect(
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: backdrop),
          child,
        ],
      ),
    );
  }
}
