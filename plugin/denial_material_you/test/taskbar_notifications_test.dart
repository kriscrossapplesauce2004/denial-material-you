import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_sdk/system.dart' show BatteryStatus;
import 'package:denial_material_you/src/bar/app_pill_preview.dart';
import 'package:denial_material_you/src/bar/app_pills.dart';
import 'package:denial_material_you/src/bar/bar.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/live/live_activities.dart';
import 'package:denial_material_you/src/live/shell_timer.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:denial_material_you/src/widgets/app_icon_disc.dart';
import 'package:denial_material_you/src/widgets/exit_slide.dart';
import 'package:denial_material_you/src/widgets/flyout.dart';
import 'package:denial_material_you/src/widgets/page_switch.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

class _Services implements ShellServices {
  @override
  final clock = Provider((_) => AsyncData(DateTime(2026, 12, 22, 14, 23)));
  @override
  final workspacesEnabled = Provider((_) => false);
  @override
  final trayVisible = Provider((_) => false);
  @override
  final volume = Provider((_) => 0.5);
  @override
  final battery = Provider<BatteryStatus>(
    (_) => const BatteryStatus(capacity: 65, charging: false),
  );
  @override
  final connectedWifi = Provider<WifiNetwork?>((_) => null);
  final _bounds = Provider<Rect?>((_) => const Rect.fromLTWH(0, 0, 1280, 720));
  final _workspace = Provider(
    (_) => WorkspaceStatus(active: 1, count: 1, occupied: const {}),
  );
  @override
  ProviderListenable<Rect?> monitorBounds(int monitorId) => _bounds;
  @override
  ProviderListenable<WorkspaceStatus> workspace(int monitorId) => _workspace;
  @override
  ProviderListenable<List<LaunchableApplication>> get applications => _apps;
  static final _apps = Provider((_) => const <LaunchableApplication>[]);
  static var open = const <ApplicationWindow>[];
  final _windows = Provider((_) => open);
  @override
  ProviderListenable<List<ApplicationWindow>> windows(int monitorId) =>
      _windows;
  final asked = <String>[];
  @override
  void activateWindow(int id) => asked.add('activate $id');
  @override
  void minimizeWindow(int id) => asked.add('minimize $id');
  @override
  VoidCallback emphasizeWindow(int windowId, {required int monitorId}) {
    asked.add('look at $windowId');
    return () => asked.add('look away');
  }

  @override
  Widget buildApplicationIcon(BuildContext context, String appId) =>
      const ColoredBox(color: Color(0xFF336699));
  @override
  Widget buildWindowPreview(BuildContext context, int windowId) =>
      SizedBox(key: ValueKey('live $windowId'));
  @override
  MouseCursor get linkCursor => SystemMouseCursors.click;
  @override
  ShellStrings strings(BuildContext context) => _Strings();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Strings implements ShellStrings {
  @override
  dynamic noSuchMethod(Invocation invocation) => 'text';
}

class _Preferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() => const MaterialYouPreferences();
  @override
  void update(MaterialYouPreferences next) => state = next;
}

class _Settings extends ShellSettingsController {
  @override
  ShellSettings build() => const ShellSettings();
}

class _Notifications extends DesktopNotificationsController {
  static var now = const <DesktopNotification>[];
  @override
  DesktopNotificationsState build() => DesktopNotificationsState(
    active: {for (final n in now) n.id: n},
    history: [
      for (final (i, n) in now.indexed)
        DesktopNotificationRecord(
          notification: n,
          sequence: 100 - i,
          unread: true,
        ),
    ],
  );
  @override
  void markAllRead() {}
  @override
  bool dismissFromHistory(int id) {
    state = state.copyWith(
      active: {...state.active}..remove(id),
      history: [
        for (final r in state.history)
          if (r.notification.id != id) r,
      ],
    );
    return true;
  }

  @override
  void clearAll() => state = state.copyWith(
    active: const {},
    history: [
      for (final r in state.history)
        if (!r.notification.clearable) r,
    ],
  );
}

class _Bluetooth extends BluetoothController {
  @override
  BluetoothState build() => BluetoothState.initial();
}

class _Recording extends ScreenRecordingController {
  @override
  ScreenRecordingState build() => const ScreenRecordingState();
}

class _Microphones extends MicrophonesController {
  @override
  AudioInputState? build() => null;
}

class _Sources extends LiveSourcesController {
  @override
  LiveSources build() => const LiveSources();
}

class _Timers extends ShellTimersController {
  @override
  Null get file => null;
  @override
  Future<void> announce(ShellTimer timer) async {}
}

ApplicationWindow _window(int id, {bool active = false}) => ApplicationWindow(
  id: id,
  appId: 'editor',
  title: 'Window $id',
  active: active,
  minimized: false,
);

DenialWindow _native(int id) => DenialWindow(
  objectId: id,
  objectKind: 'window',
  surfaceId: id,
  windowId: id,
  textureId: 0,
  title: 'Window $id',
  appId: 'editor',
  width: 600,
  height: 400,
  surfaceX: 0,
  surfaceY: 0,
  surfaceWidth: 600,
  surfaceHeight: 400,
  textureSourceX: 0,
  textureSourceY: 0,
  textureSourceWidth: 600,
  textureSourceHeight: 400,
  geometryX: 0,
  geometryY: 0,
  geometryWidth: 600,
  geometryHeight: 400,
  monitorId: 1,
  workspaceId: 1,
  minimized: false,
  maximized: false,
  transform: 0,
  scale120: 120,
  wantsAttention: false,
);

DesktopNotification _note(
  int id,
  String body, {
  bool clearable = true,
}) => DesktopNotification(
  id: id,
  sender: ':1',
  appName: 'App $id',
  appIcon: '',
  summary: 'Title $id',
  body: body,
  actions: const [],
  urgency: DesktopNotificationUrgency.normal,
  category: '',
  desktopEntry: 'app$id',
  imagePath: '',
  imageData: null,
  resident: false,
  transient: false,
  suppressSound: false,
  actionIcons: false,
  soundName: '',
  soundFile: '',
  x: 0,
  y: 0,
  hasPosition: false,
  progress: 0,
  hasProgress: false,
  expireTimeoutMs: -1,
  groupKey: '',
  clearable: clearable,
  timeMs: DateTime(2026, 12, 22, 14).millisecondsSinceEpoch,
);

void main() {
  late _Services services;

  setUp(() {
    _Services.open = const [];
    _Notifications.now = const [];
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view
      ..physicalSize = const Size(1280, 720)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        denialBridgeProvider.overrideWithValue(DenialBridge()),
        materialYouPreferencesProvider.overrideWith(_Preferences.new),
        shellSettingsProvider.overrideWith(_Settings.new),
        desktopNotificationsProvider.overrideWith(_Notifications.new),
        bluetoothProvider.overrideWith(_Bluetooth.new),
        screenRecordingProvider.overrideWith(_Recording.new),
        microphonesProvider.overrideWith(_Microphones.new),
        liveSourcesProvider.overrideWith(_Sources.new),
        shellTimersProvider.overrideWith(_Timers.new),
        userAppWindowsProvider.overrideWithValue([
          for (final w in _Services.open) _native(w.id),
        ]),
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
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  /// Lets springs and the timers between them run out.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  group('taskbar previews', () {
    Future<TestGesture> hover(WidgetTester tester, int windows) async {
      _Services.open = [
        for (var i = 1; i <= windows; i++) _window(i, active: i == 1),
      ];
      services = _Services();
      await pump(
        tester,
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 56,
            child: ShellServicesScope(
              services: services,
              child: const MaterialYouScope(
                child: Material(
                  type: MaterialType.transparency,
                  child: AppPills(monitorId: 1),
                ),
              ),
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(AppIconDisc)));
      await settle(tester);
      return mouse;
    }

    testWidgets('show each window live and look at the one pointed at', (
      tester,
    ) async {
      final mouse = await hover(tester, 2);
      expect(find.byKey(const ValueKey('live 1')), findsOneWidget);
      final second = find.byKey(const ValueKey('live 2'));
      await mouse.moveTo(tester.getCenter(second));
      await settle(tester);
      expect(services.asked, ['look at 2']);
      expect(find.byTooltip('Close window'), findsNWidgets(2));

      await mouse.moveTo(const Offset(20, 20));
      await settle(tester);
      expect(services.asked.last, 'look away');
      expect(find.byType(AppPillPreviewCard), findsNothing);
    });

    testWidgets('go away after a click and come back on the next hover', (
      tester,
    ) async {
      final mouse = await hover(tester, 2);
      final second = tester.getCenter(find.byKey(const ValueKey('live 2')));
      await mouse.moveTo(second);
      await settle(tester);
      await mouse.down(second);
      await mouse.up();
      await tester.pump();
      expect(services.asked, contains('activate 2'));
      // Leaves by shrinking, not in one frame.
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(AppPillPreviewCard), findsOneWidget);
      await settle(tester);
      expect(find.byType(AppPillPreviewCard), findsNothing);

      // The card went from under the pointer: nothing may hold the next open.
      await mouse.moveTo(tester.getCenter(find.byType(AppIconDisc)));
      await settle(tester);
      expect(find.byType(AppPillPreviewCard), findsOneWidget);
      await mouse.moveTo(const Offset(20, 20));
      await settle(tester);
      expect(find.byType(AppPillPreviewCard), findsNothing);
    });

    testWidgets('of many windows scroll inside the screen', (tester) async {
      await hover(tester, 9);
      final card = tester.getRect(find.byType(AppPillPreviewCard));
      expect(card.left, greaterThanOrEqualTo(0));
      expect(card.right, lessThanOrEqualTo(1280));
      final last = find.byKey(const ValueKey('live 9'));
      expect(tester.getRect(last).left, greaterThan(1280));
      await tester.drag(
        find.byType(AppPillPreviewCard),
        const Offset(-1200, 0),
        kind: PointerDeviceKind.touch,
      );
      await settle(tester);
      expect(tester.getRect(last).right, lessThan(1280));
    });
  });

  group('notifications', () {
    Future<void> open(WidgetTester tester) async {
      await pump(
        tester,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 32,
            child: MaterialYouBar(
              monitorId: 1,
              services: _Services(),
              thickness: 32,
            ),
          ),
        ),
      );
      BarFlyout.toggleNamed('notifications');
      await settle(tester);
    }

    testWidgets('a code is one click away on the closed card', (tester) async {
      final copied = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') copied.add(call.arguments);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      _Notifications.now = [
        _note(1, 'Hello'),
        _note(2, 'Your verification code is 482910.'),
      ];
      await open(tester);
      await tester.tap(find.text('Copy 482910'));
      await tester.pump();
      expect(copied, [
        {'text': '482910'},
      ]);
      await settle(tester);
    });

    testWidgets('a long list scrolls, with its buttons in reach', (
      tester,
    ) async {
      _Notifications.now = [for (var i = 1; i < 25; i++) _note(i, 'Text $i')];
      await open(tester);
      expect(tester.getRect(find.text('Clear all')).bottom, lessThan(720));
      final first = find.text('Title 3');
      final before = tester.getTopLeft(first).dy;
      await tester.drag(first, const Offset(0, -80));
      await tester.pump();
      expect(tester.getTopLeft(first).dy, lessThan(before - 40));
      await settle(tester);
    });

    testWidgets('clearing slides out what goes and keeps the rest', (
      tester,
    ) async {
      _Notifications.now = [
        _note(1, 'One'),
        _note(2, 'Two'),
        _note(3, 'Copying', clearable: false),
      ];
      await open(tester);
      final start = tester.getTopLeft(find.text('Title 1')).dx;
      await tester.tap(find.text('Clear all'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getTopLeft(find.text('Title 1')).dx, greaterThan(start));
      await settle(tester);
      expect(find.text('Title 1'), findsNothing);
      expect(find.text('Title 2'), findsNothing);
      expect(find.text('Title 3'), findsOneWidget);
    });
  });

  group('motion', () {
    Widget page(int depth, {bool still = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(
          child: PageSwitch(
            page: depth,
            depth: depth,
            child: SizedBox(width: 100, height: 40, child: Text('page $depth')),
          ),
        ),
      ),
    );

    testWidgets('a page comes from the end and leaves the same way', (
      tester,
    ) async {
      await tester.pumpWidget(page(0));
      final rest = tester.getTopLeft(find.text('page 0')).dx;
      await tester.pumpWidget(page(1));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(find.text('page 1')).dx, greaterThan(rest));
      expect(find.text('page 0'), findsOneWidget);
      await settle(tester);
      expect(tester.getTopLeft(find.text('page 1')).dx, rest);
      expect(find.text('page 0'), findsNothing);
      await tester.pumpWidget(page(0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(find.text('page 0')).dx, lessThan(rest));
      await settle(tester);
    });

    testWidgets('changes at once with animations off', (tester) async {
      await tester.pumpWidget(page(0, still: true));
      await tester.pumpWidget(page(1, still: true));
      await tester.pump();
      expect(find.text('page 0'), findsNothing);
    });

    testWidgets('ExitSlide says when it is gone, once', (tester) async {
      var gone = 0;
      Widget card(bool leaving) => MaterialApp(
        home: Center(
          child: ExitSlide(
            leaving: leaving,
            onGone: () => gone++,
            child: const SizedBox(width: 100, height: 40),
          ),
        ),
      );
      await tester.pumpWidget(card(false));
      await settle(tester);
      expect(gone, 0);
      await tester.pumpWidget(card(true));
      await settle(tester);
      await settle(tester);
      expect(gone, 1);
    });
  });
}
