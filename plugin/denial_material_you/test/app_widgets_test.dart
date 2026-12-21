import 'dart:io';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/desktop/app_widget_picker.dart';
import 'package:denial_material_you/src/desktop/app_widgets.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _area = Size(1200, 700);
const _id = '01234567-89ab-4cde-8f01-23456789abcd';

WidgetCatalogEntry _entry({
  String kind = 'weather',
  String label = 'Weather',
  int width = 300,
  int height = 150,
  int axes = 3,
}) => WidgetCatalogEntry(
  providerId: 'droidloom',
  kind: kind,
  appId: 'app',
  appName: 'Weather',
  label: label,
  description: '',
  defaultWidth: width,
  defaultHeight: height,
  minWidth: 120,
  minHeight: 96,
  maxWidth: 0,
  maxHeight: 0,
  targetCols: 0,
  targetRows: 0,
  resizeAxes: axes,
  needsSetup: false,
  reconfigurable: false,
  previewKey: '',
);

AppWidgetPlacement _placed([
  Rect rect = const Rect.fromLTWH(480, 240, 312, 168),
  String id = _id,
]) => AppWidgetPlacement(
  instanceId: id,
  providerId: 'droidloom',
  kind: 'weather',
  rect: rect,
);

DenialWidget _live({int texture = 9}) => DenialWidget(
  widgetId: 5,
  instanceId: _id,
  providerId: 'droidloom',
  kind: 'weather',
  surfaceId: 77,
  textureId: texture,
  width: 312,
  height: 168,
  surfaceWidth: 312,
  surfaceHeight: 168,
  textureSourceX: 0,
  textureSourceY: 0,
  textureSourceWidth: 312,
  textureSourceHeight: 168,
  transform: 0,
  scale120: 120,
  surfaceLayers: const [],
  status: DenialWidgetStatus.ready,
  statusFlags: 0,
  liveSurface: true,
  sourceConnected: true,
  gestureRegions: const [],
  snapshotPath: null,
  snapshotGeneration: 0,
);

/// Records what the desktop asks of the compositor.
class _Bridge implements DenialBridge {
  final synced = <(bool, List<String>)>[];
  final created = <String>[];
  final removed = <String>[];
  final sizes = <(String, int, int)>[];
  final states = <(String, DenialWidgetState)>[];

  @override
  Stream<DenialWidgetEvent> get widgetEvents => const Stream.empty();

  @override
  bool syncWidgetInstances({
    required bool authoritative,
    required List<DenialWidgetInstanceSpec> instances,
  }) {
    synced.add((authoritative, [for (final i in instances) i.instanceId]));
    return true;
  }

  @override
  bool createWidgetInstance(DenialWidgetInstanceSpec spec) {
    created.add(spec.instanceId);
    return true;
  }

  @override
  bool removeWidget(String instanceId) {
    removed.add(instanceId);
    return true;
  }

  @override
  bool configureWidget({
    required String instanceId,
    required int width,
    required int height,
    int? monitorId,
  }) {
    sizes.add((instanceId, width, height));
    return true;
  }

  @override
  bool updateWidgetSizes({
    required String instanceId,
    required List<DenialWidgetSize> sizes,
  }) => true;

  @override
  bool setWidgetState({
    required String instanceId,
    required DenialWidgetState state,
    int? monitorId,
  }) {
    states.add((instanceId, state));
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Catalog extends WidgetCatalogNotifier {
  @override
  Future<WidgetCatalogState> build() async => WidgetCatalogState(
    snapshot: WidgetCatalogSnapshot(
      fingerprint: '',
      providers: [
        WidgetProviderDescriptor(
          providerId: 'droidloom',
          generation: 1,
          widgets: [_entry()],
        ),
      ],
    ),
  );

  @override
  Future<void> reload({bool force = false}) async {}
}

class _Preferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() => const MaterialYouPreferences();
}

class _Widgets extends AppWidgetsController {
  _Widgets(this.initial);

  final List<AppWidgetPlacement> initial;

  @override
  AppWidgetsState build() => AppWidgetsState(widgets: initial);
}

final class _LiveWidgets extends Notifier<Map<String, DenialWidget>> {
  @override
  Map<String, DenialWidget> build() => const {};

  void show(Map<String, DenialWidget> next) => state = next;
}

final _liveWidgets = NotifierProvider<_LiveWidgets, Map<String, DenialWidget>>(
  _LiveWidgets.new,
);

ShellSurfaceEnvironment _environment({bool locked = false}) =>
    ShellSurfaceEnvironment(
      output: const DisplayOutput(
        monitorId: 3,
        name: 'eDP-1',
        logicalRect: Rect.fromLTWH(0, 0, 1280, 800),
        pixelSize: Size(1280, 800),
        scale: 1,
        refreshRate: 60,
      ),
      workArea: const Rect.fromLTWH(0, 32, 1280, 712),
      isMainOutput: true,
      workspaceId: 1,
      fullscreen: false,
      overview: false,
      desktopVisible: true,
      wallpaperSelectorVisible: false,
      locked: locked,
      settings: const ShellSettings(),
      defaultOutputSelected: true,
    );

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Bridge bridge, {
  List<AppWidgetPlacement> placed = const [],
  bool locked = false,
  ProviderContainer? container,
}) async {
  tester.view
    ..physicalSize = const Size(1280, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scope =
      container ??
      ProviderContainer(
        overrides: [
          denialBridgeProvider.overrideWithValue(bridge),
          denialWidgetsProvider.overrideWith((ref) {
            return Stream.value(ref.watch(_liveWidgets));
          }),
          widgetCatalogProvider.overrideWith(_Catalog.new),
          appWidgetsProvider.overrideWith(() => _Widgets(placed)),
          materialYouPreferencesProvider.overrideWith(_Preferences.new),
          shellAccentProvider.overrideWithValue(
            const WallpaperAccent(Color(0xFF4C8DF6)),
          ),
        ],
      );
  if (container == null) addTearDown(scope.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        home: ShellTheme(
          data: const ShellThemeData(
            colors: ShellColorScheme.dark,
            transparencyMode: ShellTransparencyMode.blur,
          ),
          child: MaterialYouScope(
            child: Stack(
              children: [
                Positioned(
                  left: 40,
                  top: 50,
                  width: _area.width,
                  height: _area.height,
                  child: AppWidgetsDesktop(
                    environment: _environment(locked: locked),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return scope;
}

void main() {
  group('Placing', () {
    test('goes down, then right, and leaves a gap', () {
      const size = Size(240, 240);
      final first = findAppWidgetSpot(size, const Size(600, 520), const [])!;
      expect(first.topLeft, Offset.zero);
      final second = findAppWidgetSpot(size, const Size(600, 520), [first])!;
      expect(second.left, 0);
      expect(second.top, greaterThanOrEqualTo(240 + appWidgetGap / 2));
      final third = findAppWidgetSpot(size, const Size(600, 520), [
        first,
        second,
      ])!;
      expect(third.top, 0);
      expect(third.left, greaterThan(240));
    });

    test('says when there is no room', () {
      expect(
        findAppWidgetSpot(const Size(300, 300), const Size(400, 400), const [
          Rect.fromLTWH(100, 100, 200, 200),
        ]),
        isNull,
      );
      expect(
        findAppWidgetSpot(const Size(500, 100), const Size(400, 400), const []),
        isNull,
      );
    });

    test('a widget let go outside comes back inside, on the grid', () {
      expect(
        snapAppWidget(const Rect.fromLTWH(-50, 37, 240, 120), _area),
        const Rect.fromLTWH(0, 48, 240, 120),
      );
      final far = snapAppWidget(
        const Rect.fromLTWH(5000, 5000, 240, 120),
        _area,
      );
      expect(far.bottomRight, _area.bottomRight(Offset.zero));
    });

    test('resizing keeps to what the widget allows', () {
      const rect = Rect.fromLTWH(0, 0, 240, 240);
      const limits = (
        min: Size(120, 96),
        max: Size(360, 0),
        horizontal: true,
        vertical: true,
      );
      final big = resizeAppWidget(rect, const Offset(900, 2000), _area, limits);
      expect(big.size, Size(360, _area.height));
      final small = resizeAppWidget(rect, const Offset(3, 3), _area, limits);
      expect(small.size, const Size(120, 96));
      final wide = resizeAppWidget(rect, const Offset(300, 400), _area, (
        min: const Size(120, 96),
        max: Size.zero,
        horizontal: true,
        vertical: false,
      ));
      expect(wide.height, 240);
    });

    test('a fixed-size widget keeps its own size', () {
      expect(appWidgetSize(_entry(axes: 0), _area), const Size(300, 150));
      expect(appWidgetSize(_entry(), _area), const Size(312, 168));
    });
  });

  group('Saved widgets', () {
    late Directory dir;
    late AppWidgetStore store;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('app-widgets');
      store = AppWidgetStore(File('${dir.path}/denial/widgets.json'));
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('come back as they were', () async {
      expect(await store.read(), isEmpty);
      await store.write([_placed()]);
      expect(await store.read(), [_placed()]);
      expect(dir.listSync(recursive: true).whereType<File>(), hasLength(1));
    });

    test('skip entries that make no sense', () async {
      await store.write([_placed(), _placed()]);
      final text = store.file.readAsStringSync();
      store.file.writeAsStringSync(
        text.replaceFirst('"widgets": [', '"widgets": [{"instance": "../x"},'),
      );
      expect(await store.read(), [_placed()]);
    });

    test('a broken file is left alone', () async {
      store.file
        ..createSync(recursive: true)
        ..writeAsStringSync('{ nope');
      expect(await store.read(), isNull);
      final container = ProviderContainer(
        overrides: [
          appWidgetStoreProvider.overrideWithValue(store),
          denialBridgeProvider.overrideWithValue(_Bridge()),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(appWidgetsProvider.notifier);
      await controller.loaded;
      expect(controller.add(_entry(), area: _area), isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.file.readAsStringSync(), '{ nope');
    });

    test('adding and removing saves', () async {
      final bridge = _Bridge();
      final container = ProviderContainer(
        overrides: [
          appWidgetStoreProvider.overrideWithValue(store),
          denialBridgeProvider.overrideWithValue(bridge),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(appWidgetsProvider.notifier);
      await controller.loaded;
      final added = controller.add(_entry(), area: _area)!;
      await store.write(container.read(appWidgetsProvider).widgets);
      expect(await store.read(), [added]);
      controller.remove(added.instanceId);
      await store.write(container.read(appWidgetsProvider).widgets);
      expect(await store.read(), isEmpty);
      expect(bridge.removed, [added.instanceId]);
    });
  });

  group('On the desktop', () {
    testWidgets('asks for its widgets without claiming the whole list', (
      tester,
    ) async {
      final bridge = _Bridge();
      await _pump(tester, bridge, placed: [_placed()]);
      expect(bridge.synced, hasLength(1));
      expect(bridge.synced.single.$1, isFalse);
      expect(bridge.synced.single.$2, [_id]);
      // Gone missing, it is asked for again.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(bridge.synced, hasLength(1));
      expect(bridge.created, contains(_id));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sends clicks on a running widget to its app', (tester) async {
      final bridge = _Bridge();
      final scope = await _pump(tester, bridge, placed: [_placed()]);
      scope.read(_liveWidgets.notifier).show({_id: _live()});
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(bridge.states, contains((_id, DenialWidgetState.live)));
      final regions = scope.read(homeWidgetRegionsProvider);
      expect(regions.visibleSurfaceIds, [77]);
      final region = regions.interactiveRegions.single;
      expect(region.widgetId, 5);
      // In the scene's coordinates, not the surface's.
      expect(region.rect, const Rect.fromLTWH(520, 290, 312, 168));

      scope.read(appWidgetsProvider.notifier).edit();
      await tester.pump();
      await tester.pump();
      expect(scope.read(homeWidgetRegionsProvider).interactiveRegions, isEmpty);

      // Gone from the screen, as in phone mode: frozen, and out of the way.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(bridge.states.last, (_id, DenialWidgetState.frozen));
      expect(scope.read(homeWidgetRegionsProvider).visibleSurfaceIds, isEmpty);
    });

    testWidgets('freezes behind the lock screen', (tester) async {
      final bridge = _Bridge();
      final scope = await _pump(
        tester,
        bridge,
        placed: [_placed()],
        locked: true,
      );
      scope.read(_liveWidgets.notifier).show({_id: _live()});
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(bridge.states.last, (_id, DenialWidgetState.frozen));
      expect(scope.read(homeWidgetRegionsProvider).interactiveRegions, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('moves, resizes and removes while editing', (tester) async {
      final bridge = _Bridge();
      final scope = await _pump(tester, bridge, placed: [_placed()]);
      scope.read(appWidgetsProvider.notifier).edit();
      await tester.pump();
      final tile = find.byType(AppWidgetTile);
      await tester.timedDragFrom(
        tester.getCenter(tile),
        const Offset(-100, 50),
        const Duration(milliseconds: 200),
      );
      await tester.pump();
      var rect = scope.read(appWidgetsProvider).widgets.single.rect;
      expect(rect.size, const Size(312, 168));
      expect(rect.left, closeTo(384, 24));
      expect(rect.left % appWidgetGrid, 0);

      await tester.timedDragFrom(
        tester.getBottomRight(tile) + const Offset(-1, -1),
        const Offset(120, 72),
        const Duration(milliseconds: 200),
      );
      await tester.pump();
      rect = scope.read(appWidgetsProvider).widgets.single.rect;
      expect(rect.width, closeTo(432, 24));
      expect(rect.height, closeTo(240, 24));

      await tester.tap(find.bySemanticsLabel('Remove Weather'));
      await tester.pump();
      expect(scope.read(appWidgetsProvider).widgets, isEmpty);
      expect(bridge.removed, [_id]);
      await tester.tap(find.text('Done'));
      await tester.pump();
      expect(find.byType(AppWidgetEditBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a widget dropped on another goes back', (tester) async {
      const other = '11234567-89ab-4cde-8f01-23456789abcd';
      final bridge = _Bridge();
      final scope = await _pump(
        tester,
        bridge,
        placed: [
          _placed(),
          _placed(const Rect.fromLTWH(48, 240, 312, 168), other),
        ],
      );
      scope.read(appWidgetsProvider.notifier).edit();
      await tester.pump();
      await tester.timedDragFrom(
        tester.getCenter(find.byType(AppWidgetTile).first),
        const Offset(-300, 0),
        const Duration(milliseconds: 200),
      );
      await tester.pump();
      expect(scope.read(appWidgetsProvider).widgets.first.rect, _placed().rect);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the menu opens with a right click', (tester) async {
      final bridge = _Bridge();
      final scope = await _pump(tester, bridge, placed: [_placed()]);
      await tester.tap(
        find.byType(AppWidgetTile),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      await tester.tap(find.text('Remove'));
      await tester.pump();
      expect(scope.read(appWidgetsProvider).widgets, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the list adds a widget clear of the clock', (tester) async {
      final bridge = _Bridge();
      final scope = await _pump(tester, bridge);
      expect(find.byType(AppWidgetPicker), findsNothing);
      AppWidgetsLauncher.open();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Add Weather'));
      await tester.pump();
      await tester.pump();
      final placed = scope.read(appWidgetsProvider).widgets.single;
      expect(placed.rect.overlaps(Offset.zero & const Size(360, 148)), isFalse);
      expect(
        [...bridge.synced.expand((s) => s.$2), ...bridge.created],
        [placed.instanceId],
      );
      await tester.pumpWidget(const SizedBox());
    });
  });
}
