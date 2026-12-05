/// Pure-Dart calendar, `.ics` agenda, and notification formatting helpers
/// kept free of Flutter imports so every rule is verified by `dart test`.
library;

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

/// A local calendar event parsed from an `.ics` file (`VEVENT`).
final class LocalCalendarEvent {
  const LocalCalendarEvent({
    required this.uid,
    required this.summary,
    required this.start,
    this.end,
    this.allDay = false,
    this.location = '',
  });

  final String uid;
  final String summary;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final String location;

  /// Formats start time as `HH:mm`, or `All day` for date-only events.
  String get timeLabel {
    if (allDay) return 'All day';
    final hh = start.hour.toString().padLeft(2, '0');
    final mm = start.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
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

/// Formats a tabular top-bar clock readout: `EEE d MMM  HH:mm`.
String formatBarClockDate(DateTime dt) {
  final day = _shortWeekdays[dt.weekday - 1];
  final month = _shortMonths[dt.month - 1];
  return '$day ${dt.day} $month';
}

/// Formats `HH:mm` with zero-padded 24-hour digits.
String formatBarClockTime(DateTime dt) {
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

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
  final thursday = normalized.add(Duration(days: 4 - normalized.weekday));
  final jan1 = DateTime.utc(thursday.year, 1, 1);
  final dayOfYear = thursday.difference(jan1).inDays + 1;
  return ((dayOfYear - 1) ~/ 7) + 1;
}

/// Formats a compact relative timestamp in plain human words.
String formatRelativeAgo(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes} min';
  if (d.inDays < 1) return '${d.inHours} h';
  return '${d.inDays} d';
}

/// Formats a notification row timestamp: `HH:mm` for today, `Yesterday`,
/// short weekday within 6 days, and `d Mon` for older items.
String formatNotificationTimestamp(DateTime then, DateTime now) {
  if (isSameCalendarDay(then, now)) {
    return formatBarClockTime(then);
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

/// Recognizes notification action keys/labels that support inline reply.
bool isReplyActionKey(String key, String label) {
  final k = key.trim().toLowerCase();
  final l = label.trim().toLowerCase();
  return k == 'reply' ||
      k == 'inline-reply' ||
      k.startsWith('reply') ||
      l == 'reply' ||
      l == 'message';
}

/// Recognizes primary call-to-action buttons (`Accept`, `Open`, `Answer`, etc.).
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

/// Recognizes low-emphasis dismissive actions (`Decline`, `Ignore`, `Later`).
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

/// Lightweight local RFC 5545 `.ics` `VEVENT` parser (zero cloud dependencies).
/// Handles unfolded lines, `DTSTART`/`DTEND` (date-only and UTC/local datetime),
/// `SUMMARY`, `LOCATION`, and `UID`.
List<LocalCalendarEvent> parseIcsContent(String content) {
  // RFC 5545 line unfolding: CRLF/LF followed by a single space or tab.
  final unfolded = content
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'\n[ \t]'), '');
  final lines = unfolded.split('\n');
  final events = <LocalCalendarEvent>[];
  var inEvent = false;
  var uid = '';
  var summary = '';
  var location = '';
  DateTime? start;
  DateTime? end;
  var allDay = false;

  for (final raw in lines) {
    final line = raw.trim();
    if (line == 'BEGIN:VEVENT') {
      inEvent = true;
      uid = '';
      summary = '';
      location = '';
      start = null;
      end = null;
      allDay = false;
      continue;
    }
    if (line == 'END:VEVENT') {
      if (inEvent && start != null && summary.isNotEmpty) {
        events.add(
          LocalCalendarEvent(
            uid: uid.isEmpty ? '${start.millisecondsSinceEpoch}-$summary' : uid,
            summary: summary,
            start: start,
            end: end,
            allDay: allDay,
            location: location,
          ),
        );
      }
      inEvent = false;
      continue;
    }
    if (!inEvent) continue;
    final colon = line.indexOf(':');
    if (colon <= 0) continue;
    final prop = line.substring(0, colon);
    final value = line.substring(colon + 1);
    final name = prop.split(';').first.toUpperCase();
    switch (name) {
      case 'UID':
        uid = value.trim();
      case 'SUMMARY':
        summary = _unescapeIcsText(value.trim());
      case 'LOCATION':
        location = _unescapeIcsText(value.trim());
      case 'DTSTART':
        final parsed = _parseIcsDate(value.trim(), prop);
        if (parsed != null) {
          start = parsed.$1;
          allDay = parsed.$2;
        }
      case 'DTEND':
        final parsed = _parseIcsDate(value.trim(), prop);
        if (parsed != null) end = parsed.$1;
    }
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return events;
}

/// Returns all events falling on [day] (by local calendar day).
List<LocalCalendarEvent> eventsOnDay(
  Iterable<LocalCalendarEvent> events,
  DateTime day,
) => [
  for (final e in events)
    if (isSameCalendarDay(e.start, day)) e,
];

/// Returns the next upcoming event at or after [now] within [horizon].
LocalCalendarEvent? nextUpcomingEvent(
  Iterable<LocalCalendarEvent> events,
  DateTime now, {
  Duration horizon = const Duration(days: 7),
}) {
  final limit = now.add(horizon);
  LocalCalendarEvent? best;
  for (final e in events) {
    final end = e.end ?? e.start.add(const Duration(hours: 1));
    if (end.isBefore(now) || e.start.isAfter(limit)) continue;
    if (best == null || e.start.isBefore(best.start)) best = e;
  }
  return best;
}

String _unescapeIcsText(String text) => text
    .replaceAll(r'\n', ' ')
    .replaceAll(r'\N', ' ')
    .replaceAll(r'\,', ',')
    .replaceAll(r'\;', ';')
    .replaceAll(r'\\', r'\');

(DateTime, bool)? _parseIcsDate(String raw, String prop) {
  // Date-only: YYYYMMDD (e.g. DTSTART;VALUE=DATE:20261205)
  final dateOnly = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(raw);
  if (dateOnly != null || prop.toUpperCase().contains('VALUE=DATE')) {
    if (dateOnly == null) return null;
    return (
      DateTime(
        int.parse(dateOnly.group(1)!),
        int.parse(dateOnly.group(2)!),
        int.parse(dateOnly.group(3)!),
      ),
      true,
    );
  }
  // Date-time: YYYYMMDDTHHMMSS(Z)?
  final dt = RegExp(r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z)?$')
      .firstMatch(raw);
  if (dt == null) return null;
  final y = int.parse(dt.group(1)!);
  final m = int.parse(dt.group(2)!);
  final d = int.parse(dt.group(3)!);
  final hh = int.parse(dt.group(4)!);
  final mm = int.parse(dt.group(5)!);
  final ss = int.parse(dt.group(6)!);
  final isUtc = dt.group(7) == 'Z';
  final parsed = isUtc
      ? DateTime.utc(y, m, d, hh, mm, ss).toLocal()
      : DateTime(y, m, d, hh, mm, ss);
  return (parsed, false);
}
