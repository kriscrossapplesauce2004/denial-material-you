import 'dart:io';

import 'package:denial_material_you/src/apps/file_types.dart';
import 'package:denial_material_you/src/launcher/launcher_files.dart';
import 'package:denial_material_you/src/launcher/launcher_math.dart';
import 'package:denial_material_you/src/launcher/launcher_memory.dart';
import 'package:denial_material_you/src/omnibox/omnibox_fzy.dart';
import 'package:denial_material_you/src/omnibox/omnibox_models.dart';
import 'package:denial_material_you/src/omnibox/omnibox_router.dart';
import 'package:test/test.dart';

const _apps = [
  OmniboxAppItem(
    id: 'desktop:firefox',
    name: 'Firefox',
    searchableText: 'firefox web browser internet',
    shortcuts: [
      (id: 'new-window', name: 'New Window'),
      (id: 'private', name: 'New Private Window'),
    ],
  ),
  OmniboxAppItem(id: 'desktop:files', name: 'Files', searchableText: 'folders'),
  OmniboxAppItem(id: 'desktop:calendar', name: 'Calendar'),
  OmniboxAppItem(id: 'desktop:calculator', name: 'Calculator'),
];

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('launcher'));
  tearDown(() => temp.deleteSync(recursive: true));

  List<OmniboxResult> ask(
    String query, {
    OmniboxRouter? router,
    List<OmniboxWindowItem> windows = const [],
  }) => (router ?? OmniboxRouter())
      .query(query, apps: _apps, windows: windows)
      .results;

  group('search', () {
    test('Enter opens the app, not a window that mentions it', () {
      final results = ask(
        'fire',
        windows: const [
          OmniboxWindowItem(
            windowId: 1,
            appId: 'mpv',
            title: 'Cozy fireplace 10 hours',
          ),
        ],
      );
      expect(results.first.title, 'Firefox');
      expect(results[1].kind, OmniboxResultKind.window);
    });

    test('finds a window by the name of its app', () {
      final hit = ask(
        'files',
        windows: const [
          OmniboxWindowItem(
            windowId: 1,
            appId: 'org.gnome.Nautilus',
            appName: 'Files',
            title: 'Holiday',
          ),
        ],
      ).firstWhere((r) => r.kind == OmniboxResultKind.window);
      expect(hit.title, 'Holiday');
      expect(hit.subtitle, 'Files');
    });

    test('a window named better comes first', () {
      final results = ask(
        'fireplace',
        windows: const [
          OmniboxWindowItem(windowId: 1, appId: 'mpv', title: 'Fireplace'),
        ],
      );
      expect(results.first.kind, OmniboxResultKind.window);
    });

    test('forgives slips, but not nonsense', () {
      expect(ask('fierfox').first.title, 'Firefox');
      expect(ask('calcualtor').first.title, 'Calculator');
      expect(ask('calandar').first.title, 'Calendar');
      expect(ask('zzzzzz').single.kind, OmniboxResultKind.web);
    });

    test('finds what an app can do', () {
      final hit = ask('private').first;
      expect(hit.kind, OmniboxResultKind.shortcut);
      expect((hit.app!.name, hit.shortcutId), ('Firefox', 'private'));
      expect(ask('firefox private').first.shortcutId, 'private');
      // The app's own name does not bury it in its shortcuts.
      expect(
        ask('firefox').where((r) => r.kind == OmniboxResultKind.shortcut),
        isEmpty,
      );
    });

    test('settings are found by what they do', () {
      expect(ask('wifi').first.command!.id, 'settings.wifi');
      expect(ask('screenshot').first.command!.id, 'capture.screenshot');
    });

    test('results of a kind stay together, the web last', () {
      final kinds = [for (final r in ask('cal')) r.kind];
      expect(kinds.last, OmniboxResultKind.web);
      final runs = <OmniboxResultKind>[];
      for (final kind in kinds) {
        if (runs.isEmpty || runs.last != kind) runs.add(kind);
      }
      expect(runs.toSet().length, runs.length);
    });
  });

  group('files', () {
    test('are found by name, without hidden or built ones', () async {
      for (final path in [
        'Documents/taxes 2026.pdf',
        'Documents/deep/er/recipe.md',
        '.secret/taxes key.txt',
        'code/node_modules/taxes.js',
      ]) {
        File('${temp.path}/$path').createSync(recursive: true);
      }
      Link('${temp.path}/loop').createSync(temp.path);
      final router = OmniboxRouter();
      await LauncherFiles(root: temp.path).refresh(router);
      final hits = [
        for (final r in ask('taxes', router: router)) ?r.file?.name,
      ];
      expect(hits, ['taxes 2026.pdf']);
      expect(
        ask('recipe', router: router).first.file!.parentPath,
        '${temp.path}/Documents/deep/er',
      );
    });

    test('are read again only after a while', () async {
      final router = OmniboxRouter();
      final files = LauncherFiles(root: temp.path);
      final start = DateTime(2026);
      await files.refresh(router, now: start);
      File('${temp.path}/later.txt').createSync();
      await files.refresh(router, now: start.add(const Duration(minutes: 1)));
      expect(router.fileIndex.length, 0);
      await files.refresh(router, now: start.add(const Duration(minutes: 5)));
      expect(router.fileIndex.length, 1);
    });
  });

  group('memory', () {
    test('survives a restart, and a broken file', () async {
      final file = File('${temp.path}/state/launcher.json');
      final store = OmniboxFrecencyStore()..recordUse('app:a');
      LauncherMemory(file).save(store.snapshot(), ['🌮']);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final known = await LauncherMemory(file).read();
      expect(known.emoji, ['🌮']);
      final next = OmniboxFrecencyStore()..restore(known.used);
      expect(next.scoreFor('app:a'), closeTo(1, 0.01));

      file.writeAsStringSync('{"used": 3');
      expect((await LauncherMemory(file).read()).used, isEmpty);
    });

    test('suggests a whole row or nothing', () {
      final apps = [for (var i = 0; i < 20; i++) 'app$i'];
      double used(String id) => id == 'app7' ? 3 : (id == 'app9' ? 1 : 0);
      expect(
        suggestedApps(
          apps,
          scoreOf: used,
          recent: ['gone', 'app9', 'app2'],
          count: 3,
        ),
        ['app7', 'app9', 'app2'],
      );
      expect(
        suggestedApps(apps, scoreOf: used, recent: const [], count: 6),
        isEmpty,
      );
    });
  });

  group('files and apps', () {
    test('types come from the entry itself, not its shortcuts', () {
      expect(
        mimeTypesOf(
          '[Desktop Entry]\nName=X\nMimeType=image/png;Text/Plain;\n'
          '[Desktop Action a]\nMimeType=video/mp4;\n',
        ),
        {'image/png', 'text/plain'},
      );
      expect(mimeTypesOf('[Desktop Entry]\nName=X\n'), isEmpty);
    });

    test('a text editor opens code, not pictures', () {
      const editor = {'text/plain'};
      expect(opensType(editor, 'text/x-python'), isTrue);
      expect(opensType(editor, 'application/json'), isTrue);
      expect(opensType(editor, 'image/png'), isFalse);
      expect(opensType(const {'image/*'}, 'image/png'), isTrue);
    });

    test('a command loses its field codes; a quoted one is left alone', () {
      expect(plainCommand('foot --server %U'), ['foot', '--server']);
      expect(plainCommand('sh -c "foot"'), isNull);
    });

    test('sizes and times read like a person wrote them', () {
      expect(fileSizeLabel(1), '1 byte');
      expect(fileSizeLabel(1234567), '1.2 MB');
      expect(fileSizeLabel(999999), '1.0 MB');
      final now = DateTime(2026, 12, 22, 12);
      expect(agoLabel(now.subtract(const Duration(hours: 3)), now), '3 h ago');
      expect(agoLabel(DateTime(2026, 5, 4), now), 'May 4, 2026');
    });
  });
}
