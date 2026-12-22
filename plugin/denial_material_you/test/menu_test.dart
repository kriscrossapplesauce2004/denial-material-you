import 'package:denial_material_you/src/widgets/dismiss_all.dart';
import 'package:denial_material_you/src/widgets/menu.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var taps = 0;
  var picked = 0;

  /// A desktop with a menu of its own, a button with one, and a gap where
  /// nothing is drawn or takes presses.
  Future<void> show(WidgetTester tester) async {
    taps = picked = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                width: 600,
                height: 600,
                child: ShellMenuAnchor(
                  debugLabel: 'desktop',
                  reopens: true,
                  within: const Rect.fromLTRB(0, 30, 800, 550),
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () => picked++,
                      child: const Text('New folder'),
                    ),
                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: () => picked++,
                          child: const Text('By name'),
                        ),
                      ],
                      child: const Text('Sort by'),
                    ),
                  ],
                  builder: (context, menu, _) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    onSecondaryTapUp: (d) =>
                        menu.open(position: d.localPosition),
                  ),
                ),
              ),
              Positioned(
                left: 610,
                top: 0,
                child: ShellMenuAnchor(
                  debugLabel: 'button',
                  menuChildren: const [Text('Button menu')],
                  builder: (context, menu, _) => GestureDetector(
                    onTap: () => menu.isOpen ? menu.close() : menu.open(),
                    onSecondaryTap: menu.open,
                    child: const Text('Button'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> rightClick(WidgetTester tester, Offset at) async {
    await tester.tapAt(at, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
  }

  final menu = find.text('New folder');

  testWidgets('a click on what the menu belongs to only closes it', (
    tester,
  ) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 100));
    expect(menu, findsOneWidget);
    await tester.tapAt(const Offset(500, 400));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(taps, 0);
    await tester.tapAt(const Offset(500, 400));
    expect(taps, 1);
  });

  testWidgets('a click where nothing is drawn closes it', (tester) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 100));
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
  });

  testWidgets('a right-click elsewhere moves it there', (tester) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 100));
    final before = tester.getTopLeft(menu);
    await rightClick(tester, const Offset(300, 250));
    expect(menu, findsOneWidget);
    expect(tester.getTopLeft(menu) - before, const Offset(200, 150));
  });

  testWidgets('Escape closes it, wherever the focus is', (tester) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 100));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
  });

  testWidgets('its own entries and submenus still work', (tester) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 100));
    await tester.tap(find.text('Sort by'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('By name'));
    await tester.pumpAndSettle();
    expect(picked, 1);
    expect(menu, findsNothing);
  });

  testWidgets('a button toggles its menu with either mouse button', (
    tester,
  ) async {
    await show(tester);
    final button = find.text('Button');
    for (final buttons in [kPrimaryButton, kSecondaryButton]) {
      await tester.tap(button, buttons: buttons);
      await tester.pumpAndSettle();
      expect(find.text('Button menu'), findsOneWidget);
      await tester.tap(button, buttons: buttons);
      await tester.pumpAndSettle();
      expect(find.text('Button menu'), findsNothing);
    }
  });

  testWidgets('one menu is open at a time, and none once all are closed', (
    tester,
  ) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 100));
    await rightClick(tester, tester.getCenter(find.text('Button')));
    expect(menu, findsNothing);
    expect(find.text('Button menu'), findsOneWidget);
    OpenSurfaces.closeMenus();
    await tester.pumpAndSettle();
    expect(find.text('Button menu'), findsNothing);
  });

  testWidgets('it stays in the room it is given', (tester) async {
    await show(tester);
    await rightClick(tester, const Offset(100, 590));
    expect(menu, findsOneWidget);
    expect(tester.getBottomLeft(find.text('Sort by')).dy, lessThan(550));
  });
}
