import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'shade_backdrop_scene.dart';

/// A normal, lazily laid-out list with expansion-aware vertical positions.
/// [progress] compresses vertical spacing without cropping the cards;
/// [entrance] invalidates the cached silhouettes while descendant rows run
/// their ColorOS alpha/scale/spacing reveal. Neither animation rebuilds or
/// resizes notification cards or scroll extent.
///
/// Rows that overlap while the stack compresses stack by direction: opening
/// from closed, each row lies over the ones below it; closing from open, the
/// last row lies on top, so the stack gathers upward under it. The order only
/// changes at rest, fully open or closed, where no rows overlap.
class NotificationShadeList extends SliverList {
  const NotificationShadeList({
    required super.delegate,
    required this.progress,
    required this.entrance,
    this.opaqueRows = false,
    this.onRowsMoved,
    this.reflow = kAlwaysCompleteAnimation,
    this.onReflow,
    super.key,
  });

  final Animation<double> progress;
  final Animation<double> entrance;

  /// The rows paint opaque material. Once [entrance] has revealed them they
  /// hide one another by paint order alone, without per-row clips.
  final bool opaqueRows;

  /// Called whenever rows may have moved without this list repainting them:
  /// after a layout, and for a descendant transform such as a dismissal.
  /// Retained glass slices in the rows follow through it.
  final VoidCallback? onRowsMoved;

  /// Moves rows from where they were to where a change of the list put them.
  /// [onReflow] starts it over; without that, rows jump there.
  final Animation<double> reflow;
  final VoidCallback? onReflow;

  /// Descendant paint transforms (for example a sideways dismissal) also move
  /// the silhouette, even when a retained row does not repaint this sliver.
  static void invalidateOcclusion(BuildContext context) {
    final list = context
        .findAncestorRenderObjectOfType<_RenderNotificationShadeList>();
    list?.markNeedsPaint();
    list?.onRowsMoved?.call();
  }

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderNotificationShadeList(
          progress,
          entrance,
          childManager: context as SliverMultiBoxAdaptorElement,
        )
        ..opaqueRows = opaqueRows
        ..onRowsMoved = onRowsMoved
        ..reflow = reflow
        ..onReflow = onReflow;

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderSliverList renderObject,
  ) {
    (renderObject as _RenderNotificationShadeList)
      ..progress = progress
      ..entrance = entrance
      ..opaqueRows = opaqueRows
      ..onRowsMoved = onRowsMoved
      ..reflow = reflow
      ..onReflow = onReflow;
  }
}

class _RenderNotificationShadeList extends RenderSliverList {
  _RenderNotificationShadeList(
    this._progress,
    this._entrance, {
    required super.childManager,
  });

  Animation<double> _progress;
  Animation<double> _entrance;
  VoidCallback? onRowsMoved;
  bool _opaqueRows = false;
  set opaqueRows(bool value) {
    if (value == _opaqueRows) return;
    _opaqueRows = value;
    markNeedsPaint();
  }

  Animation<double> _reflow = kAlwaysCompleteAnimation;
  set reflow(Animation<double> value) {
    if (identical(value, _reflow)) return;
    if (attached) _reflow.removeListener(_motionChanged);
    _reflow = value;
    if (attached) _reflow.addListener(_motionChanged);
  }

  VoidCallback? onReflow;

  /// Where each row was laid out last, how far from there it starts, and
  /// which rows were not there before.
  Map<RenderBox, double> _tops = {};
  Map<RenderBox, double> _shifts = {};
  Set<RenderBox> _fresh = {};
  double _laidOutScroll = 0;

  double _shiftOf(RenderBox child) =>
      (_shifts[child] ?? 0) * (1 - _reflow.value);

  /// Compares the rows' places with the last layout's. Scrolling builds and
  /// drops rows too, and moves none.
  void _follow() {
    final tops = <RenderBox, double>{
      for (var child = firstChild; child != null; child = childAfter(child))
        child: childScrollOffset(child) ?? 0,
    };
    final scrolled = constraints.scrollOffset != _laidOutScroll;
    _laidOutScroll = constraints.scrollOffset;
    final before = _tops;
    _tops = tops;
    if (onReflow == null || before.isEmpty || scrolled) {
      _shifts.removeWhere((child, _) => !tops.containsKey(child));
      _fresh.removeWhere((child) => !tops.containsKey(child));
      return;
    }
    final known = tops.keys.where(before.containsKey);
    if (tops.length == before.length &&
        known.length == tops.length &&
        known.every((child) => tops[child] == before[child])) {
      return;
    }
    final last = known.lastOrNull;
    var passedLast = last == null;
    final shifts = <RenderBox, double>{};
    final fresh = <RenderBox>{};
    double? runTop;
    var previous = 0.0;
    for (final MapEntry(key: child, value: top) in tops.entries) {
      if (before[child] case final old?) {
        previous = _shiftOf(child) + old - top;
        shifts[child] = previous;
        runTop = null;
      } else if (passedLast && previous > 0) {
        // It comes up from below the screen with those above it.
        shifts[child] = previous;
      } else {
        // New rows unfold from under the first of them.
        runTop ??= top;
        shifts[child] = runTop - top;
        fresh.add(child);
      }
      if (child == last) passedLast = true;
    }
    _shifts = shifts;
    _fresh = fresh;
    onReflow!();
  }

  final _fades = <RenderBox, LayerHandle<OpacityLayer>>{};
  final _surfaces = <_RenderNotificationShadeSurface>{};
  final _clips = <RenderBox, LayerHandle<ClipPathLayer>>{};
  List<_NotificationPaintRow>? _cachedRows;
  RenderShadeBackdropScene? _scene;
  double _restingOpen = 0;
  bool _lastOnTop = false;

  @override
  void markNeedsPaint() {
    _cachedRows = null;
    super.markNeedsPaint();
    if (_scene?.attached ?? false) _scene!.markNeedsPaint();
  }

  @override
  void performLayout() {
    super.performLayout();
    final live = <RenderBox>{};
    for (var child = firstChild; child != null; child = childAfter(child)) {
      live.add(child);
    }
    for (final child
        in _clips.keys.where((child) => !live.contains(child)).toList()) {
      _clips.remove(child)!.layer = null;
    }
    if (geometry?.scrollOffsetCorrection == null) _follow();
    _fades.removeWhere((child, fade) {
      if (live.contains(child)) return false;
      fade.layer = null;
      return true;
    });
    _cachedRows = null;
    onRowsMoved?.call();
  }

  @override
  bool paintsChild(RenderBox child) {
    if (!super.paintsChild(child) || !child.hasSize) return false;
    final y = super.childMainAxisPosition(child) + _shiftOf(child);
    return y < constraints.remainingPaintExtent && y + child.size.height > 0;
  }

  @override
  void dispose() {
    for (final clip in _clips.values) {
      clip.layer = null;
    }
    _clips.clear();
    for (final fade in _fades.values) {
      fade.layer = null;
    }
    _fades.clear();
    super.dispose();
  }

  set progress(Animation<double> value) {
    if (identical(value, _progress)) return;
    if (attached) _progress.removeListener(_motionChanged);
    _progress = value;
    if (attached) _progress.addListener(_motionChanged);
    _motionChanged();
  }

  set entrance(Animation<double> value) {
    if (identical(value, _entrance)) return;
    if (attached) _entrance.removeListener(_motionChanged);
    _entrance = value;
    if (attached) _entrance.addListener(_motionChanged);
    _motionChanged();
  }

  double get _open => _progress.value.clamp(0.0, 1.0);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? ancestor = parent;
    while (ancestor != null && ancestor is! RenderShadeBackdropScene) {
      ancestor = ancestor.parent;
    }
    _scene = ancestor as RenderShadeBackdropScene?;
    _restingOpen = _open;
    _progress.addListener(_motionChanged);
    _entrance.addListener(_motionChanged);
    _reflow.addListener(_motionChanged);
  }

  @override
  void detach() {
    _reflow.removeListener(_motionChanged);
    _progress.removeListener(_motionChanged);
    _entrance.removeListener(_motionChanged);
    _scene = null;
    super.detach();
  }

  void _motionChanged() {
    final open = _open;
    if (_restingOpen >= 1 && open < 1) {
      _lastOnTop = true;
    } else if (_restingOpen <= 0 && open > 0) {
      _lastOnTop = false;
    }
    _restingOpen = open;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  /// Rows unfold from the list's top, right under the clock, and never cross
  /// it; [MobileNotificationHistory] fades them out before they would pile up.
  double _mainAxisPosition(double baseY, double open) => baseY * open;

  @override
  double childMainAxisPosition(RenderBox child) {
    final open = _open;
    return _mainAxisPosition(
      super.childMainAxisPosition(child) + _shiftOf(child),
      open,
    );
  }

  @override
  double childCrossAxisPosition(RenderBox child) => 0;

  List<_NotificationPaintRow> _paintRows() {
    // This shell list always runs downward. Keep the standard sliver's layout,
    // scroll extent and visible-child selection; only its paint regions differ.
    assert(constraints.axisDirection == AxisDirection.down);
    assert(constraints.growthDirection == GrowthDirection.forward);
    if (_cachedRows != null) return _cachedRows!;
    final open = _open;
    final rows = <_NotificationPaintRow>[];
    final byChild = <RenderObject, _NotificationPaintRow>{};
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final baseY = super.childMainAxisPosition(child) + _shiftOf(child);
      if (baseY >= constraints.remainingPaintExtent ||
          baseY + child.size.height <= 0) {
        continue;
      }
      final row = _NotificationPaintRow(
        child,
        Offset(childCrossAxisPosition(child), _mainAxisPosition(baseY, open)),
      );
      rows.add(row);
      byChild[child] = row;
    }
    // Opaque rows need no silhouettes once fully revealed: each one covers
    // whatever it overlaps, and only scene occluders still cut them.
    final rowsOcclude =
        !_opaqueRows || _entrance.value < 1 || _reflow.value < 1;
    for (final surface
        in rowsOcclude
            ? _surfaces
            : const <_RenderNotificationShadeSurface>{}) {
      final row = byChild[surface._row];
      if (row == null || !surface.hasSize || surface.size.isEmpty) continue;
      row.silhouettes.add(
        surface.shape.transform(surface.getTransformTo(this).storage),
      );
    }
    // From the top of the stack down, each row subtracts only the silhouettes
    // above it that reach it, usually just its neighbor while the stack
    // compresses, so the boolean work stays linear in the row count. Non-zero
    // winding represents their union. A row that nothing reaches paints
    // without a clip.
    final covers = <(Path, Rect)>[
      for (final path in _scene?.occludersFor(this) ?? const <Path>[])
        (path, path.getBounds()),
    ];
    for (final row in _lastOnTop ? rows.reversed : rows) {
      final bounds = row.bounds;
      Path? covering;
      for (final (path, coverBounds) in covers) {
        if (!coverBounds.overlaps(bounds)) continue;
        (covering ??= Path()).addPath(path, Offset.zero);
      }
      if (covering != null) {
        row.visible = Path.combine(
          PathOperation.difference,
          Path()..addRect(bounds),
          covering,
        );
      }
      for (final silhouette in row.silhouettes) {
        covers.add((silhouette, silhouette.getBounds()));
      }
    }
    _cachedRows = rows;
    return rows;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_open <= 0) return;
    final rows = _paintRows();
    for (final row in _lastOnTop ? rows : rows.reversed) {
      final visible = row.visible;
      if (visible == null) {
        _paintRow(context, row, offset);
      } else if (!visible.getBounds().isEmpty) {
        final clip = _clips.putIfAbsent(
          row.child,
          () => LayerHandle<ClipPathLayer>(),
        );
        clip.layer = context.pushClipPath(
          needsCompositing,
          offset,
          row.bounds,
          visible,
          (context, offset) => _paintRow(context, row, offset),
          oldLayer: clip.layer,
        );
      }
    }
  }

  void _paintRow(
    PaintingContext context,
    _NotificationPaintRow row,
    Offset offset,
  ) {
    final shown = _fresh.contains(row.child)
        ? (_reflow.value * 1.6).clamp(0.0, 1.0)
        : 1.0;
    if (shown >= 1) {
      _fades.remove(row.child)?.layer = null;
      context.paintChild(row.child, offset + row.offset);
      return;
    }
    if (shown <= 0) return;
    final fade = _fades[row.child] ??= LayerHandle<OpacityLayer>();
    fade.layer = context.pushOpacity(
      offset,
      (shown * 255).round(),
      (context, offset) => context.paintChild(row.child, offset + row.offset),
      oldLayer: fade.layer,
    );
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    if (_open <= 0) return false;
    final point = Offset(crossAxisPosition, mainAxisPosition);
    final boxResult = BoxHitTestResult.wrap(result);
    final rows = _paintRows();
    for (final row in _lastOnTop ? rows.reversed : rows) {
      if (row.visible != null && !row.visible!.contains(point)) continue;
      if (hitTestBoxChild(
        boxResult,
        row.child,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      )) {
        return true;
      }
    }
    return false;
  }
}

class _NotificationPaintRow {
  _NotificationPaintRow(this.child, this.offset);

  final RenderBox child;
  final Offset offset;
  final silhouettes = <Path>[];
  Path? visible;
  Rect get bounds {
    var bounds = child.paintBounds.shift(offset);
    for (final silhouette in silhouettes) {
      bounds = bounds.expandToInclude(silhouette.getBounds());
    }
    return bounds;
  }
}

/// Marks the actual rounded card, excluding row gutters and external controls.
/// Its transform includes both the stack motion and a sideways dismissal.
class NotificationShadeSurface extends SingleChildRenderObjectWidget {
  const NotificationShadeSurface({
    required super.child,
    required this.borderRadius,
    super.key,
  });

  final BorderRadius borderRadius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNotificationShadeSurface(borderRadius);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderNotificationShadeSurface).radius = borderRadius;
  }
}

class _RenderNotificationShadeSurface extends RenderProxyBox {
  _RenderNotificationShadeSurface(this._radius);

  BorderRadius _radius;
  _RenderNotificationShadeList? _owner;
  RenderObject? _row;
  Path? _shape;
  Path get shape =>
      _shape ??= Path()..addRRect(radius.toRRect(Offset.zero & size));

  @override
  void performLayout() {
    super.performLayout();
    _shape = null;
    _owner?.markNeedsPaint();
  }

  BorderRadius get radius => _radius;
  set radius(BorderRadius value) {
    if (_radius == value) return;
    _radius = value;
    _shape = null;
    _owner?.markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? ancestor = parent;
    _row = this;
    while (ancestor != null && ancestor is! _RenderNotificationShadeList) {
      _row = ancestor;
      ancestor = ancestor.parent;
    }
    _owner = ancestor as _RenderNotificationShadeList?;
    _owner?._surfaces.add(this);
    _owner?.markNeedsPaint();
  }

  @override
  void detach() {
    final owner = _owner;
    owner?._surfaces.remove(this);
    if (owner?.attached ?? false) owner!.markNeedsPaint();
    _owner = null;
    _row = null;
    super.detach();
  }
}
