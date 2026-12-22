import 'dart:io';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_material_you/src/apps/app_catalog.dart';
import 'package:denial_material_you/src/apps/app_menu.dart';
import 'package:denial_material_you/src/apps/recent_files.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

DesktopApp _app(String id, String name, String exec) => DesktopApp(
  id: id,
  name: name,
  exec: exec,
  desktopPath: '/none/$id',
  categories: const [],
  actions: const [],
);

final _writer = _app(
  'libreoffice-writer.desktop',
  'LibreOffice Writer',
  '/usr/bin/lowriter %U',
);

void main() {
  final files = parseRecentFiles(
    File('test/fixtures/recently-used.xbel').readAsStringSync(),
  );

  test('reads local files, newest first, without private ones', () {
    expect(files.map((f) => f.path), [
      '/home/me/budget.odt',
      '/home/me/Documents/Q&A über alles.odt',
      '/home/me/Pictures/old sketch.xcf',
    ]);
  });

  test('gives each app its own', () {
    expect(recentFilesOf(_writer, files).map((f) => f.name), [
      'budget.odt',
      'Q&A über alles.odt',
    ]);
    expect(recentFilesOf(_writer, files, most: 1), hasLength(1));
    // By ID, as Files signs its entries.
    final nautilus = _app('org.gnome.Nautilus', 'Files', 'nautilus %U');
    expect(recentFilesOf(nautilus, files), hasLength(1));
    // Two Flatpaks share a runner and nothing else.
    final other = _app('org.other.App', 'Other', 'flatpak run org.other.App');
    expect(recentFilesOf(other, files), isEmpty);
  });

  test('damaged lists and files that are gone give nothing', () async {
    expect(parseRecentFiles(''), isEmpty);
    expect(parseRecentFiles('<xbel><bookmark href="file:///a'), isEmpty);
    expect(
      parseRecentFiles('<bookmark href="file:///%zz"><info/></bookmark>'),
      isEmpty,
    );
    expect(await readRecentFiles('test/fixtures/recently-used.xbel'), isEmpty);
    expect(await readRecentFiles('/none/recently-used.xbel'), isEmpty);
  });

  testWidgets('a menu lists them, or nothing at all', (tester) async {
    for (final list in [files, const <RecentFile>[]]) {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            desktopAppsProvider.overrideWithValue({_writer.id: _writer}),
            recentFilesProvider.overrideWith((ref) => list),
          ],
          child: MaterialApp(
            home: Material(child: AppRecentItems(id: _writer.id)),
          ),
        ),
      );
      await tester.pump();
      final shown = list.isEmpty ? findsNothing : findsOneWidget;
      expect(find.text('Recent files'), shown);
      expect(find.text('budget.odt'), shown);
      expect(find.byType(Divider), shown);
    }
  });
}
