import 'dart:math' as math;

import 'package:denial_desktop_material_you/src/state/reference_shell_controller.dart';
import 'package:denial_desktop_material_you/src/state/reference_shell_state.dart';
import 'package:denial_desktop_material_you/src/state/reference_shell_metrics.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:motor/motor.dart' as motor;

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/rendering.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/shell_color_scheme.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/tokens.dart';

import '../../launcher/home_back.dart';
import '../google/google_look.dart';
import '../sampled_ink.dart';
import '../burn_in_shift.dart';
import 'shade_expansion_motion.dart';
import 'shade_live_scope.dart';
import 'plugin_status_marks.dart';
import 'shade_reference_geometry.dart';
import 'status_glyphs.dart';

/// The status row's geometry and its path into the shade header, shared by
/// [ShadeStatusBar] and [ShadeHeaderStatusLayer].
class _StatusGeometry {
  _StatusGeometry.of(BuildContext context)
    : topPadding = MediaQuery.paddingOf(context).top,
      referenceScale = colorOsShadeScaleForViewport(MediaQuery.sizeOf(context));

  final double topPadding;
  final double referenceScale;

  static const double collapsedHorizontalInset = 20;

  double get collapsedTop => topPadding + ShadeHeaderClock.rowTop;
  static const collapsedHeight = ShadeHeaderClock.rowHeight;

  double get clockStartTop =>
      collapsedTop + (collapsedHeight - ShadeHeaderClock.fontSize) / 2;
  double get clockEndTop => ShadeHeaderClock.topFor(topPadding);
  double get expandedClockInset => ShadeHeaderClock.inset * referenceScale;

  double get dateStartTop =>
      clockStartTop + ShadeHeaderClock.fontSize + ShadeHeaderClock.dateGap;
  double get dateEndTop =>
      clockEndTop +
      ShadeHeaderClock.expandedFontSize +
      ShadeHeaderClock.dateGap;

  /// The bar's strip, over the closed and the open shade alike.
  double get hitHeight => topPadding + ReferenceShellMetrics.statusBarHeight;

  Offset clockTranslation(double fraction, TextDirection direction) {
    final sign = direction == TextDirection.ltr ? 1.0 : -1.0;
    return Offset(
      sign * (expandedClockInset - collapsedHorizontalInset) * fraction,
      (clockEndTop - clockStartTop) * fraction,
    );
  }

  Offset dateTranslation(double fraction, TextDirection direction) {
    final sign = direction == TextDirection.ltr ? 1.0 : -1.0;
    return Offset(
      sign * (expandedClockInset - collapsedHorizontalInset) * fraction,
      (dateEndTop - dateStartTop) * fraction,
    );
  }

  /// The closed status bar's row, in screen coordinates.
  List<Widget> collapsedForeground(Color foreground) => [
    Positioned(
      top: collapsedTop,
      left: collapsedHorizontalInset,
      right: collapsedHorizontalInset,
      height: collapsedHeight,
      child: Row(
        children: [
          const Spacer(),
          _StatusCluster(color: foreground),
        ],
      ),
    ),
    PositionedDirectional(
      start: collapsedHorizontalInset,
      top: clockStartTop,
      child: _StatusClock(color: foreground),
    ),
  ];

  @override
  bool operator ==(Object other) =>
      other is _StatusGeometry &&
      other.topPadding == topPadding &&
      other.referenceScale == referenceScale;

  @override
  int get hashCode => Object.hash(topPadding, referenceScale);
}

/// What lies behind the closed status bar.
enum _StatusBackdrop {
  /// An app that says which color it has there.
  app,

  /// The wallpaper, or an app that says nothing: its ink is sampled.
  scene,

  /// The drawer or recents, in the theme's own colors.
  panel,
}

_StatusBackdrop _statusBackdrop(WidgetRef ref) {
  final (:recents, :moving, :app, :color) = ref.watch(
    referenceShellProvider.select(
      (state) => (
        recents: state.overviewVisible,
        moving:
            state.launchTransitionActive ||
            state.gesture == GestureDragPhase.up ||
            state.homeTransitionActive,
        app: state.foregroundWindow != null,
        color: state.foregroundWindow?.statusColorArgb != null,
      ),
    ),
  );
  if (recents || !app && ref.watch(homeDrawerCoversProvider)) {
    return _StatusBackdrop.panel;
  }
  return moving || !color ? _StatusBackdrop.scene : _StatusBackdrop.app;
}

/// The ink last sampled for the bar, where the shade's header starts from.
final _sceneInkProvider = Provider((ref) => _SceneInk());

class _SceneInk {
  Color color = SampledInk.light;
}

/// The closed status row's ink, before a sample where one is needed.
Color _statusForeground(BuildContext context, WidgetRef ref) =>
    switch (_statusBackdrop(ref)) {
      _StatusBackdrop.panel => context.shellColors.textPrimary,
      _StatusBackdrop.scene => ref.read(_sceneInkProvider).color,
      _StatusBackdrop.app => _statusForegroundFor(
        context.shellColors,
        ref.watch(
          referenceShellProvider.select(
            (state) => state.foregroundWindow?.statusColorArgb,
          ),
        ),
      ),
    };

/// The closed status row in ink that reads over what is behind it. Light ink
/// over a picture gets a soft shade from the screen's edge.
class _StatusRow extends ConsumerWidget {
  const _StatusRow(this.geometry);

  final _StatusGeometry geometry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backdrop = _statusBackdrop(ref);
    Widget row(Color ink) => Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: geometry.collapsedForeground(ink),
    );
    Widget shaded(Color ink) => DecoratedBox(
      decoration: ink.computeLuminance() > 0.5
          ? const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x59000000),
                  Color(0x33000000),
                  Color(0x00000000),
                ],
                stops: [0, 0.6, 1],
              ),
            )
          : const BoxDecoration(),
      child: row(ink),
    );
    final foreground = _statusForeground(context, ref);
    return switch (backdrop) {
      _StatusBackdrop.app => row(foreground),
      // The dark scrim of recents lets a bright wallpaper through.
      _StatusBackdrop.panel =>
        ref.watch(homeDrawerCoversProvider)
            ? row(foreground)
            : shaded(foreground),
      _StatusBackdrop.scene => SampledInk(
        columns: 8,
        fallback: SampledInk.light,
        builder: (context, ink, _) {
          ref.read(_sceneInkProvider).color = ink;
          return shaded(ink);
        },
      ),
    };
  }
}

/// The status color blends into the panel text as the shade opens.
Color _statusColorAt(Color foreground, Color panelText, double progress) {
  return Color.lerp(
    foreground,
    panelText,
    ColorOsShadeMotion.blurFraction(progress),
  )!;
}

/// The always-on top status bar. Dragging it down opens the quick-settings
/// shade. Time and battery are isolated into their own consumers so their
/// periodic updates never rebuild the drag surface.
///
/// While the shade is open, the shade draws the whole row beneath its
/// notifications through [ShadeHeaderStatusLayer]; the bar keeps only its
/// drag surface. Over a full-screen app the row slides up out of sight and
/// comes back down when the app leaves full screen.
class ShadeStatusBar extends ConsumerStatefulWidget {
  const ShadeStatusBar({
    super.key,
    this.shadeProgress,
    this.onDragStart,
    this.underSheet = false,
  });

  final Animation<double>? shadeProgress;
  final ValueChanged<Offset>? onDragStart;

  /// The shade comes down as a sheet over this bar, with its own header:
  /// the row stays as it is until the sheet's edge has passed it.
  final bool underSheet;

  @override
  ConsumerState<ShadeStatusBar> createState() => _ShadeStatusBarState();
}

class _ShadeStatusBarState extends ConsumerState<ShadeStatusBar> {
  double _screenHeight = 0;
  double _hitHeight = 0;
  bool _covered = false;

  bool _isCovered() {
    final progress = widget.shadeProgress?.value ?? 0;
    return widget.underSheet
        ? _hitHeight > 0 && progress * _screenHeight >= _hitHeight
        : progress > 0;
  }

  void _onProgress() {
    final covered = _isCovered();
    if (covered != _covered && mounted) setState(() => _covered = covered);
  }

  @override
  void initState() {
    super.initState();
    widget.shadeProgress?.addListener(_onProgress);
  }

  @override
  void didUpdateWidget(covariant ShadeStatusBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shadeProgress != widget.shadeProgress) {
      oldWidget.shadeProgress?.removeListener(_onProgress);
      widget.shadeProgress?.addListener(_onProgress);
    }
  }

  @override
  void dispose() {
    widget.shadeProgress?.removeListener(_onProgress);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(referenceShellProvider.notifier);
    final geometry = _StatusGeometry.of(context);
    _screenHeight = MediaQuery.sizeOf(context).height;
    _hitHeight = geometry.hitHeight;
    _covered = _isCovered();
    final hidden = ref.watch(
      referenceShellProvider.select((state) => state.statusBarHidden),
    );

    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: geometry.hitHeight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (details) {
          widget.onDragStart?.call(details.localPosition);
          controller.startQuickSettingsDrag(
            progress: widget.shadeProgress?.value,
          );
        },
        onVerticalDragUpdate: (details) {
          controller.updateQuickSettingsDrag(
            Offset(
              0.0,
              details.delta.dy *
                  ReferenceShellMetrics.quickSettingsDragScale(
                    MediaQuery.sizeOf(context),
                  ),
            ),
          );
        },
        onVerticalDragEnd: (details) {
          controller.endQuickSettingsDrag(details.primaryVelocity ?? 0.0);
        },
        onVerticalDragCancel: () => controller.endQuickSettingsDrag(0.0),
        // A clock or battery change repaints only the status bar; sharing a
        // picture with the rest of the chrome would damage everything down
        // to the home pill.
        child: _StatusBarSlide(
          hidden: hidden,
          distance: geometry.hitHeight,
          builder: (context, gone) => BurnInShift(
            child: RepaintBoundary(
              child: gone || _covered
                  ? const SizedBox.expand()
                  : _StatusRow(geometry),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slides the status row up by [distance] while [hidden], and back down when
/// it shows again, on a spring that keeps its speed when the request turns
/// around midway. Only the row's layer moves; [builder] learns when the row
/// is wholly out of sight, so it stops drawing the clock there.
class _StatusBarSlide extends StatefulWidget {
  const _StatusBarSlide({
    required this.hidden,
    required this.distance,
    required this.builder,
  });

  final bool hidden;
  final double distance;
  final Widget Function(BuildContext context, bool gone) builder;

  @override
  State<_StatusBarSlide> createState() => _StatusBarSlideState();
}

class _StatusBarSlideState extends State<_StatusBarSlide>
    with SingleTickerProviderStateMixin {
  /// 0 shown, 1 out of sight above the screen.
  late final motor.SingleMotionController _slide;
  final _translation = ValueNotifier(Offset.zero);
  late bool _gone = widget.hidden;

  @override
  void initState() {
    super.initState();
    _slide = motor.SingleMotionController(
      motion: ShellSprings.statusBar,
      vsync: this,
      initialValue: widget.hidden ? 1 : 0,
    )..addListener(_moved);
    _moved();
  }

  @override
  void didUpdateWidget(covariant _StatusBarSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hidden != oldWidget.hidden) {
      _slide.animateTo(widget.hidden ? 1 : 0);
    }
    if (widget.distance != oldWidget.distance) _moved();
  }

  void _moved() {
    final value = unit(_slide.value);
    _translation.value = Offset(0, -widget.distance * value);
    final gone = value >= 1;
    if (gone != _gone && mounted) setState(() => _gone = gone);
  }

  @override
  void dispose() {
    _slide.dispose();
    _translation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTranslation(
      translation: _translation,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      child: widget.builder(context, _gone),
    );
  }
}

/// The status row of an open shade: icons, clock and date, which the shade
/// draws beneath its notifications so they scroll over it. It continues the
/// status bar exactly, in the same screen coordinates.
class ShadeHeaderStatusLayer extends ConsumerStatefulWidget {
  const ShadeHeaderStatusLayer({super.key, required this.progress});

  final Animation<double> progress;

  @override
  ConsumerState<ShadeHeaderStatusLayer> createState() =>
      _ShadeHeaderStatusLayerState();
}

class _ShadeHeaderStatusLayerState
    extends ConsumerState<ShadeHeaderStatusLayer> {
  final _clockOffset = ValueNotifier<Offset>(Offset.zero);
  final _dateOffset = ValueNotifier<Offset>(Offset.zero);
  late final _dateOpacity = ValueNotifier<double>(_dateAlpha());

  late bool _shown = widget.progress.value > 0;
  _StatusGeometry? _geometry;
  TextDirection? _direction;
  Widget? _frozen;

  double _dateAlpha() {
    final fraction = ColorOsShadeMotion.translationFraction(
      widget.progress.value,
    );
    return unit((fraction - 0.6) / 0.4);
  }

  void _syncOffsets() {
    final geometry = _geometry;
    final direction = _direction;
    if (geometry == null || direction == null) return;
    final fraction = ColorOsShadeMotion.translationFraction(
      widget.progress.value,
    );
    _clockOffset.value = geometry.clockTranslation(fraction, direction);
    _dateOffset.value = geometry.dateTranslation(fraction, direction);
  }

  void _onProgress() {
    final shown = widget.progress.value > 0;
    if (shown) {
      _dateOpacity.value = _dateAlpha();
      _syncOffsets();
    }
    if (shown != _shown && mounted) {
      setState(() => _shown = shown);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_onProgress);
  }

  @override
  void didUpdateWidget(covariant ShadeHeaderStatusLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      oldWidget.progress.removeListener(_onProgress);
      widget.progress.addListener(_onProgress);
      _shown = widget.progress.value > 0;
      _dateOpacity.value = _dateAlpha();
      _syncOffsets();
    }
  }

  @override
  void dispose() {
    widget.progress.removeListener(_onProgress);
    _clockOffset.dispose();
    _dateOffset.dispose();
    _dateOpacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ShadeLiveScope.of(context)) {
      return _frozen ?? const SizedBox.shrink();
    }
    final foreground = _statusForeground(context, ref);
    final panelText = context.shellColors.panelText;
    final dateColor = context.shellColors.textSecondary;
    final geometry = _StatusGeometry.of(context);
    final direction = Directionality.of(context);
    if (_geometry != geometry || _direction != direction) {
      _geometry = geometry;
      _direction = direction;
      _syncOffsets();
    }
    return _frozen = IgnorePointer(
      child: RepaintBoundary(
        child: !_shown
            ? const SizedBox.expand()
            : Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: geometry.collapsedTop,
                    left: _StatusGeometry.collapsedHorizontalInset,
                    right: _StatusGeometry.collapsedHorizontalInset,
                    height: _StatusGeometry.collapsedHeight,
                    child: BurnInShift(
                      child: Row(
                        children: [
                          const Spacer(),
                          _AnimatedStatusColor(
                            progress: widget.progress,
                            from: foreground,
                            to: panelText,
                            builder: (_, color) => _StatusCluster(color: color),
                          ),
                        ],
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: _StatusGeometry.collapsedHorizontalInset,
                    top: geometry.clockStartTop,
                    child: CompositedTranslation(
                      translation: _clockOffset,
                      child: AnimatedBuilder(
                        animation: widget.progress,
                        child: _AnimatedStatusColor(
                          progress: widget.progress,
                          from: foreground,
                          to: panelText,
                          builder: (_, color) => _HeaderClock(
                            progress: widget.progress,
                            color: color,
                            accent: GoogleLook.of(context).primary,
                          ),
                        ),
                        builder: (context, child) {
                          // It is large already: larger text leaves it so,
                          // or it would run into the date.
                          final text = MediaQuery.textScalerOf(context)
                              .scale(1);
                          final expandedScale =
                              ShadeHeaderClock.expandedScale /
                              math.max(1, text);
                          final fraction =
                              ColorOsShadeMotion.translationFraction(
                                widget.progress.value,
                              );
                          return Transform.scale(
                            scale: 1 + (expandedScale - 1) * fraction,
                            alignment: AlignmentDirectional.topStart,
                            child: child,
                          );
                        },
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: _StatusGeometry.collapsedHorizontalInset,
                    top: geometry.dateStartTop,
                    child: CompositedTranslation(
                      translation: _dateOffset,
                      child: ValueListenableBuilder<double>(
                        valueListenable: _dateOpacity,
                        builder: (context, alpha, _) {
                          if (alpha <= 0) return const SizedBox.shrink();
                          return _StatusDate(
                            color: alpha >= 1
                                ? dateColor
                                : dateColor.withValues(
                                    alpha: dateColor.a * alpha,
                                  ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Rebuilds only when the status foreground's blended color actually changes
/// along [progress] (never when [from] equals [to], and never past the blur
/// ramp).
class _AnimatedStatusColor extends StatefulWidget {
  const _AnimatedStatusColor({
    required this.progress,
    required this.from,
    required this.to,
    required this.builder,
  });

  final Animation<double> progress;
  final Color from;
  final Color to;
  final Widget Function(BuildContext context, Color color) builder;

  @override
  State<_AnimatedStatusColor> createState() => _AnimatedStatusColorState();
}

class _AnimatedStatusColorState extends State<_AnimatedStatusColor> {
  late Color _color = _compute();

  Color _compute() =>
      _statusColorAt(widget.from, widget.to, widget.progress.value);

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_onProgress);
  }

  @override
  void didUpdateWidget(covariant _AnimatedStatusColor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      oldWidget.progress.removeListener(_onProgress);
      widget.progress.addListener(_onProgress);
    }
    _color = _compute();
  }

  void _onProgress() {
    final next = _compute();
    if (next != _color && mounted) {
      setState(() => _color = next);
    }
  }

  @override
  void dispose() {
    widget.progress.removeListener(_onProgress);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _color);
}

typedef _ClockFormatKey = ({
  int year,
  int month,
  int day,
  int hour,
  int minute,
  Locale? locale,
});

_ClockFormatKey _clockFormatKey(BuildContext context, DateTime now) => (
  year: now.year,
  month: now.month,
  day: now.day,
  hour: now.hour,
  minute: now.minute,
  locale: Localizations.maybeLocaleOf(context),
);

class _StatusClock extends ConsumerStatefulWidget {
  const _StatusClock({required this.color});

  final Color color;

  @override
  ConsumerState<_StatusClock> createState() => _StatusClockState();
}

class _StatusClockState extends ConsumerState<_StatusClock> {
  static final TextStyle _baseStyle = ShellText.statusClock.copyWith(
    fontSize: ShadeHeaderClock.fontSize,
    fontVariations: const [
      // Drawn for the size it grows to in the open shade.
      FontVariation('opsz', 48),
      FontVariation('wght', 540),
      FontVariation('ROND', 100),
    ],
    letterSpacing: 0,
  );

  _ClockFormatKey? _cachedKey;
  String? _cachedTime;
  Widget? _frozen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cachedKey = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!ShadeLiveScope.of(context)) {
      return _frozen ?? const SizedBox.shrink();
    }
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final key = _clockFormatKey(context, now);
    if (_cachedKey != key || _cachedTime == null) {
      _cachedKey = key;
      _cachedTime = localizedTime(context, now);
    }
    // The line box keeps room for descenders: the figures, not the box, sit
    // on the status marks' centre line.
    return _frozen = StatusCapCentred(
      extent: ShadeHeaderClock.fontSize,
      fontSize: ShadeHeaderClock.fontSize,
      child: Text(
        _cachedTime!,
        style: _baseStyle.copyWith(color: widget.color),
      ),
    );
  }
}

/// The parts of a written time that the open shade's clock draws apart, or
/// null for a locale that doesn't write one as two numbers.
({String before, String hours, String between, String minutes, String after})?
splitClockTime(String time) {
  final match = RegExp(
    r'^(\D*)(\d+)(\D)(\d+)(.*)$',
    dotAll: true,
  ).firstMatch(time);
  if (match == null) return null;
  return (
    before: match[1]!,
    hours: match[2]!,
    between: match[3]!,
    minutes: match[4]!,
    after: match[5]!,
  );
}

/// The clock while the shade is open. It starts as the status bar's and gets
/// lighter as it grows, as large type should, and its
/// minutes take the wallpaper's colour, with the colon at the height of
/// the figures' middle. A new minute rolls in.
class _HeaderClock extends ConsumerWidget {
  const _HeaderClock({
    required this.progress,
    required this.color,
    required this.accent,
  });

  final Animation<double> progress;
  final Color color;

  /// The minutes', once the shade is open: the wallpaper's Material primary.
  final Color accent;

  /// Each weight is a font of its own to the rasterizer, so only a few.
  static const _steps = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final time = localizedTime(context, now);
    final parts = splitClockTime(time);
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final fraction = unit(
          ColorOsShadeMotion.translationFraction(progress.value),
        );
        final step = (fraction * _steps).round() / _steps;
        final ink = _StatusClockState._baseStyle.copyWith(
          color: color,
          letterSpacing: -0.2 * fraction,
          fontVariations: [
            FontVariation('opsz', 48 + 96 * step),
            FontVariation('wght', 540 - 100 * step),
            const FontVariation('ROND', 100),
          ],
        );
        final Widget child;
        if (parts == null) {
          child = Text(time, style: ink);
        } else {
          // AM and PM stay small beside figures this large.
          final small = ink.copyWith(
            fontSize: ShadeHeaderClock.fontSize * (1 - 0.62 * fraction),
          );
          child = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (parts.before.isNotEmpty) Text(parts.before, style: small),
              Text(parts.hours, style: ink),
              Transform.translate(
                offset: Offset(
                  0,
                  -0.085 * ShadeHeaderClock.fontSize * fraction,
                ),
                child: Text(
                  parts.between,
                  style: ink.copyWith(
                    color: color.withValues(
                      alpha: color.a * (1 - 0.4 * fraction),
                    ),
                  ),
                ),
              ),
              _RollingFigures(
                parts.minutes,
                style: ink.copyWith(color: Color.lerp(color, accent, fraction)),
              ),
              if (parts.after.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(left: 1.2 * fraction),
                  child: Text(parts.after, style: small),
                ),
            ],
          );
        }
        return StatusCapCentred(
          extent: ShadeHeaderClock.fontSize,
          fontSize: ShadeHeaderClock.fontSize,
          child: child,
        );
      },
    );
  }
}

/// Figures that slide up and out of the way when they change.
class _RollingFigures extends StatelessWidget {
  const _RollingFigures(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Text(text, style: style);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final arriving = child.key == ValueKey(text);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: Offset(0, arriving ? 0.45 : -0.45),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: Text(text, key: ValueKey(text), style: style),
    );
  }
}

class _StatusDate extends ConsumerStatefulWidget {
  const _StatusDate({required this.color});

  final Color color;

  @override
  ConsumerState<_StatusDate> createState() => _StatusDateState();
}

class _StatusDateState extends ConsumerState<_StatusDate> {
  _ClockFormatKey? _cachedKey;
  String? _cachedDate;
  Widget? _frozen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cachedKey = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!ShadeLiveScope.of(context)) {
      return _frozen ?? const SizedBox.shrink();
    }
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final key = _clockFormatKey(context, now);
    if (_cachedKey != key || _cachedDate == null) {
      _cachedKey = key;
      _cachedDate = localizedLongDate(context, now);
    }
    return _frozen = Text(
      _cachedDate!,
      // As much as the gap to the page below allows.
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      maxLines: 1,
      style: ShellText.base.copyWith(
        color: widget.color,
        fontSize: ShadeHeaderClock.dateFontSize,
        height: 1,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class _StatusCluster extends LiveGatedConsumerWidget {
  const _StatusCluster({required this.color});

  final Color color;

  @override
  Widget buildLive(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PluginStatusMarks(color: color),
        StatusCluster(battery: ref.watch(batteryProvider), color: color),
      ],
    );
  }
}

Color _statusForegroundFor(ShellColorScheme colors, int? statusColorArgb) {
  if (statusColorArgb == null) {
    return colors.textPrimary;
  }

  final background = Color.alphaBlend(
    Color(statusColorArgb),
    colors.background,
  );
  return background.computeLuminance() > 0.52
      ? ShellMediaColors.darkness
      : ShellMediaColors.contrastLight;
}
