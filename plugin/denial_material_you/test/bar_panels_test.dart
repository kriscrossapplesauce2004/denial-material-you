import 'package:denial_material_you/src/bar/bar_math.dart';
import 'package:denial_material_you/src/panels/clock_math.dart';
import 'package:test/test.dart';

void main() {
  test('shelf paging moves by full app slots and stops at either edge', () {
    expect(ShelfMetrics.pageOffset(0, 227, 400, forward: true, slot: 71), 213);
    expect(
      ShelfMetrics.pageOffset(210, 227, 400, forward: true, slot: 71),
      400,
    );
    expect(ShelfMetrics.pageOffset(170, 227, 400, forward: false, slot: 71), 0);
    expect(ShelfMetrics.pageOffset(70, 65, 200, forward: false, slot: 71), 0);
  });

  group('BarLayoutMetrics', () {
    test('barThicknessFor clamps mouse bars to 32 px and keeps touch', () {
      expect(barThicknessFor(0), 32);
      expect(barThicknessFor(28), 32);
      expect(barThicknessFor(36), 36);
      expect(barThicknessFor(44), 44);
      expect(barThicknessFor(52), 52);
    });

    test('derives pill height, icon size and touch density', () {
      const mouse = BarLayoutMetrics(32);
      expect(mouse.pill, 24);
      expect(mouse.icon, 18);
      expect(mouse.touch, isFalse);

      const touch = BarLayoutMetrics(44);
      expect(touch.pill, 36);
      expect(touch.icon, 22);
      expect(touch.touch, isTrue);
    });
  });

  test(
    'shelf matches window aliases, skips stale pins and keeps unpinned windows',
    () {
      expect(
        shelfOrder(
          pins: ['desktop:files', 'removed', 'music', 'music'],
          aliases: {
            'desktop:files': ['Files', 'Org.Files.desktop'],
            'music': ['Music'],
          },
          groups: ['window:9', 'app:org.files', 'app:editor'],
        ),
        [
          (pin: 'desktop:files', group: 'app:org.files'),
          (pin: 'music', group: null),
          (pin: null, group: 'window:9'),
          (pin: null, group: 'app:editor'),
        ],
      );
    },
  );

  test('pin drag uses slot order and handles a vanished destination', () {
    const pins = ['a', 'b', 'c', 'd'];
    expect(reorderShelfPins(pins, 'a', 'c'), ['b', 'c', 'a', 'd']);
    expect(reorderShelfPins(pins, 'd', 'b'), ['a', 'd', 'b', 'c']);
    expect(reorderShelfPins(pins, 'a', 'missing'), same(pins));
    expect(reorderShelfPins(pins, 'a', 'a'), same(pins));
  });

  test('closed pins stay launchable with no windows', () {
    expect(
      shelfOrder(
        pins: ['local:browser'],
        aliases: {
          'local:browser': ['browser'],
        },
        groups: [],
      ),
      [(pin: 'local:browser', group: null)],
    );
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

    test('isSilentNotification splits alerting vs silent notifications', () {
      expect(
        isSilentNotification(
          lowUrgency: false,
          suppressSound: false,
          historyOnly: false,
          clearable: true,
        ),
        isFalse,
      );
      expect(
        isSilentNotification(
          lowUrgency: true,
          suppressSound: false,
          historyOnly: false,
          clearable: true,
        ),
        isTrue,
      );
      expect(
        isSilentNotification(
          lowUrgency: false,
          suppressSound: true,
          historyOnly: false,
          clearable: true,
        ),
        isTrue,
      );
      expect(
        isSilentNotification(
          lowUrgency: false,
          suppressSound: false,
          historyOnly: true,
          clearable: true,
        ),
        isTrue,
      );
      expect(
        isSilentNotification(
          lowUrgency: false,
          suppressSound: false,
          historyOnly: false,
          clearable: false,
        ),
        isTrue,
      );
    });

    test('formatCompactNotificationAge formats Googlebook compact ages', () {
      final now = DateTime(2026, 5, 11, 18, 38);
      expect(
        formatCompactNotificationAge(
          now.subtract(const Duration(seconds: 25)),
          now,
        ),
        'now',
      );
      expect(
        formatCompactNotificationAge(
          now.subtract(const Duration(minutes: 4)),
          now,
        ),
        '4m',
      );
      expect(
        formatCompactNotificationAge(
          now.subtract(const Duration(minutes: 38)),
          now,
        ),
        '38m',
      );
      expect(
        formatCompactNotificationAge(
          now.subtract(const Duration(hours: 3)),
          now,
        ),
        '3h',
      );
      expect(
        formatCompactNotificationAge(
          now.subtract(const Duration(days: 2)),
          now,
        ),
        '2d',
      );
      expect(
        formatCompactNotificationAge(
          now.subtract(const Duration(days: 10)),
          now,
        ),
        '1 May',
      );
    });

    test(
      'SessionNotificationHistory deduplicates, keeps newest first, and caps',
      () {
        var history = const SessionNotificationHistory();
        expect(history.isEmpty, isTrue);

        NotificationHistoryEntry make(int id, int ts) =>
            NotificationHistoryEntry(
              id: id,
              appName: 'App $id',
              iconKey: 'app-$id',
              title: 'Title $id',
              body: 'Body $id',
              timestampMs: ts,
              dismissedAtMs: ts + 1000,
            );

        history = history.record([make(1, 100), make(2, 200)]);
        expect(history.entries.map((e) => e.id), [1, 2]);

        // Re-recording (1, 100) promotes it without duplicating.
        history = history.record([make(3, 300), make(1, 100)]);
        expect(history.entries.map((e) => e.id), [3, 1, 2]);

        // Bounded at maxEntries.
        history = history.record([
          for (var i = 10; i < 65; i++) make(i, i * 1000),
        ]);
        expect(history.entries.length, SessionNotificationHistory.maxEntries);

        history = history.clear();
        expect(history.isEmpty, isTrue);
      },
    );

    test('upcomingEvents returns sorted horizon events including all-day', () {
      final now = DateTime(2026, 5, 11, 10, 0);
      final events = [
        LocalCalendarEvent(
          uid: 'past',
          summary: 'Finished',
          start: DateTime(2026, 5, 11, 7, 0),
          end: DateTime(2026, 5, 11, 8, 0),
        ),
        LocalCalendarEvent(
          uid: 'allday',
          summary: 'Conference day',
          start: DateTime(2026, 5, 11),
          allDay: true,
        ),
        LocalCalendarEvent(
          uid: 'later',
          summary: 'Design review',
          start: DateTime(2026, 5, 13, 14, 0),
          end: DateTime(2026, 5, 13, 15, 30),
        ),
        LocalCalendarEvent(
          uid: 'too-far',
          summary: 'Next month',
          start: DateTime(2026, 5, 25, 9, 0),
        ),
      ];

      final upcoming = upcomingEvents(events, now);
      expect(upcoming.map((e) => e.uid), ['allday', 'later']);
      expect(upcoming.first.timeRangeLabel, 'All day');
      expect(upcoming.last.timeRangeLabel, '14:00 – 15:30');
    });

    test('multi-day spans and RRULE expansion work accurately', () {
      const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
X-WR-CALNAME:Team
BEGIN:VEVENT
UID:trip-1
DTSTART;VALUE=DATE:20260511
DTEND;VALUE=DATE:20260514
SUMMARY:Offsite
DESCRIPTION:Bring laptop\\, charger
END:VEVENT
BEGIN:VEVENT
UID:standup-1
DTSTART:20260504T093000
DTEND:20260504T100000
RRULE:FREQ=WEEKLY;COUNT=3
SUMMARY:Weekly sync
END:VEVENT
END:VCALENDAR
''';
      final parsed = parseIcsContent(ics);
      expect(parsed, hasLength(2));
      final trip = parsed.firstWhere((e) => e.uid == 'trip-1');
      expect(trip.calendarName, 'Team');
      expect(trip.description, 'Bring laptop, charger');
      expect(trip.totalDays, 3);
      expect(trip.daySpanLabel(DateTime(2026, 5, 11)), 'Day 1/3');
      expect(trip.daySpanLabel(DateTime(2026, 5, 12)), 'Day 2/3');
      expect(trip.daySpanLabel(DateTime(2026, 5, 13)), 'Day 3/3');
      expect(trip.daySpanLabel(DateTime(2026, 5, 14)), isNull);

      final may12 = eventsOnDay(parsed, DateTime(2026, 5, 12));
      expect(may12.map((e) => e.uid), ['trip-1']);

      // Weekly sync on May 4, 11, 18 (3 occurrences).
      final may18 = eventsOnDay(parsed, DateTime(2026, 5, 18));
      expect(may18.map((e) => e.uid), ['standup-1']);
      final may25 = eventsOnDay(parsed, DateTime(2026, 5, 25));
      expect(may25, isEmpty);
    });

    test('insertVEventIntoIcs and removeVEventFromIcs round-trip cleanly', () {
      final ev1 = LocalCalendarEvent(
        uid: 'ev-1@local',
        summary: 'Coffee, chat',
        start: DateTime(2026, 5, 15, 10, 0),
        end: DateTime(2026, 5, 15, 11, 0),
        location: 'Cafe',
        rrule: 'FREQ=WEEKLY',
      );
      final ev2 = LocalCalendarEvent(
        uid: 'ev-2@local',
        summary: 'Day off',
        start: DateTime(2026, 5, 16),
        end: DateTime(2026, 5, 17),
        allDay: true,
      );

      final doc1 = insertVEventIntoIcs('', ev1, stamp: DateTime.utc(2026, 5));
      final doc2 = insertVEventIntoIcs(doc1, ev2, stamp: DateTime.utc(2026, 5));
      final both = parseIcsContent(doc2);
      expect(both.map((e) => e.uid), ['ev-1@local', 'ev-2@local']);
      expect(both.first.summary, 'Coffee, chat');
      expect(both.first.location, 'Cafe');
      expect(both.first.rrule, 'FREQ=WEEKLY');
      expect(both.last.allDay, isTrue);

      final afterDelete = removeVEventFromIcs(doc2, 'ev-1@local');
      final remaining = parseIcsContent(afterDelete);
      expect(remaining.map((e) => e.uid), ['ev-2@local']);
    });

    test('extractVerificationCode finds OTPs without false positives', () {
      expect(
        extractVerificationCode('Sign in', 'Your verification code is 482910'),
        '482910',
      );
      expect(
        extractVerificationCode('Security', 'Use G-719-204 to verify login'),
        '719204',
      );
      expect(
        extractVerificationCode('2FA', 'Enter code 948 123 within 5 minutes'),
        '948123',
      );
      // Ignores 4-digit years even with keywords.
      expect(
        extractVerificationCode('Security', 'Updated 2026 login policy'),
        isNull,
      );
      // Ignores numbers without verification context.
      expect(
        extractVerificationCode('Order shipped', 'Package #482910 arrived'),
        isNull,
      );
      // "shipping" has a "pin" in it, and other codes are no sign-in.
      expect(
        extractVerificationCode('Your order', '48291 is shipping today'),
        isNull,
      );
      expect(
        extractVerificationCode('Sale', 'Use promo code 20250 at checkout'),
        isNull,
      );
      expect(extractVerificationCode('Bank', 'Your PIN: 7391'), '7391');
    });

    test('SessionNotificationHistory.remove drops only the matching entry', () {
      const e1 = NotificationHistoryEntry(
        id: 1,
        appName: 'Mail',
        iconKey: 'mail',
        title: 'First',
        body: '',
        timestampMs: 100,
        dismissedAtMs: 200,
      );
      const e2 = NotificationHistoryEntry(
        id: 2,
        appName: 'Chat',
        iconKey: 'chat',
        title: 'Second',
        body: '',
        timestampMs: 300,
        dismissedAtMs: 400,
      );
      final h = const SessionNotificationHistory()
          .record([e1, e2])
          .remove(1, 100);
      expect(h.entries.map((e) => e.id), [2]);
    });
  });
}
