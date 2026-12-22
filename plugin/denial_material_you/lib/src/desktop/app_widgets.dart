import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/rendering.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bar/bar_math.dart' show barThicknessFor;
import '../bar/media_card.dart';
import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/menu.dart';
import '../widgets/symbols.dart';
import 'app_widget_picker.dart';
import 'app_widgets_model.dart';
import 'desktop_clock.dart';
import 'desktop_icons.dart';
import 'under_windows.dart';

export 'app_widgets_model.dart';

@immutable
final class AppWidgetsState {
  const AppWidgetsState({
    this.widgets = const [],
    this.editing = false,
    this.picking = false,
    this.full = false,
  });

  final List<AppWidgetPlacement> widgets;

  /// Widgets can be moved, resized and removed; clicks don't reach the apps.
  final bool editing;

  /// The list of widgets to add is open; only while [editing].
  final bool picking;

  /// The last widget picked found no room.
  final bool full;

  AppWidgetsState copyWith({
    List<AppWidgetPlacement>? widgets,
    bool? editing,
    bool? picking,
    bool? full,
  }) => AppWidgetsState(
    widgets: widgets ?? this.widgets,
    editing: editing ?? this.editing,
    picking: picking ?? this.picking,
    full: full ?? this.full,
  );
}

final appWidgetStoreProvider = Provider<AppWidgetStore?>((ref) {
  final file = AppWidgetStore.defaultFile();
  return file == null ? null : AppWidgetStore(file);
});

final appWidgetsProvider =
    NotifierProvider<AppWidgetsController, AppWidgetsState>(
      AppWidgetsController.new,
    );

class AppWidgetsController extends Notifier<AppWidgetsState> {
  AppWidgetStore? _store;
  var _saves = false;
  var _loaded = Completer<void>();

  Future<void> get loaded => _loaded.future;

  @override
  AppWidgetsState build() {
    final store = _store = ref.watch(appWidgetStoreProvider);
    _saves = false;
    final loaded = _loaded = Completer<void>();
    if (store == null) {
      loaded.complete();
    } else {
      unawaited(_load(store, loaded));
    }
    return const AppWidgetsState();
  }

  Future<void> _load(AppWidgetStore store, Completer<void> loaded) async {
    try {
      final saved = await store.read();
      if (!ref.mounted || !identical(store, _store)) return;
      _saves = saved != null;
      final placed = state.widgets;
      if (saved != null && saved.isNotEmpty) {
        state = state.copyWith(widgets: [...saved, ...placed]);
      }
      if (_saves && placed.isNotEmpty) _save();
    } finally {
      loaded.complete();
    }
  }

  void _save() {
    final store = _store;
    if (store == null || !_saves) return;
    unawaited(store.write(state.widgets).catchError((Object _) {}));
  }

  void edit({bool picking = false}) =>
      state = state.copyWith(editing: true, picking: picking, full: false);

  void showPicker(bool show) =>
      state = state.copyWith(picking: show && state.editing, full: false);

  void done() =>
      state = state.copyWith(editing: false, picking: false, full: false);

  /// Places [entry] in the first free spot, or returns null and says the
  /// desktop is full.
  AppWidgetPlacement? add(
    WidgetCatalogEntry entry, {
    required Size area,
    Iterable<Rect> taken = const [],
  }) {
    final rect = findAppWidgetSpot(appWidgetSize(entry, area), area, [
      for (final widget in state.widgets) fitAppWidget(widget.rect, area),
      ...taken,
    ]);
    if (rect == null) {
      state = state.copyWith(full: true);
      return null;
    }
    final placement = AppWidgetPlacement(
      instanceId: generateWidgetInstanceId(),
      providerId: entry.providerId,
      kind: entry.kind,
      rect: rect,
    );
    state = state.copyWith(widgets: [...state.widgets, placement], full: false);
    _save();
    return placement;
  }

  void place(String instanceId, Rect rect) {
    state = state.copyWith(
      full: false,
      widgets: [
        for (final widget in state.widgets)
          widget.instanceId == instanceId ? widget.at(rect) : widget,
      ],
    );
    _save();
  }

  void remove(String instanceId) {
    state = state.copyWith(
      full: false,
      widgets: [
        for (final widget in state.widgets)
          if (widget.instanceId != instanceId) widget,
      ],
    );
    _save();
    ref.read(denialBridgeProvider).removeWidget(instanceId);
  }
}

/// The size [entry] is first placed at: its own, on the grid and within what
/// it allows.
Size appWidgetSize(WidgetCatalogEntry entry, Size area) {
  double side(int size, int least, int most, double end, bool free) {
    final wanted = math.max(size, 1).toDouble();
    if (!free) return math.min(wanted, end);
    final high = math.min(most > 0 ? most.toDouble() : end, end);
    final grid = (wanted / appWidgetGrid).ceil() * appWidgetGrid;
    return grid.clamp(math.min(least.toDouble(), high), high);
  }

  return Size(
    side(
      entry.defaultWidth,
      entry.minWidth,
      entry.maxWidth,
      area.width,
      entry.resizableHorizontal,
    ),
    side(
      entry.defaultHeight,
      entry.minHeight,
      entry.maxHeight,
      area.height,
      entry.resizableVertical,
    ),
  );
}

/// Opens the widget editor from an action or the taskbar's menu. The desktop
/// that holds the widgets registers itself here.
abstract final class AppWidgetsLauncher {
  static VoidCallback? _open;

  static void open() => _open?.call();
}

/// Widgets of installed apps on the desktop: real ones, drawn by the apps and
/// placed through Denial's own widget host. They show behind the windows of
/// the main output.
base class MaterialYouAppWidgetsSurface implements ShellSurface {
  const MaterialYouAppWidgetsSurface();

  static const double inset = 28;

  @override
  String get id => 'denial_material_you.app_widgets';

  @override
  ShellSurfaceLayer get layer => ShellSurfaceLayer.desktop;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) {
    if (!environment.isMainOutput) return null;
    final area = environment.workArea.deflate(inset);
    if (area.isEmpty) return null;
    return ShellSurfacePlacement(
      bounds: area,
      visible: !environment.locked && !environment.wallpaperSelectorVisible,
      occupiesDesktop: true,
    );
  }

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) =>
      ShellServicesScope(
        services: surface.services,
        child: MaterialYouScope(
          child: WindowCover(
            environment: surface.environment,
            origin: surface.environment.workArea.deflate(inset).topLeft,
            child: AppWidgetsDesktop(
              environment: surface.environment,
              toggleDesktop: surface.services.toggleDesktop,
              services: surface.services,
            ),
          ),
        ),
      );
}

class AppWidgetsDesktop extends ConsumerStatefulWidget {
  const AppWidgetsDesktop({
    required this.environment,
    this.toggleDesktop,
    this.services,
    super.key,
  });

  final ShellSurfaceEnvironment environment;
  final VoidCallback? toggleDesktop;

  /// With these, apps and files are on the desktop too.
  final ShellServices? services;

  @override
  ConsumerState<AppWidgetsDesktop> createState() => _AppWidgetsDesktopState();
}

class _AppWidgetsDesktopState extends ConsumerState<AppWidgetsDesktop> {
  /// What the compositor was last told of each widget.
  final _sent =
      <
        String,
        ({int width, int height, int monitor, DenialWidgetState state})
      >{};
  final _asked = <String, int>{};
  final _resting = <String>{};
  final _tiles = <String, GlobalKey>{};
  late final HomeWidgetRegionsNotifier _regions;
  late final DenialBridge _bridge;
  late final ProviderContainer _container;
  HomeWidgetRegionsSnapshot? _published;
  Timer? _retry;
  static const _askAgain = Duration(seconds: 2);

  /// The editor hid the windows, and brings them back when it is done.
  var _revealed = false;
  var _synced = false;
  var _scheduled = false;

  /// A widget under the pointer, before it is let go.
  ({String id, Rect rect})? _held;

  @override
  void initState() {
    super.initState();
    _regions = ref.read(homeWidgetRegionsProvider.notifier);
    _bridge = ref.read(denialBridgeProvider);
    _container = ProviderScope.containerOf(context, listen: false);
    AppWidgetsLauncher._open = _openEditor;
  }

  @override
  void dispose() {
    if (AppWidgetsLauncher._open == _openEditor) {
      AppWidgetsLauncher._open = null;
    }
    _retry?.cancel();
    for (final MapEntry(:key, :value) in _sent.entries) {
      if (value.state == DenialWidgetState.live) {
        _bridge.setWidgetState(
          instanceId: key,
          state: DenialWidgetState.frozen,
          monitorId: value.monitor,
        );
      }
    }
    final published = _published;
    if (published != null) {
      final container = _container;
      final regions = _regions;
      scheduleMicrotask(() {
        // The phone's home may have published its own by now.
        try {
          if (identical(container.read(homeWidgetRegionsProvider), published)) {
            regions.clear();
          }
        } on StateError {
          // The shell is closing.
        }
      });
    }
    super.dispose();
  }

  void _openEditor() {
    final env = widget.environment;
    final controller = ref.read(appWidgetsProvider.notifier);
    if (ref.read(appWidgetsProvider).editing) {
      controller.done();
      return;
    }
    controller.edit(picking: true);
    // The desktop is behind the windows.
    if (!env.desktopVisible) {
      _revealed = true;
      widget.toggleDesktop?.call();
    }
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _sync();
    });
    // The retry timer comes when no frame is due.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get _shown {
    final env = widget.environment;
    return !env.locked &&
        !env.wallpaperSelectorVisible &&
        (!env.fullscreen || env.overview || env.desktopVisible);
  }

  void _sync() {
    final state = ref.read(appWidgetsProvider);
    final live =
        ref.read(denialWidgetsProvider).asData?.value ??
        const <String, DenialWidget>{};
    final monitor = widget.environment.output.monitorId;
    final shown = _shown;
    final wanted = shown ? DenialWidgetState.live : DenialWidgetState.frozen;
    final regions = <InputWidgetRegion>[];
    final surfaces = <int>{};
    final missing = <DenialWidgetInstanceSpec>[];

    for (final placement in state.widgets) {
      final id = placement.instanceId;
      final box = _tiles[id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final width = math.max(1, rect.width.round());
      final height = math.max(1, rect.height.round());
      final view = live[id];
      if (view == null) {
        missing.add(
          DenialWidgetInstanceSpec(
            instanceId: id,
            providerId: placement.providerId,
            kind: placement.kind,
            width: width,
            height: height,
            sizes: [DenialWidgetSize(width: width, height: height)],
            state: wanted,
            monitorId: monitor,
          ),
        );
        continue;
      }
      final sent = _sent[id];
      // One being resized gets its new size when it is let go.
      if (_held?.id != id &&
          (sent == null ||
              sent.width != width ||
              sent.height != height ||
              sent.monitor != monitor)) {
        _bridge.configureWidget(
          instanceId: id,
          width: width,
          height: height,
          monitorId: monitor,
        );
        _bridge.updateWidgetSizes(
          instanceId: id,
          sizes: [DenialWidgetSize(width: width, height: height)],
        );
      }
      if (sent?.state != wanted) {
        _bridge.setWidgetState(
          instanceId: id,
          state: wanted,
          monitorId: monitor,
        );
      }
      _sent[id] = _held?.id == id && sent != null
          ? (
              width: sent.width,
              height: sent.height,
              monitor: sent.monitor,
              state: wanted,
            )
          : (width: width, height: height, monitor: monitor, state: wanted);
      if (!shown || view.surfaceId <= 0) continue;
      if (view.hasVisualTexture) {
        surfaces.add(view.surfaceId);
        surfaces.addAll([
          for (final layer in view.surfaceLayers)
            if (layer.surfaceId > 0) layer.surfaceId,
        ]);
      }
      if (!state.editing && view.liveSurface && view.widgetId > 0) {
        regions.add(
          InputWidgetRegion(
            widgetId: view.widgetId,
            surfaceId: view.surfaceId,
            rect: rect,
            sourceRect: Rect.fromLTWH(
              0,
              0,
              view.surfaceWidth > 0 ? view.surfaceWidth : rect.width,
              view.surfaceHeight > 0 ? view.surfaceHeight : rect.height,
            ),
          ),
        );
      }
    }
    _sent.removeWhere((id, _) => !live.containsKey(id));
    _tiles.removeWhere(
      (id, _) => !state.widgets.any((w) => w.instanceId == id),
    );
    _create(missing);

    final current = ref.read(homeWidgetRegionsProvider);
    final others =
        !identical(current, _published) &&
        (current.interactiveRegions.isNotEmpty ||
            current.visibleSurfaceIds.isNotEmpty);
    // Beside the desktop, the phone's home publishes through here too.
    if (others) return;
    final next = HomeWidgetRegionsSnapshot(
      interactiveRegions: List.unmodifiable(regions),
      visibleSurfaceIds: List.unmodifiable(surfaces),
    );
    if (next.sameAs(current)) return;
    _regions.update(next);
    _published = next;
  }

  /// Hands [missing] to the compositor. It forgets the desktop's widgets
  /// whenever the phone's home sends its own list, so they are sent again
  /// when they go missing.
  void _create(List<DenialWidgetInstanceSpec> missing) {
    if (!ref.read(denialWidgetsProvider).hasValue) return;
    _asked.removeWhere((id, _) => !missing.any((s) => s.instanceId == id));
    final due = [
      for (final spec in missing)
        if (!_resting.contains(spec.instanceId) &&
            (_asked[spec.instanceId] ?? 0) < 5)
          spec,
    ];
    if (due.isEmpty) return;
    for (final DenialWidgetInstanceSpec(:instanceId) in due) {
      _asked[instanceId] = (_asked[instanceId] ?? 0) + 1;
      _resting.add(instanceId);
    }
    if (_synced) {
      due.forEach(_bridge.createWidgetInstance);
    } else {
      _synced = true;
      // Never authoritative: widgets on the phone's home aren't listed.
      _bridge.syncWidgetInstances(authoritative: false, instances: due);
    }
    _retry?.cancel();
    _retry = Timer(_askAgain, () {
      _resting.clear();
      _schedule();
    });
  }

  Iterable<Rect> get _taken => [
    // Material You's own clock keeps the top left while it is on.
    if (ref
        .read(materialYouPreferencesProvider)
        .activeWidgets
        .contains('glance'))
      Offset.zero & MaterialYouDesktopClockSurface.size,
  ];

  /// Where the media card is while it shows, so icons step aside for it.
  Rect? _mediaCard(ShellServices services) {
    final track = ref.watch(
      services.media.select((media) {
        final playback = media.value;
        return playback != null && playback.available
            ? mediaTrackDismissKey(playback)
            : null;
      }),
    );
    final environment = widget.environment;
    final layout = environment.settings.layout;
    if (track == null ||
        track == ref.watch(mediaCardHiddenProvider) ||
        layout.systemBarSide == PanelEdge.hidden ||
        !environment.outputSelected(layout.systemBarOutputNames)) {
      return null;
    }
    return computeMediaCardBounds(
      environment.output.logicalRect,
      barThicknessFor(layout.systemBarThickness),
    ).shift(
      -environment.workArea.deflate(MaterialYouAppWidgetsSurface.inset).topLeft,
    );
  }

  void _drop(AppWidgetPlacement placement, Rect rect, Size area) {
    final others = [
      for (final other in ref.read(appWidgetsProvider).widgets)
        if (other.instanceId != placement.instanceId)
          fitAppWidget(other.rect, area),
    ];
    setState(() => _held = null);
    // Let go over another widget, it goes back where it was.
    if (!others.any((other) => other.overlaps(rect))) {
      ref.read(appWidgetsProvider.notifier).place(placement.instanceId, rect);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appWidgetsProvider);
    ref.watch(denialWidgetsProvider);
    ref.watch(homeWidgetRegionsProvider);
    ref.listen(appWidgetsProvider.select((s) => s.editing), (_, editing) {
      if (editing || !_revealed) return;
      _revealed = false;
      if (widget.environment.desktopVisible) widget.toggleDesktop?.call();
    });
    _schedule();
    final services = widget.services;
    if (state.widgets.isEmpty && !state.editing && services == null) {
      return const SizedBox.shrink();
    }
    final clock = ref.watch(
      materialYouPreferencesProvider.select(
        (p) => p.activeWidgets.contains('glance'),
      ),
    );
    final catalog = ref.watch(widgetCatalogProvider).asData?.value.snapshot;
    final controller = ref.read(appWidgetsProvider.notifier);
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (services != null)
              Positioned.fill(
                child: DesktopIcons(
                  services: services,
                  monitorId: widget.environment.output.monitorId,
                  enabled: !state.editing,
                  onAddWidgets: () => controller.edit(picking: true),
                  menuArea: widget.environment.workArea,
                  taken: [
                    ?_mediaCard(services),
                    for (final placement in state.widgets)
                      fitAppWidget(placement.rect, area),
                    if (clock)
                      Offset.zero & MaterialYouDesktopClockSurface.size,
                  ],
                ),
              ),
            if (state.editing)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.done,
                ),
              ),
            for (final placement in state.widgets)
              Positioned.fromRect(
                key: ValueKey(placement.instanceId),
                rect: _held?.id == placement.instanceId
                    ? _held!.rect
                    : fitAppWidget(placement.rect, area),
                child: UnderWindows(
                  rect: state.editing
                      ? Rect.zero
                      : fitAppWidget(placement.rect, area),
                  child: _EditableAppWidget(
                    placement: placement,
                    rect: fitAppWidget(placement.rect, area),
                    area: area,
                    menuArea: widget.environment.workArea,
                    entry: catalog?.entryFor(
                      placement.providerId,
                      placement.kind,
                    ),
                    editing: state.editing,
                    onHold: (rect) => setState(
                      () => _held = (id: placement.instanceId, rect: rect),
                    ),
                    onDrop: (rect) => _drop(placement, rect, area),
                    onCancel: () => setState(() => _held = null),
                    child: AppWidgetTile(
                      key: _tiles.putIfAbsent(
                        placement.instanceId,
                        GlobalKey.new,
                      ),
                      placement: placement,
                    ),
                  ),
                ),
              ),
            if (state.editing)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Center(
                  child: AppWidgetEditBar(
                    picking: state.picking,
                    onAdd: () => controller.showPicker(!state.picking),
                    onDone: controller.done,
                  ),
                ),
              ),
            if (state.picking)
              PositionedDirectional(
                top: 0,
                bottom: 0,
                end: 0,
                width: math.min(AppWidgetPicker.width, area.width),
                child: AppWidgetPicker(
                  full: state.full,
                  onClose: () => controller.showPicker(false),
                  onAdd: (entry) =>
                      controller.add(entry, area: area, taken: _taken),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A widget with its menu and, while editing, what moves, resizes and
/// removes it.
class _EditableAppWidget extends ConsumerStatefulWidget {
  const _EditableAppWidget({
    required this.placement,
    required this.rect,
    required this.area,
    required this.menuArea,
    required this.entry,
    required this.editing,
    required this.onHold,
    required this.onDrop,
    required this.onCancel,
    required this.child,
  });

  final AppWidgetPlacement placement;
  final Rect rect;
  final Size area;
  final Rect menuArea;
  final WidgetCatalogEntry? entry;
  final bool editing;
  final ValueChanged<Rect> onHold;
  final ValueChanged<Rect> onDrop;
  final VoidCallback onCancel;
  final Widget child;

  @override
  ConsumerState<_EditableAppWidget> createState() => _EditableAppWidgetState();
}

class _EditableAppWidgetState extends ConsumerState<_EditableAppWidget> {
  Offset _from = Offset.zero;
  Rect? _now;

  AppWidgetLimits? get _limits {
    final entry = widget.entry;
    if (entry == null || !entry.resizable) return null;
    return (
      min: Size(entry.minWidth.toDouble(), entry.minHeight.toDouble()),
      max: Size(entry.maxWidth.toDouble(), entry.maxHeight.toDouble()),
      horizontal: entry.resizableHorizontal,
      vertical: entry.resizableVertical,
    );
  }

  void _start(DragStartDetails details) {
    _from = details.globalPosition;
    _now = widget.rect;
  }

  // Positions are the surface's own units; global ones differ when Denial
  // draws the shell larger on this output.
  Offset _travel(Offset global) {
    final box = context.findRenderObject()! as RenderBox;
    return box.globalToLocal(global) - box.globalToLocal(_from);
  }

  void _move(DragUpdateDetails details) {
    _now = widget.rect.shift(_travel(details.globalPosition));
    widget.onHold(fitAppWidget(_now!, widget.area));
  }

  void _resize(DragUpdateDetails details) {
    final limits = _limits;
    if (limits == null) return;
    _now = resizeAppWidget(
      widget.rect,
      widget.rect.bottomRight + _travel(details.globalPosition),
      widget.area,
      limits,
    );
    widget.onHold(_now!);
  }

  void _end({required bool moved}) {
    final now = _now;
    _now = null;
    if (now == null) return;
    widget.onDrop(moved ? snapAppWidget(now, widget.area) : now);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = MaterialYouScope.of(context).scheme;
    final controller = ref.read(appWidgetsProvider.notifier);
    final id = widget.placement.instanceId;
    final view = ref.watch(
      denialWidgetsProvider.select((widgets) => widgets.asData?.value[id]),
    );
    final name = widget.entry?.label ?? 'Widget';
    final canSetUp =
        view != null && view.sourceConnected && view.reconfigurable;
    return ShellMenuAnchor(
      debugLabel: 'App widget menu',
      reopens: true,
      within: widget.menuArea,
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Symbols.openWith, size: 18),
          onPressed: controller.edit,
          child: const Text('Move or resize'),
        ),
        if (canSetUp)
          MenuItemButton(
            leadingIcon: const Icon(Symbols.tune, size: 18),
            onPressed: () =>
                ref.read(denialBridgeProvider).reconfigureWidget(id),
            child: const Text('Widget settings'),
          ),
        MenuItemButton(
          leadingIcon: const Icon(Symbols.add, size: 18),
          onPressed: () => controller.edit(picking: true),
          child: const Text('Add widgets'),
        ),
        const Divider(),
        MenuItemButton(
          leadingIcon: const Icon(Symbols.delete, size: 18),
          onPressed: () => controller.remove(id),
          child: const Text('Remove'),
        ),
      ],
      builder: (context, menu, _) => GestureDetector(
        // A left click is the widget's own.
        onSecondaryTapUp: (details) =>
            menu.open(position: details.localPosition),
        // Touches reach both; a held finger is the desktop's.
        onLongPress: widget.editing
            ? null
            : () {
                if (view != null && view.widgetId > 0) {
                  ref
                      .read(denialBridgeProvider)
                      .claimWidgetTouch(view.widgetId);
                }
                controller.edit();
              },
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            widget.child,
            if (widget.editing) ...[
              Positioned.fill(
                child: Semantics(
                  label: 'Move $name',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {},
                      onPanStart: _start,
                      onPanUpdate: _move,
                      onPanEnd: (_) => _end(moved: true),
                      onPanCancel: () {
                        _now = null;
                        widget.onCancel();
                      },
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppWidgetTile.radius,
                          ),
                          border: Border.all(color: scheme.primary, width: 2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: -10,
                start: -10,
                child: _RoundButton(
                  label: 'Remove $name',
                  icon: Symbols.close,
                  onTap: () => controller.remove(id),
                ),
              ),
              if (_limits != null)
                Positioned(
                  right: -8,
                  bottom: -8,
                  child: Semantics(
                    label: 'Resize $name',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeDownRight,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: _start,
                        onPanUpdate: _resize,
                        onPanEnd: (_) => _end(moved: false),
                        onPanCancel: () {
                          _now = null;
                          widget.onCancel();
                        },
                        child: SizedBox.square(
                          dimension: 28,
                          child: Center(
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: scheme.onPrimary,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = MaterialYouScope.of(context).scheme;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.inverseSurface,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 28,
            child: Icon(icon, size: 18, color: scheme.onInverseSurface),
          ),
        ),
      ),
    );
  }
}

/// The pill at the foot of the desktop while editing.
class AppWidgetEditBar extends StatelessWidget {
  const AppWidgetEditBar({
    required this.picking,
    required this.onAdd,
    required this.onDone,
    super.key,
  });

  final bool picking;
  final VoidCallback onAdd;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Material(
      color: sys.panel,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: sys.onPanel,
                backgroundColor: sys.control,
                shape: const StadiumBorder(),
              ),
              onPressed: onAdd,
              icon: Icon(picking ? Symbols.close : Symbols.add, size: 18),
              label: Text(picking ? 'Close list' : 'Add widgets'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                foregroundColor: sys.onControlOn,
                backgroundColor: sys.controlOn,
                shape: const StadiumBorder(),
              ),
              onPressed: onDone,
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One widget: the app's own surface while it runs, its last picture when it
/// doesn't, or a card that says what is up.
class AppWidgetTile extends ConsumerStatefulWidget {
  const AppWidgetTile({required this.placement, super.key});

  static const double radius = 24;

  final AppWidgetPlacement placement;

  @override
  ConsumerState<AppWidgetTile> createState() => _AppWidgetTileState();
}

class _AppWidgetTileState extends ConsumerState<AppWidgetTile> {
  ({String path, int generation})? _checked;
  var _pictureOk = false;
  var _starting = false;

  /// Whether the compositor's saved picture may be shown. The file is checked
  /// off this thread first.
  bool _picture(DenialWidget view) {
    final path = view.snapshotPath;
    if (view.timeSensitive || path == null || path.isEmpty) return false;
    final key = (path: path, generation: view.snapshotGeneration);
    if (_checked == key) return _pictureOk;
    _checked = key;
    _pictureOk = false;
    unawaited(
      _isSafePicture(path).then((ok) {
        if (mounted && _checked == key && ok) {
          setState(() => _pictureOk = true);
        }
      }),
    );
    return false;
  }

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      await ref
          .read(homeWidgetsControllerProvider)
          .startProviderOnDemand(widget.placement.providerId);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final placement = widget.placement;
    final view = ref.watch(
      denialWidgetsProvider.select(
        (widgets) => widgets.asData?.value[placement.instanceId],
      ),
    );
    if (view != null && view.hasVisualTexture) return _LiveAppWidget(view);
    final catalog = ref.watch(
      widgetCatalogProvider.select((async) => async.asData?.value.snapshot),
    );
    final entry = catalog?.entryFor(placement.providerId, placement.kind);
    final canStart =
        !(view?.sourceConnected ?? false) &&
        catalog?.providerFor(placement.providerId)?.launch != null;
    final needsSetup =
        view != null &&
        view.sourceConnected &&
        view.status == DenialWidgetStatus.needsSetup;
    final card = _AppWidgetCard(
      entry: entry,
      status: _starting
          ? 'Starting…'
          : needsSetup
          ? 'Click to set up'
          : canStart
          ? 'Click to start'
          : view != null &&
                view.sourceConnected &&
                (view.status == DenialWidgetStatus.loading ||
                    view.status == DenialWidgetStatus.ready)
          ? 'Loading…'
          : 'Not available',
      onTap: needsSetup
          ? () => ref
                .read(denialBridgeProvider)
                .reconfigureWidget(placement.instanceId)
          : canStart
          ? _start
          : null,
    );
    if (view == null || !_picture(view)) return card;
    return GestureDetector(
      onTap: canStart ? _start : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppWidgetTile.radius),
        child: Image.file(
          File(view.snapshotPath!),
          key: ValueKey((view.snapshotPath, view.snapshotGeneration)),
          fit: BoxFit.fill,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => card,
        ),
      ),
    );
  }
}

Future<bool> _isSafePicture(String path) => Isolate.run(
  () => isSafeWidgetPngFile(path),
  debugName: 'material-you-widget-picture',
);

class _LiveAppWidget extends StatelessWidget {
  const _LiveAppWidget(this.view);

  final DenialWidget view;

  @override
  Widget build(BuildContext context) {
    final layers = view.surfaceLayers;
    if (layers.length > 1) {
      return WindowPlane.child(
        radius: AppWidgetTile.radius,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            if (size.isEmpty) return const SizedBox.shrink();
            final x =
                size.width /
                (view.surfaceWidth > 0 ? view.surfaceWidth : size.width);
            final y =
                size.height /
                (view.surfaceHeight > 0 ? view.surfaceHeight : size.height);
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final layer in layers)
                  if (layer.textureId > 0)
                    Positioned(
                      key: ValueKey(layer.surfaceId),
                      left: layer.surfaceX * x,
                      top: layer.surfaceY * y,
                      width: layer.surfaceWidth * x,
                      height: layer.surfaceHeight * y,
                      child: SurfaceLayerTexture(
                        layer: layer,
                        filterQuality: FilterQuality.low,
                      ),
                    ),
              ],
            );
          },
        ),
      );
    }
    final layer = layers.firstOrNull;
    final source = Rect.fromLTWH(
      layer?.textureSourceX ?? view.textureSourceX,
      layer?.textureSourceY ?? view.textureSourceY,
      layer?.textureSourceWidth ?? view.textureSourceWidth,
      layer?.textureSourceHeight ?? view.textureSourceHeight,
    );
    final transform = layer?.transform ?? view.transform;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final exact =
            transform == 0 &&
            (size.width * ratio - source.width).abs() <= 1 &&
            (size.height * ratio - source.height).abs() <= 1;
        return WindowPlane.texture(
          texture: WindowPlaneTexture(
            id: layer?.textureId ?? view.textureId,
            bufferSize: Size(
              (layer?.width ?? view.width).toDouble(),
              (layer?.height ?? view.height).toDouble(),
            ),
            source: source,
            transform: transform,
          ),
          radius: AppWidgetTile.radius,
          filterQuality: exact ? FilterQuality.none : FilterQuality.low,
        );
      },
    );
  }
}

class _AppWidgetCard extends StatelessWidget {
  const _AppWidgetCard({required this.entry, required this.status, this.onTap});

  final WidgetCatalogEntry? entry;
  final String status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = MaterialYouScope.of(context);
    final scheme = look.scheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(AppWidgetTile.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppWidgetIcon(path: entry?.iconPath, size: 32),
                  const SizedBox(height: 8),
                  Text(
                    entry?.label ?? 'Widget',
                    style: look.theme.textTheme.titleSmall,
                  ),
                  Text(
                    status,
                    style: look.theme.textTheme.bodySmall!.copyWith(
                      color: scheme.onSurfaceVariant,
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
