import 'dart:typed_data';

import 'package:denial_material_you/src/widgets/icon_shape.dart';
import 'package:denial_material_you/src/caption/snap_layout_math.dart';
import 'package:denial_material_you/src/caption/snap_preview_math.dart';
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

  group('launcher grid, pins and navigation', () {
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
    group('icons in round discs', () {
      const n = 48;
      Uint8List paint(int? Function(int x, int y) color) {
        final px = Uint8List(n * n * 4);
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final c = color(x, y);
            if (c == null) continue;
            final i = (y * n + x) * 4;
            px[i] = c >> 16 & 255;
            px[i + 1] = c >> 8 & 255;
            px[i + 2] = c & 255;
            px[i + 3] = 255;
          }
        }
        return px;
      }

      bool disc(int x, int y, double r) {
        final dx = x + .5 - n / 2, dy = y + .5 - n / 2;
        return dx * dx + dy * dy <= r * r;
      }

      test('squares and circles fill the disc in their own colour', () {
        final square = readIconShape(
          paint(
            (x, y) => x >= 4 && x < 44 && y >= 4 && y < 44 ? 0xDD6644 : null,
          ),
          n,
        )!;
        expect(square.fills, isTrue);
        expect(square.background, 0xFFDD6644);
        expect(square.scale * 40 / n, closeTo(1.02, 0.001));
        final circle = readIconShape(
          paint((x, y) => disc(x, y, 22) ? 0x3366CC : null),
          n,
        )!;
        expect(circle.fills, isTrue);
      });
      test('other outlines sit on white, white ones on dark', () {
        bool plus(int x, int y) => (x - 24).abs() < 6 || (y - 24).abs() < 6;
        final glyph = readIconShape(
          paint((x, y) => plus(x, y) ? 0x1A73E8 : null),
          n,
        )!;
        expect(glyph.fills, isFalse);
        expect(glyph.background, 0xFFFFFFFF);
        expect(glyph.scale, closeTo(0.64, 0.02));
        final white = readIconShape(
          paint((x, y) => plus(x, y) ? 0xFFFFFF : null),
          n,
        )!;
        expect(white.background, 0xFF202124);
      });
      test('a blank picture is not an icon yet', () {
        expect(readIconShape(Uint8List(n * n * 4), n), isNull);
      });
    });
    test('launcher sheet matches the Googlebook reference', () {
      expect(LauncherSheetMetrics.columns, 6);
      expect(LauncherSheetMetrics.width, 600);
      expect(LauncherSheetMetrics.height, 616);
      expect(
        LauncherSheetMetrics.iconSize * LauncherSheetMetrics.columns,
        lessThan(LauncherSheetMetrics.width),
      );
    });
  });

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

    test('extendedSnapLayoutSpecs covers 6 unit-area desktop layouts', () {
      expect(extendedSnapLayoutSpecs, hasLength(6));
      for (final preset in extendedSnapLayoutSpecs) {
        final totalArea = preset.zones.fold<double>(
          0,
          (sum, z) => sum + z.width * z.height,
        );
        expect(totalArea, closeTo(1.0, 0.002));
      }
    });

    test('describeSnapZone produces clear human-readable labels', () {
      expect(
        describeSnapZone(const SnapZoneFraction(0, 0, 0.5, 1)),
        'Left half · 50%',
      );
      expect(
        describeSnapZone(const SnapZoneFraction(0.5, 0, 0.5, 1)),
        'Right half · 50%',
      );
      expect(
        describeSnapZone(const SnapZoneFraction(0, 0, 0.65, 1)),
        'Left column · 65%',
      );
      expect(
        describeSnapZone(const SnapZoneFraction(0.5, 0, 0.5, 0.5)),
        'Top-right · 25%',
      );
      expect(
        describeSnapZone(const SnapZoneFraction(0, 0.5, 0.5, 0.5)),
        'Bottom-left · 25%',
      );
    });

    test('formatCaptionDocumentTitle strips redundant app name cleanly', () {
      expect(
        formatCaptionDocumentTitle(
          appName: 'Code',
          windowTitle: 'window_caption.dart — Code',
        ),
        'window_caption.dart',
      );
      expect(
        formatCaptionDocumentTitle(
          appName: 'Files',
          windowTitle: 'Files - Downloads',
        ),
        'Downloads',
      );
      expect(
        formatCaptionDocumentTitle(appName: 'Files', windowTitle: 'Files'),
        isEmpty,
      );
      expect(
        formatCaptionDocumentTitle(
          appName: 'Terminal',
          windowTitle: '~/projects',
        ),
        '~/projects',
      );
    });

    test('computeSnapGridPopupBounds clamps and flips cleanly', () {
      final below = computeSnapGridPopupBounds(
        anchorTop: 12,
        anchorBottom: 48,
        anchorRight: 900,
        screenWidth: 1440,
        screenHeight: 900,
      );
      expect(below.placedBelow, isTrue);
      expect(below.top, 54);

      final flipped = computeSnapGridPopupBounds(
        anchorTop: 820,
        anchorBottom: 856,
        anchorRight: 900,
        screenWidth: 1440,
        screenHeight: 900,
      );
      expect(flipped.placedBelow, isFalse);
      expect(flipped.top, lessThan(820));
    });

    test(
      'detectDragSnapZone triggers halves, corners, and full-top maximize',
      () {
        expect(
          detectDragSnapZone(
            cursorX: 4,
            cursorY: 540,
            screenWidth: 1920,
            screenHeight: 1080,
            barHeight: 32,
            enableTopCenterSnapBar: false,
          )?.kind,
          DragSnapZoneKind.leftHalf,
        );
        expect(
          detectDragSnapZone(
            cursorX: 1914,
            cursorY: 540,
            screenWidth: 1920,
            screenHeight: 1080,
            barHeight: 32,
            enableTopCenterSnapBar: false,
          )?.kind,
          DragSnapZoneKind.rightHalf,
        );
        expect(
          detectDragSnapZone(
            cursorX: 6,
            cursorY: 60,
            screenWidth: 1920,
            screenHeight: 1080,
            barHeight: 32,
            enableTopCenterSnapBar: false,
          )?.kind,
          DragSnapZoneKind.topLeftQuad,
        );
        expect(
          detectDragSnapZone(
            cursorX: 1916,
            cursorY: 1040,
            screenWidth: 1920,
            screenHeight: 1080,
            barHeight: 32,
            enableTopCenterSnapBar: false,
          )?.kind,
          DragSnapZoneKind.bottomRightQuad,
        );
        expect(
          detectDragSnapZone(
            cursorX: 960,
            cursorY: 36,
            screenWidth: 1920,
            screenHeight: 1080,
            barHeight: 32,
            enableTopCenterSnapBar: false,
          )?.kind,
          DragSnapZoneKind.maximize,
        );
      },
    );

    test('detectWindowEdgeSnapZone handles CSD/Super+Drag edge push', () {
      expect(
        detectWindowEdgeSnapZone(
          windowLeft: -60,
          windowTop: 260,
          windowWidth: 900,
          windowHeight: 600,
          screenWidth: 1920,
          screenHeight: 1080,
          barHeight: 32,
        )?.kind,
        DragSnapZoneKind.leftHalf,
      );
      expect(
        detectWindowEdgeSnapZone(
          windowLeft: 1120,
          windowTop: 260,
          windowWidth: 900,
          windowHeight: 600,
          screenWidth: 1920,
          screenHeight: 1080,
          barHeight: 32,
        )?.kind,
        DragSnapZoneKind.rightHalf,
      );
      expect(
        detectWindowEdgeSnapZone(
          windowLeft: 400,
          windowTop: 34,
          windowWidth: 900,
          windowHeight: 600,
          screenWidth: 1920,
          screenHeight: 1080,
          barHeight: 32,
        )?.kind,
        DragSnapZoneKind.maximize,
      );
    });

    test(
      'computeSnapGhostPixelRect respects top bar and bottom shelf insets',
      () {
        final rect = computeSnapGhostPixelRect(
          zone: const SnapZoneFraction(0, 0, 0.5, 1),
          screenWidth: 1920,
          screenHeight: 1080,
          barHeight: 32,
          bottomInset: 56,
          inset: 8,
        );
        expect(rect.left, 8);
        expect(rect.top, 40);
        expect(rect.width, 944);
        expect(rect.height, 1080 - 32 - 56 - 16);
      },
    );
  });
}
