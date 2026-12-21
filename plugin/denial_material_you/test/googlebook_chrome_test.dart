import 'package:denial_material_you/src/bar/battery_capsule.dart';
import 'package:denial_material_you/src/bar/shelf_motion_math.dart';
import 'package:denial_material_you/src/caption/window_frame.dart';
import 'package:denial_material_you/src/desktop/desktop_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ShelfWindowFootprint _window({
  int monitorId = 1,
  int workspaceId = 1,
  bool minimized = false,
  bool maximized = false,
  double top = 300,
  double height = 400,
}) => ShelfWindowFootprint(
  monitorId: monitorId,
  workspaceId: workspaceId,
  minimized: minimized,
  maximized: maximized,
  fullscreen: false,
  top: top,
  height: height,
);

bool _solid(List<ShelfWindowFootprint> windows) => statusBarIsSolid(
  windows: windows,
  monitorId: 1,
  activeWorkspaceId: 1,
  barBottom: 32,
  shelfTop: 948,
);

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(home: Scaffold(body: Center(child: child))),
);

void main() {
  group('Solid status bar', () {
    test('see-through on an empty desktop and over floating windows', () {
      expect(_solid(const []), isFalse);
      expect(_solid([_window()]), isFalse);
      expect(_solid([_window(top: 60, height: 500)]), isFalse);
    });

    test('black over a maximized or a snapped window', () {
      expect(_solid([_window(maximized: true)]), isTrue);
      expect(_solid([_window(top: 69, height: 878)]), isTrue);
    });

    test('ignores minimized windows, other workspaces and other screens', () {
      expect(_solid([_window(maximized: true, minimized: true)]), isFalse);
      expect(_solid([_window(maximized: true, workspaceId: 2)]), isFalse);
      expect(_solid([_window(maximized: true, monitorId: 2)]), isFalse);
    });
  });

  group('Battery', () {
    test('only a discharging battery is low', () {
      expect(
        const BatteryCapsule(capacity: 14, charging: false).low,
        isTrue,
      );
      expect(
        const BatteryCapsule(capacity: 15, charging: false).low,
        isFalse,
      );
      expect(const BatteryCapsule(capacity: 5, charging: true).low, isFalse);
    });

    testWidgets('shows the clamped number once, at one size', (tester) async {
      Size? size;
      for (final (capacity, label) in [(0, '0'), (82, '82'), (140, '100')]) {
        for (final charging in [false, true]) {
          await _pump(
            tester,
            BatteryCapsule(capacity: capacity, charging: charging),
          );
          expect(find.text(label), findsOneWidget);
          final now = tester.getSize(find.byType(BatteryCapsule));
          expect(now, size ?? now);
          size = now;
        }
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Desktop clock fits its surface', (tester) async {
    await _pump(
      tester,
      SizedBox.fromSize(
        size: MaterialYouDesktopClockSurface.size,
        child: DesktopClockFace(now: DateTime(2026, 12, 19, 1, 35)),
      ),
    );
    expect(find.text('01:35'), findsOneWidget);
    expect(find.text('Sat, Dec 19'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Frame margins stay whole pixels', () {
    for (final touch in [false, true]) {
      final margins = MaterialYouWindowFrame.marginsForProfile(
        touchFirst: touch,
      );
      for (final side in [
        margins.left,
        margins.top,
        margins.right,
        margins.bottom,
      ]) {
        expect(side, side.roundToDouble());
      }
      expect(margins.top - margins.left, touch ? 44 : 36);
    }
  });
}
