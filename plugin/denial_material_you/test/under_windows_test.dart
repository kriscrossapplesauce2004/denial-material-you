import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_material_you/src/desktop/under_windows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Shell extends ShellController {
  @override
  ShellState build() => _with(const []);

  void show(List<DenialWindow> windows) => state = _with(windows);

  static ShellState _with(List<DenialWindow> windows) =>
      ShellState(windows: windows, windowSnapshotSequence: 1, locked: false);
}

DenialWindow _window(Rect at, {int workspace = 1}) => DenialWindow(
  objectId: 1,
  objectKind: 'xdg',
  surfaceId: 1,
  windowId: 1,
  textureId: 1,
  title: 'Terminal',
  appId: 'terminal',
  width: at.width.round(),
  height: at.height.round(),
  surfaceX: 0,
  surfaceY: 0,
  surfaceWidth: at.width,
  surfaceHeight: at.height,
  textureSourceX: 0,
  textureSourceY: 0,
  textureSourceWidth: at.width,
  textureSourceHeight: at.height,
  geometryX: at.left,
  geometryY: at.top,
  geometryWidth: at.width,
  geometryHeight: at.height,
  monitorId: 1,
  workspaceId: workspace,
  transform: 0,
  scale120: 120,
);

ShellSurfaceEnvironment _environment({bool desktopVisible = false}) =>
    ShellSurfaceEnvironment(
      output: const DisplayOutput(
        monitorId: 1,
        name: 'DP-1',
        logicalRect: Rect.fromLTWH(1000, 0, 800, 600),
        pixelSize: Size(800, 600),
        scale: 1,
        refreshRate: 60,
      ),
      workArea: const Rect.fromLTWH(1000, 0, 800, 600),
      isMainOutput: true,
      workspaceId: 1,
      fullscreen: false,
      overview: false,
      desktopVisible: desktopVisible,
      wallpaperSelectorVisible: false,
      locked: false,
      settings: ShellSettings(),
      defaultOutputSelected: true,
    );

void main() {
  testWidgets('hides only while a window here is over it', (tester) async {
    late _Shell shell;
    var desktopVisible = false;
    late StateSetter rebuild;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shellControllerProvider.overrideWith(() => shell = _Shell()),
        ],
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return WindowCover(
                environment: _environment(desktopVisible: desktopVisible),
                origin: const Offset(1020, 20),
                child: const UnderWindows(
                  rect: Rect.fromLTWH(80, 80, 100, 100),
                  child: Text('icon'),
                ),
              );
            },
          ),
        ),
      ),
    );
    Future<double> after(List<DenialWindow> windows) async {
      shell.show(windows);
      await tester.pumpAndSettle();
      return tester
          .widget<FadeTransition>(
            find.descendant(
              of: find.byType(UnderWindows),
              matching: find.byType(FadeTransition),
            ),
          )
          .opacity
          .value;
    }

    // The icon is at 1100, 100 in the scene.
    const over = Rect.fromLTWH(1050, 50, 400, 400);
    expect(await after([]), 1);
    expect(await after([_window(over)]), 0);
    expect(await after([_window(over.shift(const Offset(140, 0)))]), 1);
    expect(await after([_window(over, workspace: 2)]), 1);
    rebuild(() => desktopVisible = true);
    expect(await after([_window(over)]), 1);
  });
}
