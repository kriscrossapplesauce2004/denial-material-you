/// Pure-Dart helpers for the unified Hub & Calendar sheet, kept free of
/// Flutter imports so they can be verified directly by `dart test`.
library;

/// Primary filter tabs for the Hub notification feed.
enum HubFilterTab {
  all('All'),
  unread('Unread');

  const HubFilterTab(this.label);
  final String label;
}

/// Chronological feed sections matching `design/converge.html`.
enum HubDaySection {
  today('TODAY'),
  earlier('EARLIER');

  const HubDaySection(this.label);
  final String label;
}

/// Semantic channel kind derived from a notification's category and app name.
enum HubChannelKind { messages, mail, calls, calendar, system }

/// Dynamic source filter pill aggregated from real notifications.
final class HubFilterSource {
  const HubFilterSource({
    required this.id,
    required this.label,
    required this.unreadCount,
    required this.kind,
  });

  final String id;
  final String label;
  final int unreadCount;
  final HubChannelKind kind;
}

/// Pure representation of a calendar cell in a Monday-first 6-week month grid.
final class MonthGridDay {
  const MonthGridDay({
    required this.date,
    required this.inMonth,
    required this.isToday,
  });

  final DateTime date;
  final bool inMonth;
  final bool isToday;
}

/// A quick note item captured inside the Hub's inline compose drawer.
final class HubQuickNote {
  const HubQuickNote({
    required this.id,
    required this.text,
    required this.createdAt,
    this.done = false,
  });

  final String id;
  final String text;
  final DateTime createdAt;
  final bool done;

  HubQuickNote copyWith({String? text, bool? done}) => HubQuickNote(
    id: id,
    text: text ?? this.text,
    createdAt: createdAt,
    done: done ?? this.done,
  );
}

const _shortWeekdays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const _shortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Builds a 42-cell (6-week, Monday-first) calendar grid for [month] using
/// calendar arithmetic so DST changes never skip a day.
List<MonthGridDay> buildMonthGrid(DateTime month, DateTime today) {
  final targetToday = DateTime(today.year, today.month, today.day);
  final first = DateTime(month.year, month.month, 1);
  final start = first.subtract(Duration(days: first.weekday - 1));
  return List<MonthGridDay>.generate(42, (index) {
    final day = DateTime(start.year, start.month, start.day + index);
    return MonthGridDay(
      date: day,
      inMonth: day.month == month.month,
      isToday: day == targetToday,
    );
  }, growable: false);
}

/// Returns whether [a] and [b] fall on the same local calendar day.
bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Computes the ISO-8601 week number (`1`..`53`) for [date].
int isoWeekNumber(DateTime date) {
  final normalized = DateTime.utc(date.year, date.month, date.day);
  // Shift to the Thursday of the same ISO week, which determines the week-year.
  final thursday = normalized.add(Duration(days: 4 - normalized.weekday));
  final jan1 = DateTime.utc(thursday.year, 1, 1);
  final dayOfYear = thursday.difference(jan1).inDays + 1;
  return ((dayOfYear - 1) ~/ 7) + 1;
}

/// Formats a compact relative timestamp matching Denial's plain-word style.
String formatRelativeAgo(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes} min';
  if (d.inDays < 1) return '${d.inHours} h';
  return '${d.inDays} d';
}

/// Formats a Hub row timestamp matching `design/converge.html`:
/// `HH:mm` for today, `Yesterday` for the previous calendar day, short weekday
/// within 6 days, and `d Mon` for older items.
String formatHubTimestamp(DateTime then, DateTime now) {
  if (isSameCalendarDay(then, now)) {
    final hh = then.hour.toString().padLeft(2, '0');
    final mm = then.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
  final todayStart = DateTime(now.year, now.month, now.day);
  final thenStart = DateTime(then.year, then.month, then.day);
  final dayDiff = todayStart.difference(thenStart).inDays;
  if (dayDiff == 1) return 'Yesterday';
  if (dayDiff > 1 && dayDiff < 7) {
    return _shortWeekdays[then.weekday - 1];
  }
  return '${then.day} ${_shortMonths[then.month - 1]}';
}

/// Extracts 1-2 uppercase initials from a sender or app display name.
String extractInitials(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '•';
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) {
    final word = parts.first;
    return word.substring(0, 1).toUpperCase();
  }
  return '${parts[0].substring(0, 1)}${parts[1].substring(0, 1)}'.toUpperCase();
}

/// Deterministic tonal palette index in `[0, count)` for a sender or app name.
int avatarToneIndex(String seed, {int count = 6}) {
  if (count <= 1) return 0;
  var hash = 2166136261;
  for (final code in seed.trim().toLowerCase().codeUnits) {
    hash ^= code;
    hash = (hash * 16777619) & 0x7FFFFFFF;
  }
  return hash % count;
}

/// Classifies a notification into a visual channel kind for icons and filters.
HubChannelKind classifyNotificationChannel({
  required String category,
  required String appName,
}) {
  final c = category.trim().toLowerCase();
  final a = appName.trim().toLowerCase();
  if (c.startsWith('call') || a.contains('phone') || a.contains('call')) {
    return HubChannelKind.calls;
  }
  if (c.startsWith('im') ||
      c.contains('message') ||
      c.contains('chat') ||
      a.contains('message') ||
      a.contains('chat') ||
      a.contains('signal') ||
      a.contains('element') ||
      a.contains('telegram')) {
    return HubChannelKind.messages;
  }
  if (c.startsWith('email') ||
      c.contains('mail') ||
      a.contains('mail') ||
      a.contains('thunderbird')) {
    return HubChannelKind.mail;
  }
  if (c.contains('calendar') ||
      c.contains('event') ||
      c.contains('invite') ||
      a.contains('calendar')) {
    return HubChannelKind.calendar;
  }
  return HubChannelKind.system;
}

/// Recognizes notification action keys/labels that represent a reply action,
/// preparing the Hub row for inline-reply UI when supported by the sender.
bool isReplyActionKey(String key, String label) {
  final k = key.trim().toLowerCase();
  final l = label.trim().toLowerCase();
  return k == 'reply' ||
      k == 'inline-reply' ||
      k.startsWith('reply') ||
      l == 'reply' ||
      l == 'message';
}

/// Recognizes primary call-to-action buttons (`Accept`, `Open`, `Answer`, etc.)
/// styled with a filled M3E pill button.
bool isPrimaryActionKey(String key, String label) {
  final k = key.trim().toLowerCase();
  final l = label.trim().toLowerCase();
  const primaryTokens = <String>{
    'accept',
    'answer',
    'open',
    'replace',
    'confirm',
    'join',
    'allow',
    'approve',
    'retry',
    'install',
    'update',
    'play',
  };
  return primaryTokens.contains(k) ||
      primaryTokens.contains(l) ||
      l.startsWith('accept ') ||
      l.startsWith('open ');
}

/// Recognizes low-emphasis secondary/dismissive actions (`Decline`, `Ignore`)
/// styled with a borderless text M3E button.
bool isSubtleActionKey(String key, String label) {
  final k = key.trim().toLowerCase();
  final l = label.trim().toLowerCase();
  const subtleTokens = <String>{
    'decline',
    'reject',
    'dismiss',
    'ignore',
    'cancel',
    'deny',
    'later',
    'no',
  };
  return subtleTokens.contains(k) || subtleTokens.contains(l);
}

/// Partitions [items] into `TODAY` and `EARLIER` sections, preserving item
/// ordering and omitting empty sections.
List<(HubDaySection section, List<T> items)> partitionByDay<T>(
  Iterable<T> items, {
  required bool Function(T item) isToday,
}) {
  final today = <T>[];
  final earlier = <T>[];
  for (final item in items) {
    if (isToday(item)) {
      today.add(item);
    } else {
      earlier.add(item);
    }
  }
  return [
    if (today.isNotEmpty) (HubDaySection.today, List<T>.unmodifiable(today)),
    if (earlier.isNotEmpty)
      (HubDaySection.earlier, List<T>.unmodifiable(earlier)),
  ];
}

/// Aggregates distinct dynamic source filter pills from notification items.
List<HubFilterSource> extractHubFilterSources<T>(
  Iterable<T> items, {
  required String Function(T item) nameOf,
  required bool Function(T item) unreadOf,
  required HubChannelKind Function(T item) kindOf,
}) {
  final counts = <String, int>{};
  final kinds = <String, HubChannelKind>{};
  for (final item in items) {
    final name = nameOf(item).trim();
    if (name.isEmpty) continue;
    counts[name] = (counts[name] ?? 0) + (unreadOf(item) ? 1 : 0);
    kinds.putIfAbsent(name, () => kindOf(item));
  }
  return [
    for (final entry in counts.entries)
      HubFilterSource(
        id: entry.key,
        label: entry.key,
        unreadCount: entry.value,
        kind: kinds[entry.key] ?? HubChannelKind.system,
      ),
  ];
}
