import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_material_you/src/apps/app_catalog.dart';
import 'package:denial_material_you/src/color/theme.dart';
import 'package:denial_material_you/src/launcher/launcher_body.dart';
import 'package:denial_material_you/src/launcher/launcher_files.dart';
import 'package:denial_material_you/src/omnibox/omnibox_models.dart';
import 'package:denial_material_you/src/omnibox/omnibox_controller.dart';
import 'package:denial_material_you/src/omnibox/omnibox_views.dart';
import 'package:denial_material_you/src/preferences.dart';
import 'package:denial_material_you/src/widgets/symbols.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Strings implements LauncherStrings {
  @override
  String launchApplication(String name) => 'Open $name';
  @override
  dynamic noSuchMethod(Invocation invocation) => 'text';
}

class _Preferences extends MaterialYouPreferencesController {
  _Preferences(this.assistant);
  final String assistant;
  @override
  MaterialYouPreferences build() =>
      MaterialYouPreferences(assistant: assistant);
  @override
  void update(MaterialYouPreferences next) => state = next;
}

const _firefox = DesktopApp(
  id: 'firefox',
  name: 'Firefox',
  exec: 'firefox %u',
  desktopPath: '/none/firefox.desktop',
  categories: [],
  actions: [
    DesktopAppAction(
      id: 'private',
      name: 'New Private Window',
      exec: 'firefox --private-window',
    ),
  ],
);

OmniboxTopAnswerCard answerCard(WidgetTester t) =>
    t.widget<OmniboxTopAnswerCard>(find.byType(OmniboxTopAnswerCard));

void main() {
  final names = [
    'Firefox',
    for (var i = 0; i < 14; i++) 'Tool ${String.fromCharCode(97 + i)}',
  ];
  late List<String> launched;
  late List<(String, String)> shortcuts;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester t, {
    List<String> recent = const [],
    Future<List<LauncherApplication>> Function(String)? search,
    String assistant = 'off',
  }) async {
    launched = [];
    shortcuts = [];
    t.view
      ..physicalSize = const Size(1000, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final id = desktopApplicationRecentId('firefox');
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          launcherMemoryProvider.overrideWithValue(null),
          launcherFilesProvider.overrideWithValue(LauncherFiles()),
          desktopAppsProvider.overrideWithValue({id: _firefox}),
          materialYouPreferencesProvider.overrideWith(
            () => _Preferences(assistant),
          ),
        ],
        child: MaterialApp(
          home: MaterialYouScope(
            child: Material(
              child: Center(
                child: SizedBox(
                  width: 600,
                  height: 616,
                  child: LauncherBody(
                    searchFocusNode: focus,
                    onDismissed: () {},
                    data: LauncherData(
                      applications: [
                        for (final name in names)
                          LauncherApplication(
                            id: name == 'Firefox' ? id : name,
                            name: name,
                            searchableText: name.toLowerCase(),
                          ),
                      ],
                      recentIds: recent,
                      buildIcon: (_, _) => const Icon(Symbols.apps),
                      onLaunch: launched.add,
                      strings: _Strings(),
                      linkCursor: SystemMouseCursors.click,
                      textCursor: SystemMouseCursors.text,
                      shortcuts: {
                        id: const [(id: 'private', name: 'New Private Window')],
                      },
                      onShortcut: (app, shortcut) =>
                          shortcuts.add((app, shortcut)),
                      search: search,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    container = ProviderScope.containerOf(t.element(find.byType(LauncherBody)));
  }

  testWidgets('an app has its own shortcuts on right click', (t) async {
    await pump(t);
    await t.tap(find.text('Firefox'), buttons: kSecondaryButton);
    await t.pumpAndSettle();
    expect(find.text('New Private Window'), findsOneWidget);
    await t.tap(find.text('Pin to taskbar'));
    await t.pumpAndSettle();
    expect(
      container.read(materialYouPreferencesProvider).pinnedApps,
      contains(desktopApplicationRecentId('firefox')),
    );
  });

  testWidgets('one result is picked, and Ctrl with its digit opens it', (
    t,
  ) async {
    await pump(t);
    container.read(omniboxSessionProvider).setQuery('12*4');
    await t.pumpAndSettle();
    final card = answerCard(t);
    expect(card.selected, isTrue);
    final list = t.widget<OmniboxResultList>(find.byType(OmniboxResultList));
    // Nothing in the list looks picked while the answer is.
    expect(list.selectedIndex, -1);
    // The answer is the first, so the row under it says 2.
    expect(find.text('Ctrl+1'), findsNothing);
    expect(find.text('Ctrl+2'), findsOneWidget);
    await t.showKeyboard(find.byType(EditableText).first);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    expect(answerCard(t).selected, isFalse);
  });

  testWidgets('results fade in once and stay put while typing goes on', (
    t,
  ) async {
    await pump(t);
    double shown() => t
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(OmniboxResultList),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    final session = container.read(omniboxSessionProvider);
    session.setQuery('to');
    await t.pump();
    expect(shown(), lessThan(0.2));
    await t.pumpAndSettle();
    expect(shown(), 1);
    session.setQuery('tool');
    await t.pump();
    expect(shown(), 1);
  });

  testWidgets('a full row of recent apps goes on top', (t) async {
    await pump(t);
    expect(find.text('Tool m'), findsOneWidget);
    await pump(t, recent: [for (final c in 'mlkjih'.split('')) 'Tool $c']);
    expect(find.text('Tool m'), findsNWidgets(2));
    await t.showKeyboard(find.byType(EditableText).first);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(launched, ['Tool m']);
  });

  testWidgets('a shortcut runs from search, and results have menus', (t) async {
    await pump(t);
    await t.enterText(find.byType(EditableText).first, 'private');
    await t.pumpAndSettle();
    expect(find.text('Shortcuts'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(shortcuts, [(desktopApplicationRecentId('firefox'), 'private')]);

    await t.enterText(find.byType(EditableText).first, 'firefox');
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(ListView),
        matching: find.text('Firefox'),
      ),
      buttons: kSecondaryButton,
    );
    await t.pumpAndSettle();
    expect(find.text('Pin to taskbar'), findsOneWidget);
  });

  testWidgets('the assistant has its field under the conversation', (t) async {
    await pump(t, assistant: 'claude');
    final field = find.byType(EditableText).first;
    final top = t.getCenter(field).dy;
    await t.showKeyboard(field);
    await t.enterText(field, 'what did I miss');
    container.read(omniboxSessionProvider).openMode(OmniboxMode.assistant);
    await t.pumpAndSettle();
    expect(
      t.getCenter(field).dy,
      greaterThan(t.getCenter(find.text('What can I do for you?')).dy),
    );
    expect(t.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    await t.enterText(field, 'and now');
    await t.pumpAndSettle();
    expect(find.byTooltip('Ask'), findsOneWidget);
    await t.tap(find.text('Set up'));
    await t.pumpAndSettle();
    expect(t.getCenter(field).dy, top);
    container.read(omniboxSessionProvider).clearMode();
    await t.enterText(field, '');
    await t.pumpAndSettle();
    expect(t.getCenter(field).dy, top);
  });

  testWidgets('other plugins answer too', (t) async {
    final asked = <String>[];
    await pump(
      t,
      search: (query) async {
        asked.add(query);
        return [
          if (query.isNotEmpty)
            LauncherApplication(
              id: 'result:notes:1',
              name: 'Note about $query',
              searchableText: '',
            ),
        ];
      },
    );
    await t.enterText(find.byType(EditableText).first, 'tacos');
    await t.pumpAndSettle();
    expect(asked, ['tacos']);
    await t.tap(find.text('Note about tacos'));
    await t.pumpAndSettle();
    expect(launched, ['result:notes:1']);
  });
}
