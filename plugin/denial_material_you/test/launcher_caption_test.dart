import 'package:denial_material_you/src/caption/snap_layout_math.dart';
import 'package:denial_material_you/src/launcher/launcher_math.dart';
import 'package:test/test.dart';

void main() {
  group('launcher search and ranking', () {
    const apps = <LauncherEntry>[
      LauncherEntry(
        id: 'org.denial.files',
        name: 'Files',
        searchableText: 'files manager folders',
      ),
      LauncherEntry(
        id: 'org.denial.browser',
        name: 'Aurora Browser',
        searchableText: 'aurora web internet',
      ),
      LauncherEntry(
        id: 'org.denial.terminal',
        name: 'Terminal',
        searchableText: 'shell console cli bash',
      ),
      LauncherEntry(
        id: 'org.denial.notes',
        name: 'Quick Note Pad',
        searchableText: 'quick note pad markdown',
      ),
      LauncherEntry(
        id: 'org.denial.note',
        name: 'Notes',
        searchableText: 'notes editor memo',
      ),
      LauncherEntry(
        id: 'org.denial.sevenzip',
        name: '7-Zip',
        searchableText: 'archive zip extract',
      ),
    ];

    List<LauncherEntry> search(List<LauncherEntry> items, String query) =>
        searchLauncherEntries(
          items,
          query,
          nameOf: (a) => a.name,
          searchableTextOf: (a) => a.searchableText,
        );

    test('returns original catalog for empty or whitespace queries', () {
      expect(search(apps, ''), same(apps));
      expect(search(apps, '   \t\n '), same(apps));
    });

    test('ranks start-of-name before substring and metadata matches', () {
      final results = search(apps, 'note');
      expect(results.map((e) => e.id).toList(), <String>[
        'org.denial.note',
        'org.denial.notes',
      ]);
    });

    test(
      'requires all whitespace tokens across name and searchable metadata',
      () {
        final results = search(apps, 'console bash');
        expect(results.single.id, 'org.denial.terminal');
        expect(search(apps, 'console missing'), isEmpty);
      },
    );
  });

  group(
    'launcher directory, 5-col grid, suggestions, footer, and navigation',
    () {
      const apps = <LauncherEntry>[
        LauncherEntry(id: '1', name: 'Terminal', searchableText: 'term'),
        LauncherEntry(id: '2', name: 'aurora', searchableText: 'web'),
        LauncherEntry(id: '3', name: 'Files', searchableText: 'files'),
        LauncherEntry(id: '4', name: '90s Synth', searchableText: 'audio'),
        LauncherEntry(id: '5', name: 'Alpha', searchableText: 'alpha'),
        LauncherEntry(id: '6', name: '', searchableText: 'unnamed'),
      ];

      test(
        'groupAlphabetically buckets A-Z case-insensitively and puts # last',
        () {
          final grouped = groupAlphabetically(apps, nameOf: (a) => a.name);
          expect(grouped.keys.toList(), <String>['A', 'F', 'T', '#']);
          expect(grouped['A']!.map((a) => a.name).toList(), <String>[
            'Alpha',
            'aurora',
          ]);
          expect(grouped['#']!.map((a) => a.id).toList(), <String>['6', '4']);
        },
      );

      test('launcherGridColumns gives 5 columns for 496 px Converge popup and scales for fullscreen', () {
        expect(launcherGridColumns(300, fullScreen: false), 3);
        expect(launcherGridColumns(380, fullScreen: false), 4);
        expect(launcherGridColumns(468, fullScreen: false), 5);
        expect(launcherGridColumns(760, fullScreen: true), 6);
        expect(launcherGridColumns(1000, fullScreen: true), 8);
      });

      test(
        'launcherDrawerBounds targets 546 px Converge popup and clamps safely',
        () {
          final compact = launcherDrawerBounds(
            screenWidth: 1440,
            screenHeight: 900,
            barHeight: 36,
            fullScreen: false,
          );
          expect(compact.width, 546);
          expect(compact.height, 660);

          final full = launcherDrawerBounds(
            screenWidth: 1920,
            screenHeight: 1080,
            barHeight: 44,
            fullScreen: true,
          );
          expect(full.width, 1904);
          expect(full.height, 1020);

          final small = launcherDrawerBounds(
            screenWidth: 320,
            screenHeight: 400,
            barHeight: 36,
            fullScreen: false,
          );
          expect(small.width, 320);
          expect(small.height, 380);
        },
      );

      test(
        'selectPinnedShelfApps prioritizes pinned apps then fills cleanly',
        () {
          final shelf = selectPinnedShelfApps(
            pinned: <LauncherEntry>[apps[2]],
            all: apps,
            idOf: (a) => a.id,
            maxCount: 4,
          );
          expect(shelf.map((a) => a.id).toList(), <String>['3', '1', '2', '4']);
        },
      );

      test('selectRecentSectionApps uses real recents first and falls back to overflow', () {
        final withRecent = selectRecentSectionApps(
          recent: <LauncherEntry>[apps[0], apps[4]],
          all: apps,
          pinnedShelfIds: const <String>{'1', '2'},
          idOf: (a) => a.id,
        );
        expect(withRecent.map((a) => a.id).toList(), <String>['1', '5']);

        final overflow = selectRecentSectionApps(
          recent: const <LauncherEntry>[],
          all: apps,
          pinnedShelfIds: const <String>{'1', '2', '3'},
          idOf: (a) => a.id,
        );
        expect(overflow.map((a) => a.id).toList(), <String>['4', '5', '6']);
      });

      test(
        'buildLauncherSuggestions assembles up to 4 real live contextual cards',
        () {
          final suggestions = buildLauncherSuggestions(
            media: const LauncherMediaSnapshot(
              title: 'Night Swim',
              artist: 'Lowtide',
              playing: true,
            ),
            notifications: const <LauncherNotificationSnapshot>[
              LauncherNotificationSnapshot(
                id: 7,
                title: 'Build finished',
                body: 'All checks green',
                appName: 'Terminal',
                desktopEntry: 'org.denial.terminal',
              ),
            ],
            runningWindows: const <LauncherWindowSnapshot>[
              LauncherWindowSnapshot(
                windowId: 10,
                appId: 'org.denial.files',
                title: 'Files',
              ),
            ],
            recentApps: const <LauncherEntry>[
              LauncherEntry(
                id: 'org.denial.notes',
                name: 'Notes',
                searchableText: 'notes',
              ),
            ],
            settingsApp: const LauncherEntry(
              id: 'org.denial.settings',
              name: 'Settings',
              searchableText: 'settings',
            ),
          );
          expect(suggestions, hasLength(4));
          expect(suggestions[0].kind, LauncherSuggestionKind.media);
          expect(suggestions[0].title, 'Playing Night Swim');
          expect(suggestions[0].subtitle, 'Lowtide');
          expect(suggestions[1].kind, LauncherSuggestionKind.notification);
          expect(suggestions[2].kind, LauncherSuggestionKind.runningWindow);
          expect(suggestions[3].kind, LauncherSuggestionKind.recentApp);

          final empty = buildLauncherSuggestions();
          expect(empty, isEmpty);
        },
      );

      test('moveGridSelection navigates 2D grids and clamps cleanly', () {
        expect(
          moveGridSelection(current: 0, count: 10, columns: 5, dx: 0, dy: 1),
          5,
        );
        expect(
          moveGridSelection(current: 5, count: 10, columns: 5, dx: 1, dy: 0),
          6,
        );
        expect(
          moveGridSelection(current: 0, count: 10, columns: 5, dx: -1, dy: -1),
          0,
        );
        expect(
          moveGridSelection(current: 8, count: 10, columns: 5, dx: 0, dy: 1),
          9,
        );
      });

      test('formats footer date and clock cleanly', () {
        final dt = DateTime(2026, 11, 21, 9, 4);
        expect(formatLauncherFooterDate(dt), 'Saturday, 21 Nov');
        expect(formatLauncherClock(dt), '09:04');
      });

      test(
        'togglePinnedAppIds preserves insertion order and removes duplicates',
        () {
          var pinned = togglePinnedAppIds(const <String>[], 'org.denial.files');
          pinned = togglePinnedAppIds(pinned, 'org.denial.terminal');
          expect(pinned, <String>['org.denial.files', 'org.denial.terminal']);

          pinned = togglePinnedAppIds(pinned, 'org.denial.files');
          expect(pinned, <String>['org.denial.terminal']);
        },
      );

      test('isAppRunning matches case-insensitively', () {
        const running = <String>{'org.denial.files', 'code'};
        expect(isAppRunning(running, 'org.denial.files'), isTrue);
        expect(isAppRunning(running, 'CODE'), isTrue);
        expect(isAppRunning(running, 'org.denial.notes'), isFalse);
      });
    },
  );

  group('window caption metrics & Converge 4 snap presets', () {
    test('provides all 4 Converge snap layout presets (50/50, 65/35, thirds, 2x2 quad) covering unit rect', () {
      expect(snapLayoutSpecs, hasLength(4));
      expect(snapLayoutSpecs[0].zones, hasLength(2));
      expect(snapLayoutSpecs[1].zones, hasLength(2));
      expect(snapLayoutSpecs[1].zones[0].width, closeTo(0.65, 0.0001));
      expect(snapLayoutSpecs[1].zones[1].width, closeTo(0.35, 0.0001));
      expect(snapLayoutSpecs[2].zones, hasLength(3));
      expect(snapLayoutSpecs[3].zones, hasLength(4));

      for (final preset in snapLayoutSpecs) {
        final totalArea = preset.zones.fold<double>(
          0,
          (sum, z) => sum + z.width * z.height,
        );
        expect(totalArea, closeTo(1.0, 0.002));
      }
    });

    test('computeSnapPopupBounds places below maximize and flips above near bottom', () {
      final below = computeSnapPopupBounds(
        anchorTop: 12,
        anchorBottom: 44,
        anchorRight: 780,
        screenWidth: 1280,
        screenHeight: 800,
      );
      expect(below.placedBelow, isTrue);
      expect(below.top, 50);
      expect(below.left, 780 - below.width + 24);

      final flipped = computeSnapPopupBounds(
        anchorTop: 740,
        anchorBottom: 776,
        anchorRight: 780,
        screenWidth: 1280,
        screenHeight: 800,
      );
      expect(flipped.placedBelow, isFalse);
      expect(flipped.top, 740 - flipped.height - 6);

      final clampedLeft = computeSnapPopupBounds(
        anchorTop: 12,
        anchorBottom: 44,
        anchorRight: 100,
        screenWidth: 1280,
        screenHeight: 800,
      );
      expect(clampedLeft.left, 8);
    });

    test('computeCaptionMetrics scales cleanly for pointer vs touch and maximized corners', () {
      final pointer = computeCaptionMetrics(
        touchFirst: false,
        maximized: false,
      );
      expect(pointer.controlExtent, 32);
      expect(pointer.cornerRadius, 14);
      expect(pointer.iconSize, 18);

      final touchMax = computeCaptionMetrics(touchFirst: true, maximized: true);
      expect(touchMax.controlExtent, 40);
      expect(touchMax.cornerRadius, 0);
      expect(touchMax.iconSize, 18);
    });
  });
}
