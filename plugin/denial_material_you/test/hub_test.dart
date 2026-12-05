import 'package:denial_material_you/src/panels/hub_helpers.dart';
import 'package:test/test.dart';

void main() {
  group('Hub month calendar & ISO weeks', () {
    test('buildMonthGrid always produces 42 Monday-first cells', () {
      final today = DateTime(2026, 11, 21);
      final cells = buildMonthGrid(DateTime(2026, 11, 1), today);
      expect(cells, hasLength(42));
      expect(cells.first.date.weekday, DateTime.monday);
      expect(cells.where((c) => c.inMonth), hasLength(30));
      expect(cells.where((c) => c.isToday).single.date, today);
    });

    test('buildMonthGrid handles leap year and cross-year boundaries', () {
      final feb = buildMonthGrid(DateTime(2024, 2, 1), DateTime(2024, 2, 29));
      expect(feb.where((c) => c.inMonth), hasLength(29));
      expect(feb.where((c) => c.isToday).single.date, DateTime(2024, 2, 29));

      final dec = buildMonthGrid(DateTime(2026, 12, 1), DateTime(2027, 1, 2));
      expect(dec.last.date.year, 2027);
      expect(dec.where((c) => c.isToday).single.date, DateTime(2027, 1, 2));
    });

    test('isoWeekNumber computes accurate ISO-8601 week numbers', () {
      expect(isoWeekNumber(DateTime(2026, 11, 21)), 47);
      expect(isoWeekNumber(DateTime(2026, 1, 1)), 1);
      expect(isoWeekNumber(DateTime(2026, 12, 31)), 53);
    });
  });

  group('Hub timestamps & day partitioning', () {
    test('formatHubTimestamp formats today, yesterday, weekday, and older', () {
      final now = DateTime(2026, 11, 21, 17, 3);
      expect(formatHubTimestamp(DateTime(2026, 11, 21, 9, 5), now), '09:05');
      expect(formatHubTimestamp(DateTime(2026, 11, 21, 16, 57), now), '16:57');
      expect(
        formatHubTimestamp(DateTime(2026, 11, 20, 22, 15), now),
        'Yesterday',
      );
      expect(formatHubTimestamp(DateTime(2026, 11, 18, 10, 0), now), 'Wed');
      expect(formatHubTimestamp(DateTime(2026, 11, 2, 10, 0), now), '2 Nov');
    });

    test('partitionByDay splits TODAY and EARLIER omitting empty sections', () {
      final todayOnly = partitionByDay<String>([
        'a',
        'b',
      ], isToday: (_) => true);
      expect(todayOnly, hasLength(1));
      expect(todayOnly.first.$1, HubDaySection.today);
      expect(todayOnly.first.$2, ['a', 'b']);

      final mixed = partitionByDay<(String, bool)>([
        ('now', true),
        ('old', false),
        ('later', true),
      ], isToday: (e) => e.$2);
      expect(mixed.map((s) => s.$1), [
        HubDaySection.today,
        HubDaySection.earlier,
      ]);
      expect(mixed[0].$2.map((e) => e.$1), ['now', 'later']);
      expect(mixed[1].$2.map((e) => e.$1), ['old']);

      expect(partitionByDay<int>(const [], isToday: (_) => true), isEmpty);
    });
  });

  group('Hub avatars, channels & dynamic filters', () {
    test('extractInitials produces crisp 1-2 letter initials', () {
      expect(extractInitials('Maya Chen'), 'MC');
      expect(extractInitials('Theo Park'), 'TP');
      expect(extractInitials('Mum'), 'M');
      expect(extractInitials('  Riverside   Bikes  '), 'RB');
      expect(extractInitials(''), '•');
    });

    test('avatarToneIndex is deterministic and stays in bounds', () {
      final first = avatarToneIndex('Maya Chen', count: 6);
      final second = avatarToneIndex('maya chen', count: 6);
      expect(first, second);
      expect(first, inInclusiveRange(0, 5));
      expect(avatarToneIndex('Anything', count: 1), 0);
    });

    test('classifyNotificationChannel maps categories and app names', () {
      expect(
        classifyNotificationChannel(category: 'im.received', appName: 'Chat'),
        HubChannelKind.messages,
      );
      expect(
        classifyNotificationChannel(category: 'email.arrived', appName: 'Mail'),
        HubChannelKind.mail,
      );
      expect(
        classifyNotificationChannel(category: 'call.incoming', appName: 'Dial'),
        HubChannelKind.calls,
      );
      expect(
        classifyNotificationChannel(category: '', appName: 'Calendar'),
        HubChannelKind.calendar,
      );
      expect(
        classifyNotificationChannel(category: 'device', appName: 'Files'),
        HubChannelKind.system,
      );
    });

    test(
      'extractHubFilterSources aggregates distinct apps and unread counts',
      () {
        final items = [
          (app: 'Messages', unread: true, kind: HubChannelKind.messages),
          (app: 'Mail', unread: false, kind: HubChannelKind.mail),
          (app: 'Messages', unread: true, kind: HubChannelKind.messages),
          (app: '  ', unread: true, kind: HubChannelKind.system),
        ];
        final sources = extractHubFilterSources(
          items,
          nameOf: (e) => e.app,
          unreadOf: (e) => e.unread,
          kindOf: (e) => e.kind,
        );
        expect(sources, hasLength(2));
        expect(sources[0].label, 'Messages');
        expect(sources[0].unreadCount, 2);
        expect(sources[0].kind, HubChannelKind.messages);
        expect(sources[1].label, 'Mail');
        expect(sources[1].unreadCount, 0);
      },
    );
  });

  group('Hub action styling & quick notes', () {
    test('detects primary, reply, and subtle notification actions', () {
      expect(isPrimaryActionKey('accept', 'Accept'), isTrue);
      expect(isPrimaryActionKey('act1', 'Open'), isTrue);
      expect(isPrimaryActionKey('maybe', 'Maybe'), isFalse);

      expect(isReplyActionKey('reply', 'Reply'), isTrue);
      expect(isReplyActionKey('inline-reply', 'Send'), isTrue);
      expect(isReplyActionKey('msg', 'Message'), isTrue);

      expect(isSubtleActionKey('decline', 'Decline'), isTrue);
      expect(isSubtleActionKey('no', 'Dismiss'), isTrue);
      expect(isSubtleActionKey('accept', 'Accept'), isFalse);
    });

    test('HubQuickNote copyWith toggles completion cleanly', () {
      final note = HubQuickNote(
        id: 'note-1',
        text: 'Prepare release checklist',
        createdAt: DateTime(2026, 11, 21, 16, 0),
      );
      expect(note.done, isFalse);
      final done = note.copyWith(done: true);
      expect(done.done, isTrue);
      expect(done.text, note.text);
      expect(done.id, note.id);
    });
  });
}
