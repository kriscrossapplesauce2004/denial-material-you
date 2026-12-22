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
import 'package:denial_material_you/src/bar/bar.dart';
import 'package:denial_material_you/src/live/live_activities.dart';
import 'package:denial_material_you/src/live/shell_timer.dart';
import 'package:denial_material_you/src/panels/live_panel.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:denial_material_you/src/widgets/live_ring.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
  @override
  DesktopNotificationsState build() => const DesktopNotificationsState();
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
  static AudioInputState? now;
  @override
  AudioInputState? build() => now;
  @override
  void setMuted(bool muted) => state = state?.copyWith(muted: muted);
}

class _Sources extends LiveSourcesController {
  static LiveSources now = const LiveSources();
  static final asked = <(String, LiveAction)>[];
  @override
  LiveSources build() => now;
  @override
  void act(LiveActivity activity, LiveAction action) =>
      asked.add((activity.id, action));
}

class _Timers extends ShellTimersController {
  @override
  Null get file => null;
  @override
  Future<void> announce(ShellTimer timer) async {}
}

const _download = LiveActivity(
  id: 'download:/d/fedora.iso.part',
  kind: LiveKind.download,
  title: 'fedora.iso',
  detail: '1.0 of 2.4 GB · 21.0 MB/s · 1 min left',
  short: '42%',
  progress: 0.42,
  actions: [LiveAction.dismiss],
);
const _copy = LiveActivity(
  id: 'job:1',
  kind: LiveKind.job,
  title: 'Copying photos',
  detail: '12 of 90 files',
  short: '13%',
  progress: 0.13,
  actions: [LiveAction.pause, LiveAction.cancel],
);
const _stick = LiveActivity(
  id: 'drive:sdb',
  kind: LiveKind.drive,
  title: 'My Stick',
  detail: 'Eject it before you unplug it',
  path: '/run/media/me/My Stick',
  actions: [LiveAction.open, LiveAction.eject],
);

void main() {
  setUp(() {
    _Microphones.now = null;
    _Sources.now = const LiveSources();
    _Sources.asked.clear();
  });

  Future<ProviderContainer> pump(WidgetTester tester) async {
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
              child: Align(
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
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    return container;
  }

  testWidgets('nothing going on takes no room', (tester) async {
    await pump(tester);
    expect(find.byType(LiveRing), findsNothing);
  });

  testWidgets('a pill says its progress, then folds into its ring', (
    tester,
  ) async {
    _Sources.now = const LiveSources(downloads: [_download]);
    await pump(tester);
    expect(find.text('42%'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('42%'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a click shows it all, with buttons that work', (tester) async {
    _Sources.now = const LiveSources(downloads: [_download], jobs: [_copy]);
    await pump(tester);
    await tester.tap(find.byType(LiveRing).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LivePanel), findsOneWidget);
    expect(find.text('12 of 90 files'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause'));
    await tester.tap(find.byTooltip('Cancel'));
    expect(_Sources.asked, [
      ('job:1', LiveAction.pause),
      ('job:1', LiveAction.cancel),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('many share a pill', (tester) async {
    _Sources.now = LiveSources(
      downloads: [
        for (var i = 0; i < 6; i++)
          LiveActivity(
            id: 'download:$i',
            kind: LiveKind.download,
            title: '$i',
            progress: 0.5,
          ),
      ],
    );
    await pump(tester);
    expect(find.byType(LiveRing), findsNWidgets(3));
    expect(find.text('+3'), findsOneWidget);
  });

  testWidgets('a right click hides a kind, and the clock brings it back', (
    tester,
  ) async {
    _Sources.now = const LiveSources(drives: [_stick]);
    final container = await pump(tester);
    await tester.tap(find.byType(LiveRing), buttons: kSecondaryMouseButton);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('USB drives'));
    await tester.pump(const Duration(milliseconds: 500));
    // Menus act a frame after they close.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LiveRing), findsNothing);
    expect(container.read(materialYouPreferencesProvider).hiddenPills, [
      'drive',
    ]);
    await tester.tap(
      find.textContaining('23').first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('USB drives'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LiveRing), findsOneWidget);
  });

  testWidgets('a timer counts down, rings and goes', (tester) async {
    final container = await pump(tester);
    final timers = container.read(shellTimersProvider.notifier)
      ..start(const Duration(minutes: 5), 'Tea');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('5:00'), findsOneWidget);
    final id = container.read(shellTimersProvider).single.id;
    timers.change(id, (t) => t.ring());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Time’s up'), findsOneWidget);
    timers.remove(id);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LiveRing), findsNothing);
  });

  testWidgets('an open microphone can be muted', (tester) async {
    _Microphones.now = const AudioInputState(
      level: 1,
      muted: false,
      devices: [],
      recordings: [
        AppAudioStream(id: 1, name: 'Discord', level: 1, muted: false),
      ],
    );
    final container = await pump(tester);
    await tester.tap(find.byType(LiveRing));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Discord'), findsOneWidget);
    await tester.tap(find.byTooltip('Mute the microphone'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(container.read(microphonesProvider)!.muted, isTrue);
    expect(find.text('Microphone muted'), findsWidgets);
  });

  test('a volume popup is not a job', () {
    DesktopNotification notification(String summary, int progress) =>
        _Notification(summary, progress);
    final shown = notificationActivities([
      notification('Volume 40%', 40),
      notification('Updating', 40),
      notification('Finished', 100),
    ]);
    expect(shown.map((a) => a.title), ['Updating']);
  });
}

class _Notification implements DesktopNotification {
  _Notification(this.summary, this.progress);
  @override
  final String summary;
  @override
  final int progress;
  @override
  bool get hasProgress => true;
  @override
  bool get transient => false;
  @override
  int get id => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => '';
}
