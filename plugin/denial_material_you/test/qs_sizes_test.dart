import 'dart:convert';

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/dashboard.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_material_you/src/ai/ai_client.dart';
import 'package:denial_material_you/src/ai/ai_desktop.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/omnibox/omnibox_controller.dart'
    show launcherMemoryProvider;
import 'package:denial_material_you/src/panels/qs_catalog.dart';
import 'package:denial_material_you/src/panels/qs_plugin_cards.dart';
import 'package:denial_material_you/src/panels/qs_power_page.dart';
import 'package:denial_material_you/src/panels/qs_tile_page.dart';
import 'package:denial_material_you/src/panels/qs_tiles.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:denial_material_you/src/widgets/symbols.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Preferences extends MaterialYouPreferencesController {
  _Preferences(this.start);
  final MaterialYouPreferences start;
  @override
  MaterialYouPreferences build() => start;
  @override
  void update(MaterialYouPreferences next) => state = next;
}

class _Player implements MediaPlayerService {
  static final asked = <String>[];
  @override
  Future<void> playPause() async => asked.add('playPause');
  @override
  Future<void> next() async => asked.add('next');
  @override
  Future<void> previous() async => asked.add('previous');
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Steps implements ShellDashboardCard {
  @override
  String get id => 'org.example.stepsToday';
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text('6204 steps'),
      TextButton(onPressed: () => reset++, child: const Text('Reset')),
    ],
  );
  static var reset = 0;
}

class _Lamp implements ShellQuickTile {
  static final _on = NotifierProvider<_LampOn, bool>(_LampOn.new);
  @override
  String get id => 'org.example.lamp';
  @override
  QuickTileState? watch(BuildContext context, WidgetRef ref) => QuickTileState(
    icon: Symbols.lightbulb,
    title: 'Desk lamp',
    active: ref.watch(_on),
  );
  @override
  void activate(WidgetRef ref) => ref.read(_on.notifier).flip();
}

class _LampOn extends Notifier<bool> {
  @override
  bool build() => false;
  void flip() => state = !state;
}

class _Blink implements ShellAction {
  static var ran = 0;
  @override
  String get id => 'org.example.blink';
  @override
  String get provider => 'Lamps';
  @override
  String label(BuildContext context) => 'Blink the lamp';
  @override
  String description(BuildContext context) => 'Twice';
  @override
  void invoke(ShellActionContext context) => ran++;
}

final _zero = Provider<double>((ref) => 0);
final _no = Provider<bool>((ref) => false);

class _Services implements ShellServices {
  @override
  get volume => _zero;
  @override
  get volumeAvailable => _no;
  @override
  get muted => _no;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final _song = MprisPlaybackState(
  serviceName: 'x',
  identity: 'Player',
  title: 'Midnight City',
  artists: const ['M83'],
  album: '',
  artUrl: '',
  length: const Duration(minutes: 4),
  position: const Duration(minutes: 1),
  observedAt: DateTime(2026),
  status: MprisPlaybackStatus.paused,
  canGoNext: true,
  canGoPrevious: true,
  canPlay: true,
  canPause: true,
);

class _Settings extends ShellSettingsController {
  @override
  ShellSettings build() => const ShellSettings();
}

class _Synced extends ShellSettingsSyncStatusController {
  @override
  ShellSettingsSyncStatus build() => const ShellSettingsSyncStatus.ready();
}

class _Notifications extends DesktopNotificationsController {
  @override
  DesktopNotificationsState build() => DesktopNotificationsState();
}

class _Battery extends UPowerController {
  @override
  UPowerState build() => UPowerState.initial();
}

class _Mode extends QsPowerProfileController {
  @override
  QsPowerState? build() => (
    active: PowerProfile.balanced,
    available: const [PowerProfile.powerSave, PowerProfile.balanced],
  );
  @override
  Future<void> refresh() async {}
  @override
  Future<void> select(String next) async =>
      state = (active: next, available: state!.available);
}

class _Session extends SessionPowerController {
  static final asked = <SessionPowerAction>[];
  @override
  SessionPowerState build() => SessionPowerState.initial();
  @override
  Future<void> request(SessionPowerAction action) async => asked.add(action);
}

class _Bluetooth extends BluetoothController {
  @override
  BluetoothState build() => BluetoothState(
    serviceAvailable: true,
    available: true,
    adapterName: '',
    powered: false,
    discovering: false,
    pairable: true,
    devices: const [],
    initializing: false,
    refreshing: false,
    scanning: false,
    powerChanging: false,
    busyDevices: const {},
    pairingRequest: null,
  );
}

final _wifi = NetworkSnapshot(
  serviceAvailable: true,
  wifiDeviceAvailable: true,
  wirelessHardwareEnabled: true,
  wirelessEnabled: true,
  status: NetworkConnectivityStatus.online,
  networks: [
    WifiNetwork(
      ssid: 'Home',
      ssidBytes: 'Home'.codeUnits,
      security: WifiSecurity.open,
      strength: 90,
      frequency: 5200,
      devicePath: '/d',
      networkPath: '/n1',
      savedNetworkPath: '/s1',
      connected: true,
      available: true,
    ),
    WifiNetwork(
      ssid: 'Cafe',
      ssidBytes: 'Cafe'.codeUnits,
      security: WifiSecurity.open,
      strength: 60,
      frequency: 2400,
      devicePath: '/d',
      networkPath: '/n2',
      savedNetworkPath: null,
      connected: false,
      available: true,
    ),
  ],
  activeNetworkPath: '/n1',
  devicePath: '/d',
  lastScan: 0,
  radioPermission: NetworkPermission.allowed,
  controlPermission: NetworkPermission.allowed,
  modifyPermission: NetworkPermission.allowed,
);

class _Network extends NetworkConnectivityController {
  static final joined = <String>[];
  @override
  NetworkConnectivityState build() => NetworkConnectivityState(
    snapshot: _wifi,
    initializing: false,
    scanning: false,
    radioChanging: false,
    busyNetworks: const {},
  );
  @override
  Future<void> scan() async {}
  @override
  Future<bool> connect(WifiNetwork network, {String? password}) async {
    joined.add(network.ssid);
    return true;
  }
}

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget child, {
    MaterialYouPreferences preferences = const MaterialYouPreferences(),
    MprisPlaybackState? song,
  }) async {
    final playback = song ?? MprisPlaybackState.unavailable();
    tester.view
      ..physicalSize = const Size(500, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        denialBridgeProvider.overrideWithValue(DenialBridge()),
        launcherMemoryProvider.overrideWithValue(null),
        materialYouPreferencesProvider.overrideWith(
          () => _Preferences(preferences),
        ),
        shellSettingsProvider.overrideWith(_Settings.new),
        shellSettingsSyncStatusProvider.overrideWith(_Synced.new),
        desktopNotificationsProvider.overrideWith(_Notifications.new),
        upowerProvider.overrideWith(_Battery.new),
        qsPowerProfileProvider.overrideWith(_Mode.new),
        sessionPowerProvider.overrideWith(_Session.new),
        networkConnectivityProvider.overrideWith(_Network.new),
        mobileNetworkProvider.overrideWithValue(
          const AsyncData(MobileNetworkSnapshot()),
        ),
        mediaPlaybackProvider.overrideWithValue(AsyncData(playback)),
        mediaPlayerServiceProvider.overrideWithValue(_Player()),
        bluetoothProvider.overrideWith(_Bluetooth.new),
        userAppWindowsProvider.overrideWithValue(const []),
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
                    child: SizedBox(width: 372, child: child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // The settings client waits two seconds for a compositor.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('a small tile is a switch, a wide one also opens its page', (
    tester,
  ) async {
    final opened = <String>[];
    await pump(
      tester,
      QsToggleGridSection(onOpen: opened.add),
      preferences: const MaterialYouPreferences(
        quickTiles: [DenialQuickTiles.wifi, DenialQuickTiles.powerProfile],
        compactTiles: [DenialQuickTiles.powerProfile],
      ),
    );
    final wifi = find.byKey(const ValueKey(DenialQuickTiles.wifi));
    expect(tester.getSize(wifi), const Size((372 - 9) / 2, 60));
    await tester.tap(find.text('Home'));
    expect(opened, [DenialQuickTiles.wifi]);
    await tester.tap(find.byKey(const ValueKey(DenialQuickTiles.powerProfile)));
    await tester.pumpAndSettle();
    expect(opened, [DenialQuickTiles.wifi]);
  });

  testWidgets('an edge is dragged or tapped to the other size', (tester) async {
    final container = await pump(
      tester,
      QsEditPage(onBack: () {}),
      song: _song,
    );
    bool small() => container
        .read(materialYouPreferencesProvider)
        .compactTiles
        .contains(DenialQuickTiles.wifi);
    final tile = find.byKey(const ValueKey(DenialQuickTiles.wifi));
    await tester.tapAt(tester.getTopLeft(tile) + const Offset(40, 30));
    await tester.pumpAndSettle();
    final handle = find.bySemanticsLabel('Resize tile');
    await tester.drag(handle, const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(tester.getSize(tile).height, 60);
    expect(small(), isFalse);

    await tester.drag(handle, const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(small(), isTrue);
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(small(), isFalse);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(small(), isTrue);

    final player = find.byKey(const ValueKey(DenialQuickTiles.media));
    await tester.tapAt(tester.getTopLeft(player) + const Offset(40, 30));
    await tester.pumpAndSettle();
    expect(handle, findsNothing);
  });

  testWidgets('the player is two by two while one is open', (tester) async {
    _Player.asked.clear();
    await pump(tester, const QsToggleGridSection());
    expect(find.byKey(const ValueKey(DenialQuickTiles.media)), findsNothing);

    await pump(tester, const QsToggleGridSection(), song: _song);
    final tile = find.byKey(const ValueKey(DenialQuickTiles.media));
    expect(tester.getSize(tile), const Size((372 - 9) / 2, 129));
    expect(find.text('Midnight City'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.tap(find.bySemanticsLabel('Next track'));
    expect(_Player.asked, ['playPause', 'next']);
  });

  testWidgets('the card of a plugin is a tile of two by two', (tester) async {
    final card = _Steps();
    shellDashboardCards = [card];
    addTearDown(() => shellDashboardCards = const []);
    expect(qsCardLabel(card.id), 'Steps today');
    final opened = <String>[];
    await pump(tester, QsToggleGridSection(onOpen: opened.add));
    final tile = find.byKey(ValueKey(qsCardTileId(card)));
    expect(tester.getSize(tile), const Size((372 - 9) / 2, 129));

    // Its own button works; the rest of it opens it.
    await tester.tap(find.text('Reset'));
    expect(_Steps.reset, 1);
    expect(opened, isEmpty);
    await tester.tap(find.text('6204 steps'));
    expect(opened, [qsCardTileId(card)]);

    // What it draws takes the panel's colours.
    final context = tester.element(find.text('6204 steps'));
    final sys = MaterialYouScope.of(context).sys;
    expect(ShellTheme.of(context).colors.textPrimary, sys.onPanel);
    expect(Theme.of(context).colorScheme.primary, sys.controlOn);
    expect(DefaultTextStyle.of(context).style.color, sys.onPanel);

    await pump(
      tester,
      QsTilePage(id: qsCardTileId(card), onBack: () {}, onClose: () {}),
    );
    expect(find.text('6204 steps'), findsOneWidget);
  });

  testWidgets('the card of a plugin is edited like any tile', (tester) async {
    final card = _Steps();
    shellDashboardCards = [card];
    addTearDown(() => shellDashboardCards = const []);
    final container = await pump(tester, QsEditPage(onBack: () {}));
    final tile = find.byKey(ValueKey(qsCardTileId(card)));
    await tester.tapAt(tester.getTopLeft(tile) + const Offset(40, 30));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Resize tile'), findsNothing);
    await tester.tap(find.byTooltip('Remove the selected tile'));
    await tester.pumpAndSettle();
    expect(tile, findsNothing);
    expect(container.read(materialYouPreferencesProvider).hiddenTiles, [
      qsCardTileId(card),
    ]);
  });

  group('a card in a tile', () {
    Future<RenderPluginCardFit> fit(WidgetTester tester, Widget card) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 160,
              height: 105,
              child: PluginCardFit(child: card),
            ),
          ),
        ),
      );
      return tester.renderObject(find.byType(PluginCardFit));
    }

    testWidgets('that fits keeps its size', (tester) async {
      final box = await fit(tester, const SizedBox(height: 60));
      expect(box.scale, 1);
    });
    testWidgets('that is wide or high shrinks, and is still pressed', (
      tester,
    ) async {
      var pressed = 0;
      final box = await fit(
        tester,
        Column(
          children: [
            const Row(children: [SizedBox(width: 200, height: 100)]),
            GestureDetector(
              onTap: () => pressed++,
              child: const ColoredBox(
                key: ValueKey('last'),
                color: Colors.red,
                child: SizedBox(width: 200, height: 40),
              ),
            ),
          ],
        ),
      );
      expect(box.scale, inInclusiveRange(0.6, 0.8));
      expect(tester.takeException(), isNull);
      final last = tester.getRect(find.byKey(const ValueKey('last')));
      expect(
        last.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(PluginCardFit)).bottom),
      );
      await tester.tap(find.byKey(const ValueKey('last')));
      expect(pressed, 1);
    });
    testWidgets('that is far too high stops shrinking', (tester) async {
      final box = await fit(tester, const SizedBox(height: 900));
      expect(box.scale, closeTo(RenderPluginCardFit.minScale, 0.001));
    });
    testWidgets('that builds by its width is laid out too', (tester) async {
      final box = await fit(
        tester,
        LayoutBuilder(
          builder: (context, box) => SizedBox(height: box.maxWidth / 4),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(box.scale, 1);
    });
  });

  testWidgets('the power page asks before it ends the session', (tester) async {
    var closed = 0;
    _Session.asked.clear();
    await pump(
      tester,
      QsPowerPage(
        onBack: () {},
        onClose: () => closed++,
        buildIcon: (_, _) => const SizedBox(),
      ),
    );
    final circles = [
      for (final icon in [
        Symbols.lock,
        Symbols.bedtime,
        Symbols.logout,
        Symbols.refresh,
        Symbols.restartAlt,
        Symbols.powerSettingsNew,
      ])
        tester.getSize(
          find.ancestor(of: find.byIcon(icon), matching: find.byType(InkWell)),
        ),
    ];
    expect(circles.toSet(), {const Size(88, 88)});

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out now?'), findsOneWidget);
    expect(_Session.asked, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out now?'), findsNothing);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(_Session.asked, [SessionPowerAction.logout]);
    expect(closed, 1);

    // The computer can't do this one, so it does nothing.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shut down'));
    await tester.pumpAndSettle();
    expect(find.text('Shut down now?'), findsNothing);
  });

  testWidgets('the assistant reaches the tiles and actions of plugins', (
    t,
  ) async {
    shellQuickTiles = [_Lamp()];
    shellActions = [_Blink()];
    addTearDown(() {
      shellQuickTiles = const [];
      shellActions = const [];
    });
    final container = await pump(t, AiDesktopHost(services: _Services()));
    final tools = {
      for (final tool in container.read(aiToolsProvider)) tool.spec.name: tool,
    };
    Future<Object?> call(String name, [Json input = const {}]) async {
      expect(tools[name]!.spec.problemWith(input), isNull);
      final result = tools[name]!.run(input);
      // A frame shows the change before the tool looks again.
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      return jsonDecode(await result);
    }

    final tiles = await call('list_quick_settings') as List<Object?>;
    expect(tiles.last, {
      'id': 'org.example.lamp',
      'name': 'Desk lamp',
      'on': false,
    });
    expect(tiles.length, greaterThan(4));

    const lamp = {'id': 'org.example.lamp', 'on': true};
    expect(tools['press_quick_setting']!.step(lamp), 'Turning on Desk lamp');
    expect(await call('press_quick_setting', lamp), {
      'name': 'Desk lamp',
      'on': true,
    });

    expect(
      jsonEncode(await call('list_commands')),
      allOf(contains('Blink the lamp'), contains('system.shutdown')),
    );
    const blink = {'id': 'org.example.blink'};
    final run = tools['run_command']!;
    expect(run.confirm!(blink), 'Blink the lamp?');
    expect(run.confirm!({'id': 'system.shutdown'}), isNotNull);
    expect(run.confirm!({'id': 'theme.toggleDark'}), isNull);
    expect(_Blink.ran, 0);
    await run.run(blink);
    expect(_Blink.ran, 1);
    // Without a compositor Denial keeps looking for the screens.
    await t.pumpWidget(const SizedBox());
    container.dispose();
    await t.pump(const Duration(seconds: 3));
  });
}
