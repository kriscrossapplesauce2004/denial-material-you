import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show
        LongPressGestureRecognizer,
        PanGestureRecognizer,
        PointerDeviceKind,
        TapGestureRecognizer;
import 'package:material_ui/material_ui.dart'
    show CircularProgressIndicator, ColorScheme, IconData;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';

import '../../state/mobile_quick_tile_layout.dart';
import '../google/google_look.dart';
import '../google/google_motion.dart';
import '../liquid/water_reveal.dart';
import '../symbols.dart';
import 'quick_settings_pages.dart';
import 'shade_reference_geometry.dart';

/// Tiles inside a dialog share its glass and the grid of its header.
class QuickTileDialogGrid extends InheritedWidget {
  const QuickTileDialogGrid({
    required this.geometry,
    required super.child,
    super.key,
  });

  final QuickTileGridGeometry geometry;

  static QuickTileGridGeometry? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<QuickTileDialogGrid>()
      ?.geometry;

  @override
  bool updateShouldNotify(QuickTileDialogGrid oldWidget) =>
      geometry.column != oldWidget.geometry.column ||
      geometry.gutter != oldWidget.geometry.gutter ||
      geometry.capsule != oldWidget.geometry.capsule;
}

/// A single item placed in the mobile quick-settings grid.
class QuickSettingsGridItem {
  const QuickSettingsGridItem({
    required this.id,
    required this.span,
    required this.child,
    required this.icon,
    required this.label,
    this.resizable = true,
  });

  final String id;
  final QuickTileSpan span;
  final Widget child;

  /// What the edit page shows it as.
  final IconData icon;
  final String label;

  /// Whether the user can drag it to another size.
  final bool resizable;

  QuickSettingsGridItem sized(QuickTileSpan? size) =>
      size == null || !resizable || size == span
      ? this
      : QuickSettingsGridItem(
          id: id,
          span: size,
          icon: icon,
          label: label,
          child: child,
        );
}

/// Tells a [QuickTile] placed in the grid how much of it it has.
class QuickTileSpanScope extends InheritedWidget {
  const QuickTileSpanScope({
    required this.span,
    required super.child,
    super.key,
  });

  final QuickTileSpan span;

  static QuickTileSpanScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<QuickTileSpanScope>();

  @override
  bool updateShouldNotify(QuickTileSpanScope oldWidget) =>
      span != oldWidget.span;
}

/// The grid of quick-settings tiles. In [editing] mode a tap selects a tile,
/// its end handle resizes it, and a long press lifts it: dropped inside the
/// grid it takes that place, dropped below the grid it is removed.
class QuickSettingsTiles extends ConsumerStatefulWidget {
  const QuickSettingsTiles({
    super.key,
    required this.visibleTiles,
    this.editing = false,
    this.selected,
    this.onSelect,
    this.onReorder,
    this.onReorderEnd,
    this.onRemove,
    this.onResize,
    this.scrollController,
    this.expansionProgress,
    this.heightFactor = 1,
  });

  final List<QuickSettingsGridItem> visibleTiles;
  final bool editing;
  final String? selected;
  final ValueChanged<String?>? onSelect;
  final void Function(String id, int toIndex)? onReorder;
  final VoidCallback? onReorderEnd;
  final ValueChanged<String>? onRemove;
  final void Function(String id, QuickTileSpan span)? onResize;
  final ScrollController? scrollController;
  final Animation<double>? expansionProgress;

  /// Taller tiles keep the same text size and gaps between rows.
  final double heightFactor;

  @override
  ConsumerState<QuickSettingsTiles> createState() => _QuickSettingsTilesState();
}

class _QuickSettingsTilesState extends ConsumerState<QuickSettingsTiles>
    with TickerProviderStateMixin {
  static const Duration _dragHoldDuration = Duration(milliseconds: 280);
  static const double _autoScrollEdge = 64.0;
  static const double _autoScrollMaxSpeed = 480.0;

  /// How far below the grid's own rows a drop removes the tile.
  static const double _removeMargin = 36;

  /// The corners of the player.
  static const double _largeRadius = 28;

  final GlobalKey _gridKey = GlobalKey(debugLabel: 'quick-settings-tiles-grid');
  late final Ticker _autoScrollTicker = createTicker(_onAutoScrollTick);
  Duration _lastAutoScrollElapsed = Duration.zero;
  double _autoScrollVelocity = 0;

  String? _dragId;
  // The lifted tile overlaps the grid until its drop animation finishes.
  // Its glass must sample the tiles below it, outside their shared frost.
  final _liftedBackdrop = BackdropKey();
  String? _liftedId;
  QuickTileSpan _dragSpan = QuickTileSpan.square;
  Size _dragSize = Size.zero;
  Offset _dragGrabOffset = Offset.zero;
  Offset _dragPointerLocal = Offset.zero;
  Offset _dragGlobalPosition = Offset.zero;

  QuickTileGridGeometry? _geometry;
  List<QuickTileGridEntry> _entries = const <QuickTileGridEntry>[];
  List<PlacedQuickTile> _placed = const <PlacedQuickTile>[];
  bool _dropRemoves = false;
  Offset _resizeTravel = Offset.zero;

  @override
  void didUpdateWidget(covariant QuickSettingsTiles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.editing && !widget.editing) {
      _liftedId = null;
      _endDrag(notify: false);
    }
  }

  @override
  void dispose() {
    _autoScrollTicker.dispose();
    super.dispose();
  }

  void _endDrag({bool notify = true}) {
    _stopAutoScroll();
    final dragged = _dragId;
    if (dragged == null) return;
    final remove = _dropRemoves;
    _dropRemoves = false;
    if (notify && mounted) {
      setState(() => _dragId = null);
      if (remove) widget.onRemove?.call(dragged);
      widget.onReorderEnd?.call();
    } else {
      _dragId = null;
    }
  }

  void _stopAutoScroll() {
    _autoScrollVelocity = 0;
    _lastAutoScrollElapsed = Duration.zero;
    if (_autoScrollTicker.isActive) {
      _autoScrollTicker.stop();
    }
  }

  void _handleTap(TapUpDetails details) {
    for (final tile in _placed) {
      if (tile.box.contains(
        details.localPosition.dx,
        details.localPosition.dy,
      )) {
        widget.onSelect?.call(widget.selected == tile.id ? null : tile.id);
        return;
      }
    }
    widget.onSelect?.call(null);
  }

  void _handleResizeDrag(DragUpdateDetails details, PlacedQuickTile tile) {
    final geometry = _geometry;
    if (geometry == null) return;
    // The grid runs left to right in every language.
    _resizeTravel += details.delta;
    final across = _resizeTravel.dx / geometry.pitch;
    const enough = 0.4;
    final next = switch (tile.span) {
      QuickTileSpan.wide when across < -enough => QuickTileSpan.square,
      QuickTileSpan.square when across > enough => QuickTileSpan.wide,
      _ => null,
    };
    if (next != null) _resize(tile.id, next);
  }

  void _resize(String id, QuickTileSpan span) {
    _resizeTravel = Offset.zero;
    ref.read(hapticsServiceProvider).tick();
    widget.onResize?.call(id, span);
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    if (!widget.editing) return;
    final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(details.globalPosition);
    for (final tile in _placed) {
      if (tile.box.contains(local.dx, local.dy)) {
        ref.read(hapticsServiceProvider).heavyClick();
        widget.onSelect?.call(null);
        setState(() {
          _dragId = tile.id;
          _dragSpan = tile.span;
          _dragSize = Size(tile.box.width, tile.box.height);
          _dragGrabOffset = local - Offset(tile.box.left, tile.box.top);
          _dragPointerLocal = local;
          _dragGlobalPosition = details.globalPosition;
        });
        return;
      }
    }
  }

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (_dragId == null || !widget.editing) return;
    final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _dragGlobalPosition = details.globalPosition;
    _dragPointerLocal = box.globalToLocal(details.globalPosition);
    _updateDropTarget();
    _syncAutoScroll();
    setState(() {});
  }

  void _handleLongPressEnd(LongPressEndDetails _) => _endDrag();

  void _handleLongPressCancel() {
    _dropRemoves = false;
    _endDrag();
  }

  void _updateDropTarget() {
    final dragId = _dragId;
    final geometry = _geometry;
    if (dragId == null || geometry == null) return;
    final topLeft = _dragPointerLocal - _dragGrabOffset;
    final centerX = topLeft.dx + _dragSize.width / 2;
    final centerY = topLeft.dy + _dragSize.height / 2;
    final target = findQuickTileDropTarget(
      dragId: dragId,
      dragSpan: _dragSpan,
      centerX: centerX,
      centerY: centerY,
      visibleEntries: _entries,
      hiddenEntries: const <QuickTileGridEntry>[],
      geometry: geometry,
      dividerHeight: _removeMargin * 2,
    );
    if (_dropRemoves == target.visible) {
      _dropRemoves = !target.visible;
      ref.read(hapticsServiceProvider).tick();
    }
    if (target.visible) widget.onReorder?.call(dragId, target.index);
  }

  void _syncAutoScroll() {
    final controller = widget.scrollController;
    if (_dragId == null || controller == null || !controller.hasClients) {
      _stopAutoScroll();
      return;
    }
    final scrollable = Scrollable.maybeOf(context);
    final viewportBox = scrollable?.context.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) {
      _stopAutoScroll();
      return;
    }
    final local = viewportBox.globalToLocal(_dragGlobalPosition);
    final height = viewportBox.size.height;
    double velocity = 0;
    if (local.dy < _autoScrollEdge &&
        controller.offset > controller.position.minScrollExtent) {
      final factor = (1 - local.dy / _autoScrollEdge).clamp(0.0, 1.0);
      velocity = -_autoScrollMaxSpeed * factor;
    } else if (local.dy > height - _autoScrollEdge &&
        controller.offset < controller.position.maxScrollExtent) {
      final factor = (1 - (height - local.dy) / _autoScrollEdge).clamp(
        0.0,
        1.0,
      );
      velocity = _autoScrollMaxSpeed * factor;
    }
    _autoScrollVelocity = velocity;
    if (velocity == 0) {
      _stopAutoScroll();
    } else if (!_autoScrollTicker.isActive) {
      _lastAutoScrollElapsed = Duration.zero;
      _autoScrollTicker.start();
    }
  }

  void _onAutoScrollTick(Duration elapsed) {
    final controller = widget.scrollController;
    if (_dragId == null ||
        _autoScrollVelocity == 0 ||
        controller == null ||
        !controller.hasClients) {
      _stopAutoScroll();
      return;
    }
    final dt = _lastAutoScrollElapsed == Duration.zero
        ? 0.0
        : (elapsed - _lastAutoScrollElapsed).inMicroseconds / 1e6;
    _lastAutoScrollElapsed = elapsed;
    if (dt <= 0) return;
    final position = controller.position;
    final next = (controller.offset + _autoScrollVelocity * dt).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next == controller.offset) {
      _stopAutoScroll();
      return;
    }
    controller.jumpTo(next);
    final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      _dragPointerLocal = box.globalToLocal(_dragGlobalPosition);
      _updateDropTarget();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final animDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.cardSettle;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Water runs down the grid with the shade: each row starts filling
        // a little after the one above, and within a row left to right.
        // Closing, the lowest rows drain first, all of it before the
        // shade's blur fades.
        // On a sheet the tiles come down whole with it instead, and their
        // liquid arrives as each one comes into view.
        Widget reveal(Widget child, {required (int, int) cell}) {
          final progress = widget.expansionProgress;
          if (progress == null) return child;
          final (row, column) = cell;
          return liquidPanelReveal(
            context,
            progress: progress,
            start: 0.33 + 0.05 * row + 0.01 * column,
            child: child,
          );
        }

        final width = constraints.maxWidth;
        final geometry = QuickSettingsGridMetrics.forWidth(
          width,
          widget.heightFactor,
          pageRows: QuickSettingsGridMetrics.pageRowsFor(widget.heightFactor),
        );

        final itemById = <String, QuickSettingsGridItem>{
          for (final item in widget.visibleTiles) item.id: item,
        };
        final visibleEntries = [
          for (final item in widget.visibleTiles)
            QuickTileGridEntry(id: item.id, span: item.span),
        ];
        final visiblePacked = packQuickTileGrid(visibleEntries, geometry);

        if (!widget.editing) {
          _geometry = null;
          _placed = const [];
          if (visiblePacked.tiles.isEmpty) {
            return const SizedBox.shrink();
          }
          final pages = visiblePacked.pages(geometry);
          Widget pageOf(BuildContext context, int page) => SizedBox(
            height: pages[page].totalHeight,
            child: Stack(
              children: [
                for (final placed in pages[page].tiles)
                  Positioned(
                    key: ValueKey('qs-tile-${placed.id}'),
                    left: placed.box.left,
                    top: placed.box.top,
                    width: placed.box.width,
                    height: placed.box.height,
                    child: reveal(
                      QuickTileSpanScope(
                        span: placed.span,
                        child: itemById[placed.id]!.child,
                      ),
                      cell: (placed.row, placed.column),
                    ),
                  ),
              ],
            ),
          );
          if (pages.length == 1) return pageOf(context, 0);
          return QuickSettingsPages(
            count: pages.length,
            height: pages.map((page) => page.totalHeight).reduce(math.max),
            gap: geometry.gutter * 2,
            expansionProgress: widget.expansionProgress,
            pageBuilder: pageOf,
          );
        }

        _geometry = geometry;
        _entries = visibleEntries;
        _placed = visiblePacked.tiles;
        final totalHeight = math.max(
          geometry.capsule,
          visiblePacked.totalHeight,
        );
        final scheme = GoogleLook.of(context);

        final gridBackdrop = BackdropGroup.of(context)?.backdropKey;
        if (_dragId != null || animDuration == Duration.zero) {
          _liftedId = _dragId;
        }
        final lifted = _placed
            .where((tile) => tile.id == _liftedId)
            .firstOrNull;
        final ordered = [
          for (final tile in _placed)
            if (tile.id != _liftedId) tile,
          ?lifted,
        ];

        return RawGestureDetector(
          key: _gridKey,
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(
                    duration: _dragHoldDuration,
                    debugOwner: this,
                  ),
                  (recognizer) {
                    recognizer
                      ..onLongPressStart = _handleLongPressStart
                      ..onLongPressMoveUpdate = _handleLongPressMoveUpdate
                      ..onLongPressEnd = _handleLongPressEnd
                      ..onLongPressCancel = _handleLongPressCancel;
                  },
                ),
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(debugOwner: this),
                  (recognizer) => recognizer.onTapUp = _handleTap,
                ),
          },
          child: SizedBox(
            height: totalHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Where one page ends and the next begins.
                for (
                  var row = geometry.pageRows!;
                  row * geometry.row < totalHeight;
                  row += geometry.pageRows!
                )
                  Positioned(
                    key: ValueKey('qs-page-break-$row'),
                    left: 4,
                    right: 4,
                    top: row * geometry.row - geometry.gutter / 2 - 1,
                    height: 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                if (lifted case final slot?
                    when _dragId != null && !_dropRemoves)
                  AnimatedPositioned(
                    key: const ValueKey('qs-edit-placeholder'),
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    left: slot.box.left,
                    top: slot.box.top,
                    width: slot.box.width,
                    height: slot.box.height,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(_outline(slot)),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final placed in ordered)
                  AnimatedPositioned(
                    key: ValueKey('qs-tile-${placed.id}'),
                    duration: placed.id == _dragId
                        ? Duration.zero
                        : animDuration,
                    curve: Curves.easeOutCubic,
                    left: placed.id == _dragId
                        ? _dragPointerLocal.dx - _dragGrabOffset.dx
                        : placed.box.left,
                    top: placed.id == _dragId
                        ? _dragPointerLocal.dy - _dragGrabOffset.dy
                        : placed.box.top,
                    width: placed.id == _dragId
                        ? _dragSize.width
                        : placed.box.width,
                    height: placed.id == _dragId
                        ? _dragSize.height
                        : placed.box.height,
                    child: _tile(
                      placed,
                      itemById[placed.id]!,
                      animDuration,
                      gridBackdrop,
                      scheme,
                    ),
                  ),
                for (final placed in _placed)
                  if (placed.id == widget.selected &&
                      _dragId == null &&
                      itemById[placed.id]!.resizable)
                    AnimatedPositioned(
                      key: const ValueKey('qs-edit-handle'),
                      duration: animDuration,
                      curve: Curves.easeOutCubic,
                      left: placed.box.right - 20,
                      top: placed.box.top,
                      width: 40,
                      height: placed.box.height,
                      child: _resizeHandle(placed, scheme),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tile(
    PlacedQuickTile placed,
    QuickSettingsGridItem item,
    Duration duration,
    BackdropKey? gridBackdrop,
    ColorScheme scheme,
  ) {
    final dragged = placed.id == _dragId;
    final selected = placed.id == widget.selected && _dragId == null;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: item.label,
      onTap: () => widget.onSelect?.call(selected ? null : placed.id),
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: AnimatedScale(
            scale: dragged ? 1.05 : 1.0,
            duration: duration,
            curve: Curves.easeOutCubic,
            onEnd: () {
              if (_dragId == null && placed.id == _liftedId) {
                setState(() => _liftedId = null);
              }
            },
            child: AnimatedOpacity(
              opacity: dragged && _dropRemoves ? 0.45 : 1.0,
              duration: duration,
              child: AnimatedContainer(
                duration: duration,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_outline(placed)),
                  border: Border.all(
                    color: selected
                        ? scheme.primary
                        : scheme.primary.withValues(alpha: 0),
                    width: 2.5,
                  ),
                ),
                child: BackdropGroup(
                  backdropKey: placed.id == _liftedId
                      ? _liftedBackdrop
                      : gridBackdrop,
                  child: QuickTileSpanScope(
                    span: placed.span,
                    child: QuickTileEditScope(child: item.child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double _outline(PlacedQuickTile tile) =>
      tile.span.rows > 1 ? _largeRadius : tile.box.height / 2;

  Widget _resizeHandle(PlacedQuickTile placed, ColorScheme scheme) {
    final next = placed.span == QuickTileSpan.square
        ? QuickTileSpan.wide
        : QuickTileSpan.square;
    return Semantics(
      button: true,
      label: 'Resize tile',
      onTap: () => _resize(placed.id, next),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (tap) => tap.onTap = () => _resize(placed.id, next),
              ),
          _ResizeRecognizer:
              GestureRecognizerFactoryWithHandlers<_ResizeRecognizer>(
                _ResizeRecognizer.new,
                (drag) => drag
                  ..onStart = ((_) => _resizeTravel = Offset.zero)
                  ..onUpdate = (details) => _handleResizeDrag(details, placed),
              ),
        },
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(5),
            ),
            child: const SizedBox(width: 10, height: 24),
          ),
        ),
      ),
    );
  }
}

/// Takes a drag before the page under it can scroll.
class _ResizeRecognizer extends PanGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved.abs() > 6;
}

/// Tiles on the edit page show as they are while off, whatever their state.
class QuickTileEditScope extends InheritedWidget {
  const QuickTileEditScope({required super.child, super.key});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<QuickTileEditScope>() != null;

  @override
  bool updateShouldNotify(QuickTileEditScope oldWidget) => false;
}

/// A single quick-settings tile, solid as on a Pixel or a Googlebook.
///
/// Of one cell, it is a switch. Of two, its icon switches and its name opens
/// [onDetails]. It has no larger size: two by two is for players and the like,
/// which are widgets of their own.
class QuickTile extends StatefulWidget {
  const QuickTile({
    super.key,
    required this.icon,
    required this.title,
    required this.active,
    required this.onTap,
    this.onLongPress,
    this.subtitle,
    this.wide = false,
    this.enabled = true,
    this.busy = false,
    this.onDetails,
    this.detailsExpanded,
    this.isAction = false,
    this.semanticLabel,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool wide;
  final bool enabled;
  final bool busy;
  final VoidCallback? onDetails;
  final bool? detailsExpanded;
  final bool isAction;
  final String? semanticLabel;

  @override
  State<QuickTile> createState() => _QuickTileState();
}

class _QuickTileState extends State<QuickTile> {
  bool _focused = false;
  bool _pressed = false;

  void _press(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final span = QuickTileSpanScope.maybeOf(context)?.span;
    final wide = span == null
        ? widget.wide
        : span.columns >= QuickTileSpan.wide.columns;
    // On a wide tile that opens a list, the icon switches and the name opens.
    final split =
        wide && widget.onDetails != null && widget.detailsExpanded == null;
    if (split) return _buildSplit(context);
    return Semantics(
      button: true,
      explicitChildNodes: widget.onDetails != null && wide,
      enabled: widget.enabled || widget.onLongPress != null,
      toggled: widget.isAction ? null : widget.active,
      label:
          widget.semanticLabel ??
          (widget.subtitle == null
              ? widget.title
              : context.l10n.commonTitleAndSubtitle(
                  widget.title,
                  widget.subtitle!,
                )),
      child: FocusableActionDetector(
        enabled: widget.enabled,
        mouseCursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (widget.enabled) {
                widget.onTap();
              }
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.enabled ? (_) => _press(true) : null,
          onTapUp: widget.enabled ? (_) => _press(false) : null,
          onTapCancel: widget.enabled ? () => _press(false) : null,
          onTap: widget.enabled ? widget.onTap : null,
          // A locked SIM or a busy radio can still open its Settings page.
          onLongPress: widget.onLongPress,
          onSecondaryTap: widget.onLongPress,
          child: RepaintBoundary(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final height = constraints.maxHeight;
                return wide ? _buildWide(height) : _buildSmall(height);
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Two buttons on one tile: the icon switches, the rest opens the list.
  Widget _buildSplit(BuildContext context) => RepaintBoundary(
    child: LayoutBuilder(
      builder: (context, constraints) => _wideSurface(
        constraints.maxHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              label: context.l10n.quickSettingsOpenDetails(widget.title),
              value: widget.subtitle,
              child: _focusable(
                enabled: true,
                onInvoke: widget.onDetails!,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => _press(true),
                  onTapUp: (_) => _press(false),
                  onTapCancel: () => _press(false),
                  onTap: widget.onDetails,
                  onLongPress: widget.onLongPress,
                  onSecondaryTap: widget.onLongPress,
                  child: ExcludeSemantics(
                    child: _wideContent(constraints.maxHeight),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: constraints.maxHeight,
              child: Semantics(
                button: true,
                enabled: widget.enabled,
                toggled: widget.active,
                label: widget.title,
                child: _focusable(
                  enabled: widget.enabled,
                  onInvoke: widget.onTap,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.enabled ? widget.onTap : null,
                    onLongPress: widget.onLongPress,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _focusable({
    required bool enabled,
    required VoidCallback onInvoke,
    required Widget child,
  }) => FocusableActionDetector(
    enabled: enabled,
    mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    shortcuts: const <ShortcutActivator, Intent>{
      SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
    },
    actions: <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          onInvoke();
          return null;
        },
      ),
    },
    child: child,
  );

  /// Tiles that are off sit darker than their panel. A row of a page lies on
  /// the page itself.
  Color _resting(BuildContext context, ColorScheme scheme) =>
      QuickTileDialogGrid.maybeOf(context) != null
      ? scheme.surfaceContainerHighest.withValues(alpha: 0)
      : widget.enabled || QuickTileEditScope.of(context)
      ? scheme.surfaceContainerHighest
      : scheme.surfaceContainerHighest.withValues(
          alpha: scheme.surfaceContainerHighest.a * _unavailable,
        );

  /// What Android leaves of a tile that can't be used.
  static const _unavailable = 0.38;

  /// The circle behind the icon of a wide tile that is off, in Android's
  /// tints. It marks a switch, so a tile without a page of its own has none.
  Color _offChip(ColorScheme scheme) {
    if (widget.onDetails == null) return scheme.primary.withValues(alpha: 0);
    final fade = widget.enabled || QuickTileEditScope.of(context)
        ? 1.0
        : _unavailable;
    return scheme.brightness == Brightness.dark
        ? scheme.onSurface.withValues(alpha: 0.10 * fade)
        : scheme.primary.withValues(alpha: 0.15 * fade);
  }

  /// A tile that is on squares off, as AOSP's 24 on 72 does.
  static double _activeRadius(double height) => height / 3;

  Widget _icon(Color color, double size) => widget.busy
      ? SizedBox.square(
          dimension: size * 0.8,
          child: CircularProgressIndicator(
            strokeWidth: size / 11,
            color: color,
          ),
        )
      : Icon(
          Symbols.when(
            widget.icon,
            on: widget.active && !QuickTileEditScope.of(context),
          ),
          color: color,
          size: size,
        );

  Widget _buildWide(double height) =>
      _wideSurface(height, child: _wideContent(height));

  /// A wide tile keeps its body and lights the icon, as on Android. A row of
  /// a page shows it in its text and a check.
  Widget _wideSurface(double height, {required Widget child}) {
    final scheme = GoogleLook.of(context);
    final active = widget.active && !QuickTileEditScope.of(context);
    return _surface(
      color: _resting(context, scheme),
      radius: active ? _activeRadius(height) : height / 2,
      child: child,
    );
  }

  bool get _onPage => QuickTileDialogGrid.maybeOf(context) != null;

  Widget _wideContent(double height) {
    final scheme = GoogleLook.of(context);
    final visualScale = ShadeReferenceGeometry.tileIconScaleOf(context);
    final editing = QuickTileEditScope.of(context);
    final active = widget.active && !editing;
    final lit = active && !_onPage;
    final alpha = widget.enabled || editing ? 1.0 : _unavailable;
    final foreground = (active && _onPage ? scheme.primary : scheme.onSurface)
        .withValues(alpha: alpha);
    final secondary = (_onPage ? scheme.onSurfaceVariant : scheme.onSurface)
        .withValues(alpha: alpha);
    const inset = 7.0;
    final chip = height - inset * 2;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(_onPage ? 10 : inset, 0, 10, 0),
      child: Row(
        children: [
          if (_onPage)
            SizedBox(
              width: 24,
              child: Center(child: _icon(foreground, 22 * visualScale)),
            )
          else
            GoogleSurface(
              width: chip,
              height: chip,
              color: lit ? scheme.primary : _offChip(scheme),
              // AOSP's 16 on 56.
              radius: lit ? chip * 2 / 7 : chip / 2,
              child: Center(
                child: _icon(
                  lit ? scheme.onPrimary : foreground,
                  22 * visualScale,
                ),
              ),
            ),
          SizedBox(width: _onPage ? 18 : 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                QuickTileLabel(
                  widget.title,
                  maxLines: widget.subtitle == null || editing ? 2 : 1,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 15,
                    height: 1.15,
                    fontWeight: FontWeight.w500,
                    // A longer name narrows before it is cut.
                    fontVariations: [
                      ...GoogleLook.rounded,
                      if (widget.title.length > 11)
                        const FontVariation('wdth', 86),
                    ],
                    decoration: TextDecoration.none,
                  ),
                ),
                if (widget.subtitle != null && !editing) ...[
                  const SizedBox(height: 2),
                  QuickTileLabel(
                    widget.subtitle!,
                    maxLines: 1,
                    style: TextStyle(
                      color: secondary,
                      fontSize: 13,
                      height: 1.1,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (widget.onDetails != null && widget.detailsExpanded != null)
            _TileDetailsButton(
              label: context.l10n.quickSettingsOpenDetails(widget.title),
              foreground: secondary,
              expanded: widget.detailsExpanded,
              onPressed: widget.onDetails!,
            )
          else if (active && _onPage)
            Icon(Symbols.check, size: 22, color: foreground),
        ],
      ),
    );
  }

  /// A stadium while off; on, it fills with the accent and squares off.
  Widget _buildSmall(double height) {
    final scheme = GoogleLook.of(context);
    final visualScale = ShadeReferenceGeometry.tileIconScaleOf(context);
    final editing = QuickTileEditScope.of(context);
    final active = widget.active && !editing;
    return _surface(
      color: active ? scheme.primary : _resting(context, scheme),
      radius: active ? _activeRadius(height) : height / 2,
      child: Center(
        child: _icon(
          active
              ? scheme.onPrimary
              : scheme.onSurface.withValues(
                  alpha: widget.enabled || editing ? 1 : _unavailable,
                ),
          22 * visualScale,
        ),
      ),
    );
  }

  Widget _surface({
    required Color color,
    required double radius,
    required Widget child,
  }) {
    final scheme = GoogleLook.of(context);
    return GoogleSurface(
      // Held, a tile only lights up: Googlebook's keep their size.
      color: _pressed
          ? Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.1), color)
          : color,
      radius: radius,
      outline: !_focused
          ? null
          : color == scheme.primary
          ? scheme.onSurface
          : scheme.primary,
      child: child,
    );
  }
}

class _TileDetailsButton extends StatefulWidget {
  const _TileDetailsButton({
    required this.expanded,
    required this.label,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final Color foreground;
  final VoidCallback onPressed;
  final bool? expanded;

  @override
  State<_TileDetailsButton> createState() => _TileDetailsButtonState();
}

class _TileDetailsButtonState extends State<_TileDetailsButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final accent = ShellTheme.of(context).accent;
    return Semantics(
      button: true,
      label: widget.label,
      expanded: widget.expanded,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _focused
                  ? context.shellTheme.cardColor(
                      context.shellColors.surfaceContainerHighest,
                    )
                  : const Color(0x00000000),
              borderRadius: context.shellTheme.borderRadius(10),
              border: _focused ? Border.all(color: accent) : null,
            ),
            child: SizedBox.square(
              dimension: widget.expanded == null ? 24 : 44,
              child: Icon(
                switch (widget.expanded) {
                  null => Symbols.chevronRight,
                  true => Symbols.expandLess,
                  false => Symbols.expandMore,
                },
                size: 17 * ShadeReferenceGeometry.tileIconScaleOf(context),
                color: widget.foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The panel's top row, as on a Googlebook: edit tiles and Settings at the
/// start, power at the end.
class QuickSettingsHeader extends StatelessWidget {
  const QuickSettingsHeader({
    super.key,
    required this.onEdit,
    required this.onOpenSettings,
    required this.onOpenPower,
  });

  final VoidCallback onEdit;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenPower;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        QuickSettingsIconButton(
          label: 'Edit tiles',
          icon: Symbols.dashboardCustomize,
          glyph: _EditTilesPainter.new,
          onPressed: onEdit,
        ),
        QuickSettingsIconButton(
          label: l10n.settingsShortcutActionOpenSettings,
          icon: Symbols.settings,
          onPressed: onOpenSettings,
        ),
        const Spacer(),
        QuickSettingsIconButton(
          label: l10n.desktopOpenPowerControls,
          icon: Symbols.powerSettingsNew,
          trailing: Symbols.expandMore,
          onPressed: onOpenPower,
        ),
      ],
    );
  }
}

/// A bare or, with a [fill], round icon button of the quick settings panel.
class QuickSettingsIconButton extends StatefulWidget {
  const QuickSettingsIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.trailing,
    this.glyph,
    this.fill,
    this.color,
    this.toggled,
    this.extent = 48,
    this.iconSize = 22,
  });

  final String label;
  final IconData icon;
  final IconData? trailing;

  /// Paints a mark the icon font lacks in place of [icon].
  final CustomPainter Function(Color color)? glyph;
  final Color? fill;
  final Color? color;
  final bool? toggled;
  final double extent;
  final double iconSize;
  final VoidCallback onPressed;

  @override
  State<QuickSettingsIconButton> createState() =>
      _QuickSettingsIconButtonState();
}

class _QuickSettingsIconButtonState extends State<QuickSettingsIconButton> {
  bool _focused = false;
  bool _pressed = false;

  void _press(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final color = widget.color ?? scheme.onSurface;
    final scale = ShadeReferenceGeometry.inverseScaleOf(context);
    final rest = widget.fill ?? scheme.onSurface.withValues(alpha: 0);
    return Semantics(
      button: true,
      toggled: widget.toggled,
      label: widget.label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : Motion.pill,
            height: widget.extent,
            constraints: BoxConstraints(minWidth: widget.extent),
            padding: widget.trailing == null
                ? null
                : const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _pressed
                  ? Color.alphaBlend(
                      scheme.onSurface.withValues(alpha: 0.12),
                      rest,
                    )
                  : rest,
              borderRadius: BorderRadius.circular(widget.extent / 2),
              border: _focused
                  ? Border.all(color: scheme.primary, width: 2)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.glyph case final glyph?)
                  SizedBox(
                    width: 23 * scale,
                    height: 20 * scale,
                    child: FittedBox(
                      child: CustomPaint(
                        size: const Size(23, 20),
                        painter: glyph(color),
                      ),
                    ),
                  )
                else
                  Icon(
                    widget.icon,
                    color: color,
                    size: widget.iconSize * scale,
                  ),
                if (widget.trailing case final trailing?) ...[
                  const SizedBox(width: 4),
                  Icon(trailing, color: color, size: 20 * scale),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three tiles and a pencil: Material's icon font has no such glyph.
class _EditTilesPainter extends CustomPainter {
  const _EditTilesPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    const corner = Radius.circular(1.2);
    for (final tile in const [
      Rect.fromLTRB(0, 0, 7.8, 8),
      Rect.fromLTRB(9.9, 0, 22, 8),
      Rect.fromLTRB(0, 10, 11.1, 17.6),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(tile, corner), fill);
    }
    // The pencil, with a notch where its end cap meets the shaft.
    final pencil = Path()
      ..moveTo(13.2, 17)
      ..lineTo(19.6, 10.6)
      ..quadraticBezierTo(20.6, 9.7, 21.6, 10.6)
      ..lineTo(22.4, 11.4)
      ..quadraticBezierTo(23.3, 12.4, 22.4, 13.4)
      ..lineTo(16, 19.8)
      ..lineTo(13.2, 19.8)
      ..close();
    final notch = Path()
      ..addOval(Rect.fromCircle(center: const Offset(20.3, 12.7), radius: 0.9));
    canvas.drawPath(
      Path.combine(PathOperation.difference, pencil, notch),
      fill,
    );
  }

  @override
  bool shouldRepaint(_EditTilesPainter oldDelegate) =>
      oldDelegate.color != color;
}

IconData quickSettingsProfileIcon(String profile) => switch (profile) {
  PowerProfile.powerSave => Symbols.energySavingsLeaf,
  PowerProfile.performance => Symbols.speed,
  _ => Symbols.balance,
};

String quickSettingsProfileLabel(String profile, AppLocalizations l10n) =>
    switch (profile) {
      PowerProfile.powerSave => l10n.quickSettingsBatterySaver,
      PowerProfile.performance => l10n.quickSettingsHighPerformance,
      _ => l10n.quickSettingsBalanced,
    };

/// A tile's text. What does not fit is set smaller before it is cut: tiles
/// keep their size when the user's text grows.
class QuickTileLabel extends StatelessWidget {
  const QuickTileLabel(
    this.text, {
    required this.style,
    this.maxLines = 1,
    super.key,
  });

  final String text;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final full = MediaQuery.textScalerOf(context).scale(1);
      final floor = math.min(
        full,
        math.max(
          full * 0.7,
          ShadeReferenceGeometry.inverseScaleOf(context) * 0.85,
        ),
      );
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        maxLines: maxLines,
      );
      bool fits(double scale) {
        painter
          ..textScaler = TextScaler.linear(scale)
          ..layout(maxWidth: constraints.maxWidth);
        return !painter.didExceedMaxLines;
      }

      var scale = full;
      while (scale > floor && !fits(scale)) {
        scale = math.max(floor, scale - full * 0.05);
      }
      painter.dispose();
      return Text(
        text,
        textScaler: TextScaler.linear(scale),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    },
  );
}
