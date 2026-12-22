import 'dart:io';

import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/state.dart' show denialBridgeProvider;
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/desktop/desktop_icons.dart';
import 'package:denial_material_you/src/desktop/desktop_items.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

const _area = Size(960, 720);

class _Bridge implements DenialBridge {
  @override
  late final shellDrops = DenialBridge().shellDrops;

  final launched = <List<String>>[];

  @override
  bool launchApplication(List<String> argv, {int? launchRequestId}) {
    launched.add(argv);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final _applications = Provider<List<LaunchableApplication>>(
  (ref) => [
    for (final name in ['Maps', 'Mail', 'Music'])
      LaunchableApplication(
        id: name.toLowerCase(),
        appId: 'test.$name',
        name: name,
        windowAppIds: const [],
      ),
  ],
);

class _Services implements ShellServices {
  final launched = <String>[];

  @override
  ProviderListenable<List<LaunchableApplication>> get applications =>
      _applications;

  @override
  Future<bool> launchApplication(String id, {int? monitorId}) async {
    launched.add(id);
    return true;
  }

  @override
  Widget buildApplicationIcon(BuildContext context, String appId) =>
      ColoredBox(color: Colors.primaries[appId.length % 18]);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Preferences extends MaterialYouPreferencesController {
  @override
  MaterialYouPreferences build() => const MaterialYouPreferences();
}

class _Items extends DesktopItemsController {
  _Items(this.initial);

  final DesktopItemsState initial;

  @override
  DesktopItemsState build() {
    super.build();
    return initial;
  }
}

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('desktop-icons'));
  tearDown(() => temp.deleteSync(recursive: true));

  File put(String path, [String text = 'x']) => File('${temp.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  ProviderContainer files() {
    Directory('${temp.path}/Desktop').createSync();
    Directory('${temp.path}/Downloads').createSync();
    final container = ProviderContainer(
      overrides: [
        denialBridgeProvider.overrideWithValue(_Bridge()),
        desktopFoldersProvider.overrideWithValue(
          DesktopFolders(
            desktop: '${temp.path}/Desktop',
            arrivals: ['${temp.path}/Downloads'],
          ),
        ),
        desktopArrangementStoreProvider.overrideWithValue(
          DesktopArrangementStore(File('${temp.path}/desktop.json')),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(desktopItemsProvider, (_, _) {});
    return container;
  }

  group('wiggling', () {
    bool shake(List<double> xs, {int step = 50}) {
      final detector = WiggleDetector();
      var hit = false;
      for (final (i, x) in xs.indexed) {
        hit |= detector.add(x, Duration(milliseconds: i * step));
      }
      return hit;
    }

    test('is quick turns from side to side', () {
      expect(shake([0, 40, 0, 40, 0]), isTrue);
    });

    test('is not a slow one, a small one or a long move', () {
      expect(shake([0, 40, 0, 40, 0], step: 400), isFalse);
      expect(shake([0, 8, 0, 8, 0, 8, 0]), isFalse);
      expect(shake([for (var i = 0; i < 40; i++) i * 20.0]), isFalse);
    });
  });

  group('the grid', () {
    final grid = DesktopGrid(_area);
    const a = DesktopAppIcon('a');
    const b = DesktopAppIcon('b');

    test('goes down from the top right, around what is there', () {
      expect((grid.columns, grid.rows), (10, 6));
      expect(grid.place([a, b], {}, []), {
        'app:a': (column: 0, row: 0),
        'app:b': (column: 0, row: 1),
      });
      final widget = grid.rectOf((column: 0, row: 0));
      expect(grid.place([a], {}, [widget])['app:a'], (column: 0, row: 1));
    });

    test('keeps places, and steps aside for one that is taken', () {
      const mine = (column: 4, row: 2);
      expect(grid.place([b, a], {'app:a': mine}, [])['app:a'], mine);
      final moved = grid.place([a], {'app:a': mine}, [grid.rectOf(mine)]);
      expect(moved['app:a'], isNot(mine));
      // From a larger screen.
      expect(grid.place([a], {'app:a': (column: 40, row: 2)}, [])['app:a'], (
        column: 0,
        row: 0,
      ));
    });

    test('leaves out what has no room, and lands arrivals below', () {
      final many = [for (var i = 0; i < 70; i++) DesktopAppIcon('$i')];
      expect(grid.place(many, {}, []), hasLength(60));
      final landed = DesktopFile('/d/x', landed: DateTime(2026));
      expect(grid.place([landed], {}, [])[landed.id], (column: 9, row: 5));
    });

    test('finds a cell from a point', () {
      for (final cell in [(column: 0, row: 0), (column: 7, row: 3)]) {
        expect(grid.cellAt(grid.rectOf(cell).center), cell);
      }
    });
  });

  test('names never clash', () {
    final taken = {'a.txt', 'a (2).txt', 'b.tar.gz', '.env'};
    expect(freeName('a.txt', taken.contains), 'a (3).txt');
    expect(freeName('b.tar.gz', taken.contains), 'b (2).tar.gz');
    expect(freeName('.env', taken.contains), '.env (2)');
    expect(freeName('c', taken.contains), 'c');
  });

  test('folders come from the user’s settings', () {
    put('.config/user-dirs.dirs', '''
XDG_DESKTOP_DIR="\$HOME/Bureau"
XDG_DOWNLOAD_DIR="\$HOME/"
XDG_PICTURES_DIR="/mnt/pics"
''');
    final folders = DesktopFolders.read({'HOME': temp.path});
    expect(folders.desktop, '${temp.path}/Bureau');
    expect(folders.arrivals, ['/mnt/pics/Screenshots']);
  });

  test('the arrangement survives a round trip and a bad file', () {
    const arrangement = DesktopArrangement(
      arrivals: false,
      apps: ['a'],
      folders: [
        DesktopAppFolder('1', 'Play', ['b', 'c']),
      ],
      cells: {'app:a': (column: 2, row: 3)},
    );
    final back = DesktopArrangement.fromJson(arrangement.toJson());
    expect(back.toJson(), arrangement.toJson());
    expect(
      DesktopArrangement.fromJson({
        'apps': [1, 'a', 'a', ''],
        'folders': [
          3,
          {'id': 'x'},
        ],
        'cells': {
          'k': [-1, 2],
        },
      }).toJson(),
      const DesktopArrangement(apps: ['a']).toJson(),
    );
  });

  group('files', () {
    test('new ones start empty or from a template', () async {
      final container = files();
      final template = put('Templates/letter.odt', 'Dear');
      final controller = container.read(desktopItemsProvider.notifier);
      expect(await controller.newFile(), 'New text file.txt');
      expect(await controller.newFile(), 'New text file (2).txt');
      expect(await controller.newFile(template: template.path), 'letter.odt');
      expect(
        File('${temp.path}/Desktop/letter.odt').readAsStringSync(),
        'Dear',
      );
    });

    test('are read, renamed, gathered and moved without loss', () async {
      final container = files();
      put('Desktop/b.txt', 'b');
      put('Desktop/a.txt', 'a');
      put('Desktop/.hidden');
      put('Desktop/half.zip.part');
      Directory('${temp.path}/Desktop/Work').createSync();
      final items = container.read(desktopItemsProvider.notifier);
      await items.loaded;
      List<String> names() => [
        for (final file in container.read(desktopItemsProvider).files)
          file.name,
      ];
      DesktopFile file(String name) => container
          .read(desktopItemsProvider)
          .files
          .firstWhere((file) => file.name == name);
      expect(names(), ['Work', 'a.txt', 'b.txt']);

      items.place({'file:a.txt': (column: 3, row: 1)});
      expect(await items.rename(file('a.txt'), 'b.txt'), isFalse);
      expect(await items.rename(file('a.txt'), '../x'), isFalse);
      expect(await items.rename(file('a.txt'), 'c.txt'), isTrue);
      expect(names(), ['Work', 'b.txt', 'c.txt']);
      expect(
        container.read(desktopItemsProvider).arrangement.cells['file:c.txt'],
        (column: 3, row: 1),
      );

      put('Desktop/Work/b.txt', 'old');
      await items.moveInto(file('Work'), [file('b.txt')]);
      expect(names(), ['Work', 'c.txt']);
      final work = '${temp.path}/Desktop/Work';
      expect(File('$work/b.txt').readAsStringSync(), 'old');
      expect(File('$work/b (2).txt').readAsStringSync(), 'b');

      expect(await items.gather([file('c.txt')]), 'New folder');
      expect(
        File('${temp.path}/Desktop/New folder/c.txt').existsSync(),
        isTrue,
      );
    });

    test('zip and extract', () async {
      final container = files();
      put('Desktop/-a.txt', 'dash');
      put('Desktop/b.txt', 'b');
      final items = container.read(desktopItemsProvider.notifier);
      await items.loaded;
      await items.compress(container.read(desktopItemsProvider).files);
      final zip = container
          .read(desktopItemsProvider)
          .files
          .firstWhere((file) => file.name == 'Archive.zip');
      await items.extract(zip);
      expect(
        File('${temp.path}/Desktop/Archive/-a.txt').readAsStringSync(),
        'dash',
      );
      final broken = DesktopFile(put('Desktop/broken.zip', 'no').path);
      await items.extract(broken);
      expect(container.read(desktopItemsProvider).notice, contains('broken'));
      expect(Directory('${temp.path}/Desktop/broken').existsSync(), isFalse);
    });

    test('that are downloaded land, and can be kept', () async {
      final container = files();
      put('Downloads/old.txt');
      final items = container.read(desktopItemsProvider.notifier);
      await items.loaded;
      List<DesktopFile> landed() => container.read(desktopItemsProvider).landed;

      // As Firefox does: the name first, the data beside it, then a move.
      put('Downloads/new.pdf', '');
      final part = put('Downloads/new.pdf.part', 'data');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(landed(), isEmpty);
      part.renameSync('${temp.path}/Downloads/new.pdf');
      await Future<void>.delayed(const Duration(milliseconds: 1800));
      expect(landed().map((file) => file.name), ['new.pdf']);

      await items.keep(landed().single, cell: (column: 2, row: 2));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(landed(), isEmpty);
      expect(File('${temp.path}/Desktop/new.pdf').existsSync(), isTrue);
      expect(File('${temp.path}/Downloads/old.txt').existsSync(), isTrue);
    });
  });

  test('apps make folders, and a folder of one is the app again', () async {
    final container = files();
    final items = container.read(desktopItemsProvider.notifier);
    await items.loaded;
    DesktopArrangement now() =>
        container.read(desktopItemsProvider).arrangement;
    const cell = (column: 1, row: 1);
    items
      ..addApp('maps')
      ..addApp('mail')
      ..addApp('music')
      ..combine('maps', const DesktopAppIcon('mail'), cell);
    expect(now().apps, ['music']);
    expect(now().folders.single.apps, ['mail', 'maps']);
    expect(now().cells['folder:1'], cell);
    items.combine('music', now().folders.single, cell);
    expect(now().folders.single.apps, ['mail', 'maps', 'music']);
    items
      ..takeOut('music')
      ..takeOut('mail');
    expect(now().folders, isEmpty);
    expect(now().apps, unorderedEquals(['maps', 'mail', 'music']));
    expect(now().cells['app:maps'], cell);
  });

  group('the desktop', () {
    late _Bridge bridge;
    late _Services services;
    late ProviderContainer container;

    Future<void> pump(WidgetTester tester, DesktopItemsState state) async {
      tester.view
        ..physicalSize = _area
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      bridge = _Bridge();
      services = _Services();
      container = ProviderContainer(
        overrides: [
          denialBridgeProvider.overrideWithValue(bridge),
          desktopFoldersProvider.overrideWithValue(const DesktopFolders()),
          desktopArrangementStoreProvider.overrideWithValue(null),
          desktopItemsProvider.overrideWith(() => _Items(state)),
          materialYouPreferencesProvider.overrideWith(_Preferences.new),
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
            home: ShellTheme(
              data: const ShellThemeData(colors: ShellColorScheme.dark),
              child: MaterialYouScope(
                child: DesktopIcons(
                  services: services,
                  monitorId: 1,
                  taken: const [],
                  onAddWidgets: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    const apps = DesktopItemsState(
      arrangement: DesktopArrangement(apps: ['maps', 'mail', 'gone']),
    );
    Offset at(WidgetTester tester, String name) =>
        tester.getCenter(find.byKey(ValueKey('app:$name')));

    testWidgets('opens on a double click, or one tap of a finger', (t) async {
      await pump(t, apps);
      expect(find.text('Maps'), findsOneWidget);
      expect(find.byType(DesktopIconTile), findsNWidgets(2));
      await t.tapAt(at(t, 'maps'), kind: PointerDeviceKind.mouse);
      await t.pump(const Duration(milliseconds: 100));
      expect(services.launched, isEmpty);
      await t.tapAt(at(t, 'maps'), kind: PointerDeviceKind.mouse);
      expect(services.launched, ['maps']);
      await t.tapAt(at(t, 'mail'));
      expect(services.launched, ['maps', 'mail']);
      await t.pumpAndSettle();
    });

    testWidgets('a drag moves an app, or puts two in a folder', (t) async {
      await pump(t, apps);
      Future<void> drag(Offset from, Offset to) async {
        final mouse = await t.startGesture(from, kind: PointerDeviceKind.mouse);
        for (var i = 1; i <= 5; i++) {
          await mouse.moveTo(Offset.lerp(from, to, i / 5)!);
          await t.pump(const Duration(milliseconds: 16));
        }
        await mouse.up();
        await t.pumpAndSettle();
      }

      await drag(at(t, 'maps'), const Offset(240, 300));
      expect(at(t, 'maps'), const Offset(240, 300));
      await drag(at(t, 'maps'), at(t, 'mail'));
      final folder = container
          .read(desktopItemsProvider)
          .arrangement
          .folders
          .single;
      expect(folder.apps, ['mail', 'maps']);

      await t.tap(find.byKey(const ValueKey('folder:1')));
      await t.pumpAndSettle();
      expect(find.text('Mail'), findsOneWidget);
      await t.tap(find.text('Apps').last);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Work');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(
        container.read(desktopItemsProvider).arrangement.folders.single.name,
        'Work',
      );
      await t.tap(find.text('Mail'));
      await t.pumpAndSettle();
      expect(services.launched, ['mail']);
      expect(find.text('Mail'), findsNothing);
    });

    testWidgets('a wiggle offers what fits the file', (t) async {
      final zip = put('Desktop/trip.zip');
      await pump(t, DesktopItemsState(files: [DesktopFile(zip.path)]));
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      final on = t.getCenter(find.byType(DesktopIconTile));
      await mouse.addPointer(location: on);
      addTearDown(mouse.removePointer);
      var time = Duration.zero;
      for (final dx in [30.0, -30.0, 30.0, -30.0, 30.0, 0.0]) {
        time += const Duration(milliseconds: 60);
        await mouse.moveTo(on + Offset(dx, 0), timeStamp: time);
        await t.pump(const Duration(milliseconds: 60));
      }
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Extract'), findsOneWidget);
      expect(find.text('Use as wallpaper'), findsNothing);
      await t.tap(find.text('Open'));
      await t.pump();
      expect(bridge.launched, [
        ['xdg-open', zip.path],
      ]);
      await t.pumpAndSettle();
      expect(find.text('Extract'), findsNothing);
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('it goes by itself when nothing is picked', (t) async {
      await pump(t, apps);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      const on = Offset(300, 400);
      await mouse.addPointer(location: on);
      addTearDown(mouse.removePointer);
      for (var i = 0; i < 6; i++) {
        await mouse.moveTo(
          on + Offset(i.isEven ? 40 : 0, 0),
          timeStamp: Duration(milliseconds: 60 * i),
        );
      }
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Tidy up'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('Tidy up'), findsNothing);
    });

    testWidgets('right click has a menu for icons and for the desktop', (
      t,
    ) async {
      await pump(t, apps);
      await t.tapAt(at(t, 'maps'), buttons: kSecondaryButton);
      await t.pumpAndSettle();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(find.text('Maps'), findsNothing);
      await t.tapAt(const Offset(200, 200), buttons: kSecondaryButton);
      await t.pumpAndSettle();
      expect(find.text('Wallpaper'), findsOneWidget);
      await t.tap(find.text('Desktop icons'));
      await t.pumpAndSettle();
      expect(find.byType(DesktopIconTile), findsNothing);
    });

    testWidgets('a file can be sorted, copied and made', (t) async {
      final old = put('Desktop/a.txt');
      old.setLastModifiedSync(DateTime(2020));
      final fresh = put('Desktop/b.txt');
      await pump(
        t,
        DesktopItemsState(
          files: [DesktopFile(old.path), DesktopFile(fresh.path)],
        ),
      );
      final controller = container.read(desktopItemsProvider.notifier);
      final order = await t.runAsync(
        () => controller.sorted(DesktopSort.newest),
      );
      expect(
        [for (final item in order!) item.id],
        ['file:b.txt', 'file:a.txt'],
      );

      await t.tapAt(
        t.getCenter(find.byType(DesktopIconTile).first),
        buttons: kSecondaryButton,
      );
      await t.pumpAndSettle();
      expect(find.textContaining('TXT · '), findsOneWidget);
      expect(find.text('Copy path'), findsOneWidget);
      await t.tap(find.text('Rename'));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();

      await t.runAsync(() async {
        await controller.duplicate([DesktopFile(old.path)]);
      });
      final parent = old.parent.path;
      final names = [
        for (final file in old.parent.listSync())
          file.path.substring(parent.length + 1),
      ];
      expect(names, unorderedEquals(['a.txt', 'a (2).txt', 'b.txt']));
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('a band selects, and a click on nothing lets go', (t) async {
      await pump(t, apps);
      final mouse = await t.startGesture(
        const Offset(600, 500),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(const Offset(700, 300));
      await mouse.moveTo(const Offset(950, 5));
      await t.pump();
      int selected() => t
          .widgetList<DesktopIconTile>(find.byType(DesktopIconTile))
          .where((tile) => tile.selected)
          .length;
      expect(selected(), 2);
      await mouse.up();
      await t.tapAt(const Offset(200, 200), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(selected(), 0);
    });
  });
}
