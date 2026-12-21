import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/panels/qs_catalog.dart';
import 'package:denial_material_you/src/panels/qs_details.dart';
import 'package:denial_material_you/src/panels/qs_tiles.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Bridge implements DenialBridge {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Preferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() => const MaterialYouPreferences();
}

class _Flashlight extends FlashlightController {
  @override
  FlashlightState build() => const FlashlightState(
    loaded: true,
    available: true,
    on: false,
    level: 0.5,
  );

  @override
  void setOn(bool on) => state = FlashlightState(
    loaded: true,
    available: true,
    on: on,
    level: state.level,
  );

  @override
  void toggle() => setOn(!state.on);
}

class _Power extends QsPowerProfileController {
  @override
  QsPowerState? build() => (
    active: PowerProfile.balanced,
    available: const [
      PowerProfile.powerSave,
      PowerProfile.balanced,
      PowerProfile.performance,
    ],
  );

  @override
  Future<void> refresh() async {}

  @override
  Future<void> select(String next) async =>
      state = (active: next, available: state!.available);
}

void main() {
  Future<ProviderContainer> pump(WidgetTester tester, Widget child) async {
    final container = ProviderContainer(
      overrides: [
        denialBridgeProvider.overrideWithValue(_Bridge()),
        materialYouPreferencesProvider.overrideWith(_Preferences.new),
        flashlightProvider.overrideWith(_Flashlight.new),
        qsPowerProfileProvider.overrideWith(_Power.new),
        shellAccentProvider.overrideWithValue(
          const WallpaperAccent(Color(0xFF4C8DF6)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: DenialLocalizationScope(
            locale: const Locale('en'),
            child: ShellTheme(
              data: const ShellThemeData(colors: ShellColorScheme.dark),
              child: MaterialYouScope(
                child: Material(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(width: 400, child: child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  Widget tile(List<String> events, {required bool wide}) => SizedBox(
    height: 60,
    width: wide ? 200 : 90,
    child: QsPillTile(
      wide: wide,
      tile: QsTileView(
        id: DenialQuickTiles.flashlight,
        icon: Icons.flashlight_on_rounded,
        label: 'Flashlight',
        onTap: () => events.add('switch'),
      ),
      onOpen: () => events.add('open'),
    ),
  );

  testWidgets('the icon switches a tile and its name opens the settings', (
    tester,
  ) async {
    final events = <String>[];
    await pump(tester, tile(events, wide: true));
    await tester.tap(find.byIcon(Icons.flashlight_on_rounded));
    await tester.tap(find.text('Flashlight'));
    await tester.tapAt(
      tester.getRect(find.byType(QsPillTile)).centerRight - const Offset(8, 0),
    );
    expect(events, ['switch', 'open', 'open']);
  });

  testWidgets('a tile with no name switches, and a right click opens it', (
    tester,
  ) async {
    final events = <String>[];
    await pump(tester, tile(events, wide: false));
    await tester.tap(find.byType(QsPillTile));
    await tester.tap(find.byType(QsPillTile), buttons: kSecondaryButton);
    await tester.longPress(find.byType(QsPillTile));
    expect(events, ['switch', 'open', 'open']);
  });

  testWidgets('a held tile keeps its size', (tester) async {
    await pump(tester, tile([], wide: true));
    final chip = find.text('Flashlight');
    final before = tester.getRect(chip);
    final finger = await tester.startGesture(before.center);
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getRect(chip), before);
    }
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('pages switch and set', (tester) async {
    Widget page(String id) => QsTilePage(id: id, onBack: () {}, onClose: () {});
    var container = await pump(tester, page(DenialQuickTiles.flashlight));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(container.read(flashlightProvider).on, isTrue);

    await tester.pumpWidget(const SizedBox());
    container = await pump(tester, page(DenialQuickTiles.powerProfile));
    await tester.tap(find.text('Faster, uses more power'));
    await tester.pumpAndSettle();
    expect(
      container.read(qsPowerProfileProvider)!.active,
      PowerProfile.performance,
    );
  });

  test('only tiles with something to set have a page', () {
    QsTileView view(String id) =>
        QsTileView(id: id, icon: Icons.abc, label: id, onTap: () {});
    expect(view(DenialQuickTiles.dnd).hasPage, isTrue);
    expect(view('some.plugin.tile').hasPage, isFalse);
  });
}
