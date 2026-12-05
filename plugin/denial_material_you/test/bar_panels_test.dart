import 'package:denial_material_you/src/bar/bar_math.dart';
import 'package:denial_material_you/src/panels/hub_helpers.dart';
import 'package:test/test.dart';

void main() {
  group('BarLayoutMetrics', () {
    test('barThicknessFor clamps mouse bars to 36 px and keeps touch', () {
      expect(barThicknessFor(0), 36);
      expect(barThicknessFor(28), 36);
      expect(barThicknessFor(36), 36);
      expect(barThicknessFor(44), 44);
      expect(barThicknessFor(52), 52);
    });

    test('derives pill height, icon size and touch density', () {
      const mouse = BarLayoutMetrics(36);
      expect(mouse.pill, 28);
      expect(mouse.icon, 18);
      expect(mouse.touch, isFalse);

      const touch = BarLayoutMetrics(44);
      expect(touch.pill, 36);
      expect(touch.icon, 22);
      expect(touch.touch, isTrue);
    });
  });

  group('AppPillOrder', () {
    test(
      'preserves initial order across focus changes and drops closed apps',
      () {
        final order = AppPillOrder<(int id, String appId)>();

        final first = order.update(
          const [
            (1, 'org.example.Files.desktop'),
            (2, 'org.example.Music'),
            (3, 'org.example.files'),
          ],
          idOf: (w) => w.$1,
          appIdOf: (w) => w.$2,
        );
        expect(first.map((e) => e.$1), [
          'app:org.example.files',
          'app:org.example.music',
        ]);
        expect(first.first.$2.map((w) => w.$1), [1, 3]);

        // Reordered input (as happens on window activation) keeps pill order.
        final reordered = order.update(
          const [
            (2, 'org.example.Music'),
            (3, 'org.example.files'),
            (1, 'org.example.Files.desktop'),
          ],
          idOf: (w) => w.$1,
          appIdOf: (w) => w.$2,
        );
        expect(reordered.map((e) => e.$1), [
          'app:org.example.files',
          'app:org.example.music',
        ]);

        // Closing Music removes its pill; opening Notes appends at the end.
        final updated = order.update(
          const [(1, 'org.example.Files'), (4, 'org.example.Notes')],
          idOf: (w) => w.$1,
          appIdOf: (w) => w.$2,
        );
        expect(updated.map((e) => e.$1), [
          'app:org.example.files',
          'app:org.example.notes',
        ]);
      },
    );

    test('assigns unique window keys when appId is empty', () {
      final order = AppPillOrder<(int id, String appId)>();
      final groups = order.update(
        const [(10, ''), (11, '  ')],
        idOf: (w) => w.$1,
        appIdOf: (w) => w.$2,
      );
      expect(groups.map((e) => e.$1), ['window:10', 'window:11']);
    });

    test('normalizeBarAppId strips .desktop suffix and normalizes case', () {
      expect(
        normalizeBarAppId('org.example.Files.desktop'),
        'org.example.files',
      );
      expect(normalizeBarAppId('  ORG.EXAMPLE.APP  '), 'org.example.app');
      expect(normalizeBarAppId(''), '');
    });
  });

  group('hub_helpers', () {
    test('buildMonthGrid produces 42 Monday-first cells with exact today', () {
      final today = DateTime(2026, 11, 21);
      final cells = buildMonthGrid(DateTime(2026, 11, 1), today);
      expect(cells, hasLength(42));
      expect(cells.first.date.weekday, DateTime.monday);
      expect(cells.where((c) => c.isToday).single.date, today);
      expect(cells.where((c) => c.inMonth), hasLength(30));
    });

    test('buildMonthGrid handles year rollover and leap February', () {
      final jan = buildMonthGrid(DateTime(2024, 1, 1), DateTime(2024, 2, 29));
      expect(jan.first.date.year, 2024);
      expect(jan.first.date.weekday, DateTime.monday);
      expect(jan.where((c) => c.isToday), isEmpty);

      final leapFeb = buildMonthGrid(
        DateTime(2024, 2, 1),
        DateTime(2024, 2, 29),
      );
      expect(leapFeb.where((c) => c.inMonth), hasLength(29));
      expect(
        leapFeb.where((c) => c.isToday).single.date,
        DateTime(2024, 2, 29),
      );
    });

    test('formatRelativeAgo formats minutes, hours, and days', () {
      final now = DateTime(2026, 11, 21, 12, 0);
      expect(
        formatRelativeAgo(now.subtract(const Duration(seconds: 20)), now),
        'now',
      );
      expect(
        formatRelativeAgo(now.subtract(const Duration(minutes: 6)), now),
        '6 min',
      );
      expect(
        formatRelativeAgo(now.subtract(const Duration(hours: 3)), now),
        '3 h',
      );
      expect(
        formatRelativeAgo(now.subtract(const Duration(days: 2)), now),
        '2 d',
      );
    });

    test('isReplyActionKey detects reply actions accurately', () {
      expect(isReplyActionKey('reply', 'Reply'), isTrue);
      expect(isReplyActionKey('inline-reply', 'Send'), isTrue);
      expect(isReplyActionKey('open', 'Reply'), isTrue);
      expect(isReplyActionKey('accept', 'Accept'), isFalse);
    });

    test('HubFilterTab labels and order stay stable for ButtonGroupM3E', () {
      expect(HubFilterTab.values, [HubFilterTab.all, HubFilterTab.unread]);
      expect(HubFilterTab.all.label, 'All');
      expect(HubFilterTab.unread.label, 'Unread');
    });
  });
}
