import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_material_you/src/apps/app_catalog.dart';
import 'package:denial_material_you/src/bar/phone_button.dart';
import 'package:denial_material_you/src/bar/phone_link.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/widgets/symbols.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Bridge implements DenialBridge {
  final moves = <(int, int)>[];

  @override
  void moveWindowToOutput(DenialWindow window, {required int monitorId}) =>
      moves.add((window.objectId, monitorId));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Services implements ShellServices {
  @override
  MouseCursor get linkCursor => SystemMouseCursors.click;

  @override
  Widget buildApplicationIcon(BuildContext context, String appId) =>
      const Icon(Symbols.apps, size: 18);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Preferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() => const MaterialYouPreferences();
}

class _Displays extends DisplayLayoutController {
  @override
  DisplayLayout? build() => null;

  void changed() => state = const DisplayLayout(
    epoch: 2,
    globalOrigin: Offset.zero,
    logicalSize: Size(100, 100),
    pixelSize: Size(100, 100),
    engineScale: 1,
    tickerMonitorId: 1,
    systemBarMonitorId: 1,
    systemBarSide: SystemBarSide.hidden,
    outputs: [],
  );
}

class _Shell extends ShellController {
  static List<DenialWindow> windows = const [];
  static int? front;

  @override
  ShellState build() => ShellState(
    windows: windows,
    windowSnapshotSequence: 1,
    locked: false,
    foregroundObjectId: front,
  );
}

DenialWindow _window(int id, String title, int monitorId) => DenialWindow(
  objectId: id,
  objectKind: 'xdg',
  surfaceId: id,
  windowId: id,
  textureId: id,
  title: title,
  appId: 'org.example.$title',
  width: 800,
  height: 600,
  surfaceX: 0,
  surfaceY: 0,
  surfaceWidth: 800,
  surfaceHeight: 600,
  textureSourceX: 0,
  textureSourceY: 0,
  textureSourceWidth: 800,
  textureSourceHeight: 600,
  geometryX: 0,
  geometryY: 0,
  geometryWidth: 800,
  geometryHeight: 600,
  monitorId: monitorId,
  transform: 0,
  scale120: 120,
  contentWidth: 800,
  contentHeight: 600,
);

void main() {
  const channel = BasicMessageChannel<Object?>(
    PhoneLinkController.channel,
    JSONMessageCodec(),
  );
  late _Bridge bridge;
  late List<Object?> asked;

  setUp(() {
    bridge = _Bridge();
    asked = [];
    _Shell.windows = [
      _window(3, 'Maps', 1),
      _window(4, 'Photos', 1),
      _window(8, 'Files', 2),
      _window(9, 'Editor', 2),
    ];
    _Shell.front = 9;
  });
  tearDown(() => channel.setMessageHandler(null));

  /// Stands in for phone mode.
  void phone(Map<String, Object?> says) =>
      channel.setMessageHandler((message) async {
        asked.add(message);
        return says;
      });

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(900, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        denialBridgeProvider.overrideWithValue(bridge),
        displayLayoutProvider.overrideWith(_Displays.new),
        shellControllerProvider.overrideWith(_Shell.new),
        desktopAppsProvider.overrideWithValue(const {}),
        materialYouPreferencesProvider.overrideWith(_Preferences.new),
        shellAccentProvider.overrideWithValue(
          const WallpaperAccent(Color(0xFF4FA573)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ShellTheme(
            data: const ShellThemeData(colors: ShellColorScheme.dark),
            child: ShellServicesScope(
              services: _Services(),
              child: const MaterialYouScope(
                child: Align(
                  alignment: Alignment(-0.6, 1),
                  child: ShelfPhoneButton(monitorId: 2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Symbols.mobile));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('moves windows between the phone and here', (tester) async {
    phone({'monitor': 1, 'trackpad': false, 'phoneView': false});
    await pump(tester);
    expect(find.text('Maps'), findsOneWidget);
    expect(find.text('Files'), findsNothing, reason: 'is here already');
    await tester.tap(find.text('Photos'));
    await tester.pumpAndSettle();
    expect(bridge.moves, [(4, 2)]);

    await tester.tap(find.byIcon(Symbols.mobile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send Editor to phone'));
    await tester.pumpAndSettle();
    expect(bridge.moves.last, (9, 1));
  });

  testWidgets('with the phone in use, sends the last window used here', (
    tester,
  ) async {
    _Shell.front = 3;
    phone({'monitor': 1, 'trackpad': false, 'phoneView': false});
    await pump(tester);
    expect(find.text('Send Editor to phone'), findsOneWidget);
  });

  testWidgets('turns the phone into a trackpad and back', (tester) async {
    phone({'monitor': 1, 'trackpad': true, 'phoneView': false});
    await pump(tester);
    await tester.tap(find.text('Close the trackpad'));
    await tester.pumpAndSettle();
    expect(asked.last, {'do': 'trackpad'});
  });

  testWidgets('on the phone itself, goes back to the phone', (tester) async {
    phone({'monitor': null, 'trackpad': false, 'phoneView': true});
    await pump(tester);
    expect(find.text('Use phone as trackpad'), findsNothing);
    await tester.tap(find.text('Switch to phone view'));
    await tester.pumpAndSettle();
    expect(asked.last, {'do': 'phone-view'});
  });

  testWidgets('without phone mode, says what it takes', (tester) async {
    final container = await pump(tester);
    expect(container.read(phoneLinkProvider), isNull);
    expect(find.textContaining('phone mode', findRichText: true), findsOne);
    expect(find.byType(MenuItemButton), findsNothing);

    // Phone mode may start later, and tells of every monitor.
    phone({'monitor': 1, 'trackpad': false, 'phoneView': false});
    (container.read(displayLayoutProvider.notifier) as _Displays).changed();
    await tester.pumpAndSettle();
    expect(container.read(phoneLinkProvider)?.monitorId, 1);
  });
}
