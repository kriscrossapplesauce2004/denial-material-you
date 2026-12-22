import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_material_you/src/bar/bar_math.dart' show barThicknessFor;
import 'package:denial_material_you/src/bar/media_card.dart';
import 'package:denial_material_you/src/bar/media_pill.dart'
    show mediaSeekHookProvider;
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/widgets/glass.dart';
import 'package:denial_material_you/src/widgets/symbols.dart';
import 'package:denial_sdk/system.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

class _FakeMediaCommands implements MediaCommands {
  _FakeMediaCommands(this.current);

  @override
  MprisPlaybackState current;

  int previousCalls = 0;
  int playPauseCalls = 0;
  int nextCalls = 0;

  @override
  Future<void> previous() async {
    previousCalls++;
  }

  @override
  Future<void> playPause() async {
    playPauseCalls++;
  }

  @override
  Future<void> next() async {
    nextCalls++;
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> choosePlayer(String? serviceName) async {}
}

class _FakeShellStrings implements ShellStrings {
  @override
  String get mediaControls => 'Media controls';

  @override
  String get mediaNowPlaying => 'Now playing';

  @override
  String get mediaPrevious => 'Previous';

  @override
  String get mediaNext => 'Next';

  @override
  String get mediaPlay => 'Play';

  @override
  String get mediaPause => 'Pause';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeShellServices implements ShellServices {
  _FakeShellServices({
    required this.mediaProvider,
    required this.mediaCommandsProvider,
    required this.volumeProvider,
  });

  final NotifierProvider<
    _MutableState<AsyncValue<MprisPlaybackState>>,
    AsyncValue<MprisPlaybackState>
  >
  mediaProvider;
  final Provider<MediaCommands> mediaCommandsProvider;
  final NotifierProvider<_MutableState<double>, double> volumeProvider;

  final ShellStrings _strings = _FakeShellStrings();
  int beginVolumeCalls = 0;
  final List<double> setVolumeValues = [];
  final List<double> commitVolumeValues = [];

  @override
  ProviderListenable<AsyncValue<MprisPlaybackState>> get media => mediaProvider;

  @override
  ProviderListenable<MediaCommands> get mediaCommands => mediaCommandsProvider;

  @override
  ProviderListenable<double> get volume => volumeProvider;

  @override
  void beginVolumeInteraction() => beginVolumeCalls++;

  @override
  void setVolume(double value) => setVolumeValues.add(value);

  @override
  void commitVolume(double value) => commitVolumeValues.add(value);

  @override
  ShellStrings strings(BuildContext context) => _strings;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixedPreferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() => const MaterialYouPreferences();
}

class _MutableState<T> extends Notifier<T> {
  _MutableState(this._initial);
  final T _initial;

  @override
  T build() => _initial;

  void set(T next) => state = next;
}

MprisPlaybackState _playingState({
  String serviceName = 'org.mpris.MediaPlayer2.spotify',
  String identity = 'Spotify',
  String title = 'You Wanted a Hit',
  List<String> artists = const ['LCD Soundsystem'],
  String album = 'This Is Happening',
  MprisPlaybackStatus status = MprisPlaybackStatus.playing,
  Duration length = const Duration(minutes: 9, seconds: 6),
  Duration position = const Duration(minutes: 3, seconds: 2),
  bool canGoPrevious = true,
  bool canGoNext = true,
  bool canPlay = true,
  bool canPause = true,
}) => MprisPlaybackState(
  serviceName: serviceName,
  identity: identity,
  title: title,
  artists: artists,
  album: album,
  artUrl: '',
  length: length,
  position: position,
  observedAt: DateTime.now(),
  status: status,
  canGoNext: canGoNext,
  canGoPrevious: canGoPrevious,
  canPlay: canPlay,
  canPause: canPause,
);

ShellSurfaceEnvironment _environment({
  Rect logicalRect = const Rect.fromLTWH(0, 0, 1440, 900),
  PanelEdge? systemBarSide = PanelEdge.top,
  double systemBarThickness = 32,
  List<String> systemBarOutputNames = const [],
  bool defaultOutputSelected = true,
  bool locked = false,
  bool wallpaperSelectorVisible = false,
  bool fullscreen = false,
  bool overview = false,
  bool desktopVisible = false,
}) => ShellSurfaceEnvironment(
  output: DisplayOutput(
    monitorId: 1,
    name: 'eDP-1',
    logicalRect: logicalRect,
    pixelSize: logicalRect.size,
    scale: 1,
    refreshRate: 60,
  ),
  workArea: logicalRect,
  isMainOutput: true,
  workspaceId: 1,
  fullscreen: fullscreen,
  overview: overview,
  desktopVisible: desktopVisible,
  wallpaperSelectorVisible: wallpaperSelectorVisible,
  locked: locked,
  settings: ShellSettings(
    layout: ShellLayoutSettings(
      systemBarSide: systemBarSide,
      systemBarThickness: systemBarThickness,
      systemBarOutputNames: systemBarOutputNames,
    ),
  ),
  defaultOutputSelected: defaultOutputSelected,
);

Future<void> _pumpCard(
  WidgetTester tester, {
  required MprisPlaybackState playback,
  required _FakeMediaCommands commands,
  Brightness brightness = Brightness.dark,
  Size cardSize = const Size(MediaCardMetrics.width, MediaCardMetrics.height),
  double initialVolume = 0.5,
  void Function(Duration)? onSeek,
  void Function(
    NotifierProvider<
      _MutableState<AsyncValue<MprisPlaybackState>>,
      AsyncValue<MprisPlaybackState>
    >,
    _FakeShellServices,
    ProviderContainer,
  )?
  onReady,
}) async {
  final mediaProvider =
      NotifierProvider<
        _MutableState<AsyncValue<MprisPlaybackState>>,
        AsyncValue<MprisPlaybackState>
      >(
        () =>
            _MutableState<AsyncValue<MprisPlaybackState>>(AsyncData(playback)),
      );
  final volumeProvider = NotifierProvider<_MutableState<double>, double>(
    () => _MutableState<double>(initialVolume),
  );
  final commandsProvider = Provider<MediaCommands>((_) => commands);
  final services = _FakeShellServices(
    mediaProvider: mediaProvider,
    mediaCommandsProvider: commandsProvider,
    volumeProvider: volumeProvider,
  );

  final container = ProviderContainer(
    overrides: [
      shellAccentProvider.overrideWithValue(
        const WallpaperAccent(Color(0xFF4C8DF6)),
      ),
      materialYouPreferencesProvider.overrideWith(_FixedPreferences.new),
      if (onSeek != null) mediaSeekHookProvider.overrideWithValue(onSeek),
    ],
  );
  addTearDown(container.dispose);
  onReady?.call(mediaProvider, services, container);

  final shellTheme = ShellThemeData(
    colors: brightness == Brightness.dark
        ? ShellColorScheme.dark
        : ShellColorScheme.light,
    transparencyMode: ShellTransparencyMode.blur,
  );

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: ShellTheme(
            data: shellTheme,
            child: ShellServicesScope(
              services: services,
              child: MaterialYouScope(
                child: Scaffold(
                  backgroundColor: Colors.transparent,
                  body: Align(
                    alignment: Alignment.topRight,
                    child: SizedBox(
                      width: cardSize.width,
                      height: cardSize.height,
                      child: const MaterialYouMediaCard(monitorId: 1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('Media card pure math helpers', () {
    test('mediaProgressFraction clamps cleanly and handles zero length', () {
      expect(
        mediaProgressFraction(
          const Duration(seconds: 90),
          const Duration(seconds: 180),
        ),
        closeTo(0.5, 1e-6),
      );
      expect(
        mediaProgressFraction(const Duration(seconds: 5), Duration.zero),
        0.0,
      );
      expect(
        mediaProgressFraction(
          const Duration(seconds: -5),
          const Duration(seconds: 100),
        ),
        0.0,
      );
      expect(
        mediaProgressFraction(
          const Duration(seconds: 250),
          const Duration(seconds: 100),
        ),
        1.0,
      );
    });

    test('mediaSeekTarget maps fractions and guards invalid inputs', () {
      const length = Duration(seconds: 200);
      expect(mediaSeekTarget(length, 0.25), const Duration(seconds: 50));
      expect(mediaSeekTarget(length, 0.0), Duration.zero);
      expect(mediaSeekTarget(length, 1.0), length);
      expect(mediaSeekTarget(length, -0.5), Duration.zero);
      expect(mediaSeekTarget(length, 1.5), length);
      expect(mediaSeekTarget(length, double.nan), Duration.zero);
      expect(mediaSeekTarget(Duration.zero, 0.5), Duration.zero);
    });

    test('mediaTrackDismissKey changes when track metadata changes', () {
      final a = _playingState(title: 'Track A');
      final b = _playingState(title: 'Track B');
      final c = _playingState(title: 'Track A', artists: const ['Other']);
      expect(mediaTrackDismissKey(a), equals(mediaTrackDismissKey(a)));
      expect(mediaTrackDismissKey(a), isNot(equals(mediaTrackDismissKey(b))));
      expect(mediaTrackDismissKey(a), isNot(equals(mediaTrackDismissKey(c))));
    });
  });

  group('MaterialYouMediaCardSurface placement', () {
    const surface = MaterialYouMediaCardSurface();

    test('uses desktopControls layer and does not occupy desktop previews', () {
      expect(surface.id, 'denial_material_you.media_card');
      expect(surface.layer, ShellSurfaceLayer.desktopControls);
      final placement = surface.place(_environment());
      expect(placement, isNotNull);
      expect(placement!.occupiesDesktop, isFalse);
      expect(placement.visible, isTrue);
    });

    test('anchors top-right beneath mouse and touch bars', () {
      final mouseEnv = _environment(systemBarThickness: 32);
      final mouseBar = barThicknessFor(
        mouseEnv.settings.layout.systemBarThickness,
      );
      final mouseBounds = surface.place(mouseEnv)!.bounds;
      expect(mouseBounds.width, MediaCardMetrics.width);
      expect(mouseBounds.height, MediaCardMetrics.height);
      expect(mouseBounds.top, mouseBar + MediaCardMetrics.topGap);
      expect(mouseBounds.right, 1440 - MediaCardMetrics.rightGap);

      final touchEnv = _environment(systemBarThickness: 48);
      final touchBounds = surface.place(touchEnv)!.bounds;
      expect(touchBounds.top, 48 + MediaCardMetrics.topGap);
      expect(touchBounds.right, 1440 - MediaCardMetrics.rightGap);
    });

    test('anchors properly on offset secondary outputs', () {
      final env = _environment(
        logicalRect: const Rect.fromLTWH(1920, 120, 2560, 1440),
        systemBarThickness: 32,
      );
      final bounds = surface.place(env)!.bounds;
      expect(bounds.right, 1920 + 2560 - MediaCardMetrics.rightGap);
      expect(
        bounds.top,
        120 +
            barThicknessFor(env.settings.layout.systemBarThickness) +
            MediaCardMetrics.topGap,
      );
    });

    test('returns null when bar hidden or output excluded', () {
      expect(
        surface.place(_environment(systemBarSide: PanelEdge.hidden)),
        isNull,
      );
      expect(surface.place(_environment(defaultOutputSelected: false)), isNull);
    });

    test('respects lock, wallpaper selector, fullscreen, overview, and desktop rules', () {
      expect(surface.place(_environment(locked: true))!.visible, isFalse);
      expect(
        surface.place(_environment(wallpaperSelectorVisible: true))!.visible,
        isFalse,
      );
      expect(surface.place(_environment(fullscreen: true))!.visible, isFalse);
      expect(
        surface.place(_environment(fullscreen: true, overview: true))!.visible,
        isTrue,
      );
      expect(
        surface
            .place(_environment(fullscreen: true, desktopVisible: true))!
            .visible,
        isTrue,
      );
    });

    test('clamps safely inside tiny outputs without throwing', () {
      final bounds = computeMediaCardBounds(
        const Rect.fromLTWH(0, 0, 180, 60),
        32,
      );
      expect(bounds.isFinite, isTrue);
      expect(bounds.isEmpty, isFalse);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(180));
      expect(bounds.top, greaterThanOrEqualTo(0));
      expect(bounds.bottom, lessThanOrEqualTo(60));
    });
  });

  group('MaterialYouMediaCard widget', () {
    testWidgets('collapses cleanly with no hit box when media is unavailable', (
      tester,
    ) async {
      final commands = _FakeMediaCommands(MprisPlaybackState.unavailable());
      await _pumpCard(
        tester,
        playback: MprisPlaybackState.unavailable(),
        commands: commands,
      );
      expect(find.byType(GlassBox), findsNothing);
      expect(find.byIcon(Symbols.playArrowFilled), findsNothing);
      expect(find.byIcon(Symbols.pauseFilled), findsNothing);
    });

    testWidgets(
      'renders title, artist, and controls in dark and light themes',
      (tester) async {
        final playing = _playingState();
        final commands = _FakeMediaCommands(playing);

        await _pumpCard(
          tester,
          playback: playing,
          commands: commands,
          brightness: Brightness.dark,
        );
        expect(find.byType(GlassBox), findsOneWidget);
        expect(find.text('You Wanted a Hit'), findsOneWidget);
        expect(find.text('LCD Soundsystem'), findsOneWidget);
        expect(find.byTooltip('Previous'), findsOneWidget);
        expect(find.byTooltip('Pause'), findsOneWidget);
        expect(find.byTooltip('Next'), findsOneWidget);

        await _pumpCard(
          tester,
          playback: _playingState(status: MprisPlaybackStatus.paused),
          commands: commands,
          brightness: Brightness.light,
        );
        expect(find.byType(GlassBox), findsOneWidget);
        expect(find.byTooltip('Play'), findsOneWidget);
        expect(find.byIcon(Symbols.musicNote), findsWidgets);
      },
    );

    testWidgets('invokes play/pause, previous, and next callbacks', (
      tester,
    ) async {
      final state = _playingState();
      final commands = _FakeMediaCommands(state);
      await _pumpCard(tester, playback: state, commands: commands);

      await tester.tap(find.byTooltip('Previous'));
      await tester.tap(find.byTooltip('Pause'));
      await tester.tap(find.byTooltip('Next'));
      await tester.pump();

      expect(commands.previousCalls, 1);
      expect(commands.playPauseCalls, 1);
      expect(commands.nextCalls, 1);
    });

    testWidgets('respects disabled previous/next capabilities', (tester) async {
      final state = _playingState(canGoPrevious: false, canGoNext: false);
      final commands = _FakeMediaCommands(state);
      await _pumpCard(tester, playback: state, commands: commands);

      await tester.tap(find.byTooltip('Previous'));
      await tester.tap(find.byTooltip('Next'));
      await tester.pump();

      expect(commands.previousCalls, 0);
      expect(commands.nextCalls, 0);
    });

    testWidgets(
      'tapping bottom progress bar commits seek via mediaSeekHookProvider',
      (tester) async {
        Duration? sought;
        final state = _playingState(
          length: const Duration(seconds: 200),
          position: const Duration(seconds: 40),
        );
        final commands = _FakeMediaCommands(state);
        await _pumpCard(
          tester,
          playback: state,
          commands: commands,
          onSeek: (target) => sought = target,
        );

        final cardRect = tester.getRect(find.byType(GlassBox));
        final progressLeft = cardRect.left + MediaCardMetrics.progressInset;
        final progressWidth =
            cardRect.width - MediaCardMetrics.progressInset * 2;
        await tester.tapAt(
          Offset(progressLeft + progressWidth * 0.5, cardRect.bottom - 8),
        );
        await tester.pump();

        expect(sought, isNotNull);
        expect(sought!.inSeconds, closeTo(100, 3));
      },
    );

    testWidgets('hover reveals dismiss and next track restores card', (
      tester,
    ) async {
      final initial = _playingState(title: 'First Track');
      final commands = _FakeMediaCommands(initial);
      late NotifierProvider<
        _MutableState<AsyncValue<MprisPlaybackState>>,
        AsyncValue<MprisPlaybackState>
      >
      mediaProv;
      late ProviderContainer container;

      await _pumpCard(
        tester,
        playback: initial,
        commands: commands,
        onReady: (mp, _, c) {
          mediaProv = mp;
          container = c;
        },
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(GlassBox)));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Hide for this track'), findsOneWidget);
      await tester.tap(find.byTooltip('Hide for this track'));
      await tester.pump();
      expect(find.byType(GlassBox), findsNothing);

      // Advancing to a new track brings the card back automatically.
      container
          .read(mediaProv.notifier)
          .set(AsyncData(_playingState(title: 'Second Track')));
      await tester.pump();
      expect(find.byType(GlassBox), findsOneWidget);
      expect(find.text('Second Track'), findsOneWidget);
    });

    testWidgets(
      'scroll wheel adjusts volume and horizontal scroll skips tracks',
      (tester) async {
        final state = _playingState();
        final commands = _FakeMediaCommands(state);
        late _FakeShellServices services;

        await _pumpCard(
          tester,
          playback: state,
          commands: commands,
          initialVolume: 0.5,
          onReady: (_, s, _) => services = s,
        );

        final center = tester.getCenter(find.byType(GlassBox));
        final pointer = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(pointer.hover(center));
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, -20)));
        await tester.pump();

        expect(services.beginVolumeCalls, 1);
        expect(services.setVolumeValues.single, closeTo(0.55, 1e-6));
        expect(services.commitVolumeValues.single, closeTo(0.55, 1e-6));
        expect(find.text('55%'), findsOneWidget);

        await tester.sendEventToBinding(pointer.scroll(const Offset(40, 0)));
        await tester.pump();
        expect(commands.nextCalls, 1);
        // Let the 950 ms volume badge timer finish cleanly.
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });
}
