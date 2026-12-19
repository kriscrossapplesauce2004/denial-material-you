/// Pure-Dart calendar, `.ics` agenda, and notification formatting helpers
/// kept free of Flutter imports so every rule is verified by `dart test`.
library;

/// Shared geometry for the Googlebook OS Calendar and Notifications flyouts,
/// matching [QsLayoutMetrics] so left and right panels share one solid surface
/// grammar (`408 px` width, `32 px` outer corners, `24 px` card corners).
abstract final class PanelShellMetrics {
  static const double width = 408.0;
  static const double panelRadius = 32.0;
  static const double panelPadding = 16.0;
  static const double cardOuterRadius = 24.0;
  static const double cardInnerRadius = 6.0;
  static const double cardJointGap = 3.0;
  static const double sectionGap = 12.0;
  static const double footerPillHeight = 40.0;
  static const double footerIconPillWidth = 56.0;
  static const double footerGap = 10.0;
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

/// A local calendar event parsed from an `.ics` file (`VEVENT`).
final class LocalCalendarEvent {
  const LocalCalendarEvent({
    required this.uid,
    required this.summary,
    required this.start,
    this.end,
    this.allDay = false,
    this.location = '',
    this.description = '',
    this.calendarName = '',
    this.sourcePath = '',
    this.rrule = '',
  });

  final String uid;
  final String summary;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final String location;
  final String description;
  final String calendarName;
  final String sourcePath;
  final String rrule;

  /// Formats start time as `HH:mm`, or `All day` for date-only events.
  String get timeLabel {
    if (allDay) return 'All day';
    final hh = start.hour.toString().padLeft(2, '0');
    final mm = start.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Formats `HH:mm – HH:mm` when an end time is present on the same day,
  /// otherwise [timeLabel].
  String get timeRangeLabel {
    if (allDay) return 'All day';
    final endTime = end;
    if (endTime == null ||
        !isSameCalendarDay(start, endTime) ||
        !endTime.isAfter(start)) {
      return timeLabel;
    }
    return '$timeLabel – ${formatBarClockTime(endTime)}';
  }

  /// Inclusive local calendar start day (midnight).
  DateTime get startDay => DateTime(start.year, start.month, start.day);

  /// Inclusive local calendar end day (midnight). Handles RFC 5545 exclusive
  /// all-day `DTEND` (e.g., `DTSTART:20260511`, `DTEND:20260514` => 3 days:
  /// May 11, 12, 13).
  DateTime get endDayInclusive {
    final endTime = end;
    if (endTime == null || !endTime.isAfter(start)) return startDay;
    if (allDay ||
        (endTime.hour == 0 && endTime.minute == 0 && endTime.second == 0)) {
      final prev = endTime.subtract(const Duration(days: 1));
      final prevDay = DateTime(prev.year, prev.month, prev.day);
      return prevDay.isBefore(startDay) ? startDay : prevDay;
    }
    return DateTime(endTime.year, endTime.month, endTime.day);
  }

  /// Total number of calendar days spanned by this event (`>= 1`).
  int get totalDays => endDayInclusive.difference(startDay).inDays + 1;

  /// Returns `Day k/N` when this event spans multiple days and [day] falls
  /// inside its span, or `null` for single-day events.
  String? daySpanLabel(DateTime day) {
    final total = totalDays;
    if (total <= 1) return null;
    final target = DateTime(day.year, day.month, day.day);
    final offset = target.difference(startDay).inDays;
    if (offset < 0 || offset >= total) return null;
    return 'Day ${offset + 1}/$total';
  }

  /// Returns a shifted copy of this event starting at [newStart].
  LocalCalendarEvent shiftedTo(DateTime newStart) {
    final duration = end?.difference(start);
    return LocalCalendarEvent(
      uid: uid,
      summary: summary,
      start: newStart,
      end: duration != null ? newStart.add(duration) : null,
      allDay: allDay,
      location: location,
      description: description,
      calendarName: calendarName,
      sourcePath: sourcePath,
      rrule: rrule,
    );
  }

  /// Stable palette index (`0..3`) derived from [calendarName] or [uid] so
  /// events from different local calendars get distinct harmonious accents.
  int get colorBucket {
    final key = calendarName.isNotEmpty ? calendarName : sourcePath;
    if (key.isEmpty) return 0;
    var hash = 0;
    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return hash % 4;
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

/// Short 3-letter weekday name (`Mon`..`Sun`) for `DateTime.weekday` (`1`..`7`).
String shortWeekdayName(int weekday) =>
    _shortWeekdays[(weekday - 1).clamp(0, 6)];

/// Short 3-letter month name (`Jan`..`Dec`) for `DateTime.month` (`1`..`12`).
String shortMonthName(int month) => _shortMonths[(month - 1).clamp(0, 11)];

/// Formats a tabular top-bar clock readout: `Mon, May 11`.
String formatBarClockDate(DateTime dt) {
  final day = _shortWeekdays[dt.weekday - 1];
  final month = _shortMonths[dt.month - 1];
  return '$day, $month ${dt.day}';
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

/// Extracts a 4–8 digit verification / OTP / 2FA code from notification text
/// only when verification context keywords are present, avoiding false
/// positives on ordinary dates, prices, or order numbers.
String? extractVerificationCode(String summary, String body) {
  final combined = '$summary $body';
  final lower = combined.toLowerCase();
  const keywords = <String>[
    'code',
    'otp',
    'pin',
    'passcode',
    'verification',
    'verify',
    '2fa',
    'two-factor',
    'one-time',
    'security',
    'login',
    'sign-in',
    'sign in',
    'authenticate',
  ];
  if (!keywords.any(lower.contains)) return null;

  // Match `G-482910`, `482-910`, `482 910`, or plain 4-8 digit tokens.
  final hyphenated = RegExp(r'\b(?:[A-Z]-)?(\d{3}[-\s]\d{3})\b')
      .firstMatch(combined);
  if (hyphenated != null) {
    return hyphenated.group(1)!.replaceAll(RegExp(r'[-\s]'), '');
  }
  final plain = RegExp(r'\b(\d{4,8})\b').allMatches(combined);
  for (final match in plain) {
    final token = match.group(1)!;
    // Skip plausible 4-digit calendar years (1900–2099).
    if (token.length == 4) {
      final year = int.tryParse(token);
      if (year != null && year >= 1900 && year <= 2099) continue;
    }
    return token;
  }
  return null;
}

/// Lightweight local RFC 5545 `.ics` `VEVENT` parser (zero cloud dependencies).
/// Handles unfolded lines, `X-WR-CALNAME`, `DTSTART`/`DTEND` (date-only and
/// UTC/local datetime), `SUMMARY`, `LOCATION`, `DESCRIPTION`, `RRULE`, and `UID`.
List<LocalCalendarEvent> parseIcsContent(
  String content, {
  String calendarName = '',
  String sourcePath = '',
}) {
  // RFC 5545 line unfolding: CRLF/LF followed by a single space or tab.
  final unfolded = content
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'\n[ \t]'), '');
  final lines = unfolded.split('\n');
  final events = <LocalCalendarEvent>[];
  var detectedCalName = calendarName;
  var inEvent = false;
  var uid = '';
  var summary = '';
  var location = '';
  var description = '';
  var rrule = '';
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
      description = '';
      rrule = '';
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
            description: description,
            calendarName: detectedCalName,
            sourcePath: sourcePath,
            rrule: rrule,
          ),
        );
      }
      inEvent = false;
      continue;
    }
    final colon = line.indexOf(':');
    if (colon <= 0) continue;
    final prop = line.substring(0, colon);
    final value = line.substring(colon + 1);
    final name = prop.split(';').first.toUpperCase();
    if (!inEvent) {
      if (name == 'X-WR-CALNAME' && value.trim().isNotEmpty) {
        detectedCalName = _unescapeIcsText(value.trim());
      }
      continue;
    }
    switch (name) {
      case 'UID':
        uid = value.trim();
      case 'SUMMARY':
        summary = _unescapeIcsText(value.trim());
      case 'LOCATION':
        location = _unescapeIcsText(value.trim());
      case 'DESCRIPTION':
        description = _unescapeIcsText(value.trim());
      case 'RRULE':
        rrule = value.trim();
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

/// Expands events (including basic RFC 5545 `RRULE` occurrences: `DAILY`,
/// `WEEKLY`, `MONTHLY`, `YEARLY` with optional `INTERVAL`, `COUNT`, `UNTIL`)
/// overlapping `[windowStart, windowEnd]`.
List<LocalCalendarEvent> expandEventsInRange(
  Iterable<LocalCalendarEvent> events,
  DateTime windowStart,
  DateTime windowEnd,
) {
  final startFloor = DateTime(
    windowStart.year,
    windowStart.month,
    windowStart.day,
  );
  final endCeil = DateTime(
    windowEnd.year,
    windowEnd.month,
    windowEnd.day,
    23,
    59,
    59,
  );
  final expanded = <LocalCalendarEvent>[];

  for (final event in events) {
    if (event.rrule.isEmpty) {
      if (!event.endDayInclusive.isBefore(startFloor) &&
          !event.startDay.isAfter(endCeil)) {
        expanded.add(event);
      }
      continue;
    }

    final parts = <String, String>{};
    for (final piece in event.rrule.split(';')) {
      final eq = piece.indexOf('=');
      if (eq > 0) {
        parts[piece.substring(0, eq).trim().toUpperCase()] = piece
            .substring(eq + 1)
            .trim()
            .toUpperCase();
      }
    }
    final freq = parts['FREQ'];
    final interval = (int.tryParse(parts['INTERVAL'] ?? '1') ?? 1).clamp(
      1,
      366,
    );
    final count = int.tryParse(parts['COUNT'] ?? '');
    final untilRaw = parts['UNTIL'];
    final until = untilRaw != null ? _parseIcsDate(untilRaw, '')?.$1 : null;

    if (freq == null) {
      if (!event.endDayInclusive.isBefore(startFloor) &&
          !event.startDay.isAfter(endCeil)) {
        expanded.add(event);
      }
      continue;
    }

    var cursor = event.start;
    var emitted = 0;
    const maxSteps = 2000;
    for (var step = 0; step < maxSteps; step++) {
      if (count != null && emitted >= count) break;
      if (until != null && cursor.isAfter(until)) break;
      if (cursor.isAfter(endCeil)) break;

      final instance = step == 0 ? event : event.shiftedTo(cursor);
      emitted++;
      if (!instance.endDayInclusive.isBefore(startFloor) &&
          !instance.startDay.isAfter(endCeil)) {
        expanded.add(instance);
      }

      cursor = switch (freq) {
        'DAILY' => DateTime(
          cursor.year,
          cursor.month,
          cursor.day + interval,
          cursor.hour,
          cursor.minute,
          cursor.second,
        ),
        'WEEKLY' => DateTime(
          cursor.year,
          cursor.month,
          cursor.day + 7 * interval,
          cursor.hour,
          cursor.minute,
          cursor.second,
        ),
        'MONTHLY' => _addMonthsPreservingDay(cursor, interval, event.start.day),
        'YEARLY' => DateTime(
          cursor.year + interval,
          event.start.month,
          _clampDayInMonth(
            cursor.year + interval,
            event.start.month,
            event.start.day,
          ),
          cursor.hour,
          cursor.minute,
          cursor.second,
        ),
        _ => endCeil.add(const Duration(days: 1)),
      };
    }
  }

  expanded.sort((a, b) {
    if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
    return a.start.compareTo(b.start);
  });
  return expanded;
}

int _clampDayInMonth(int year, int month, int desiredDay) {
  final lastDay = DateTime(year, month + 1, 0).day;
  return desiredDay > lastDay ? lastDay : desiredDay;
}

DateTime _addMonthsPreservingDay(DateTime dt, int deltaMonths, int anchorDay) {
  final totalMonths = dt.year * 12 + (dt.month - 1) + deltaMonths;
  final y = totalMonths ~/ 12;
  final m = (totalMonths % 12) + 1;
  final d = _clampDayInMonth(y, m, anchorDay);
  return DateTime(y, m, d, dt.hour, dt.minute, dt.second);
}

/// Returns all events falling on [day] (by local calendar day, including
/// multi-day spans and basic recurring events).
List<LocalCalendarEvent> eventsOnDay(
  Iterable<LocalCalendarEvent> events,
  DateTime day,
) {
  final target = DateTime(day.year, day.month, day.day);
  return expandEventsInRange(events, target, target);
}

/// Returns the next upcoming event at or after [now] within [horizon].
LocalCalendarEvent? nextUpcomingEvent(
  Iterable<LocalCalendarEvent> events,
  DateTime now, {
  Duration horizon = const Duration(days: 7),
}) {
  final list = upcomingEvents(events, now, horizon: horizon);
  return list.isEmpty ? null : list.first;
}

/// Returns upcoming events in `[now, now + horizon]`, sorted chronologically.
/// All-day and multi-day events active today stay visible until end of day.
List<LocalCalendarEvent> upcomingEvents(
  Iterable<LocalCalendarEvent> events,
  DateTime now, {
  Duration horizon = const Duration(days: 7),
  int maxCount = 6,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final limit = now.add(horizon);
  final expanded = expandEventsInRange(events, today, limit);
  final out = <LocalCalendarEvent>[];
  for (final e in expanded) {
    final end = e.allDay
        ? DateTime(
            e.endDayInclusive.year,
            e.endDayInclusive.month,
            e.endDayInclusive.day,
            23,
            59,
            59,
          )
        : (e.end ?? e.start.add(const Duration(hours: 1)));
    if (end.isBefore(now) || e.start.isAfter(limit)) continue;
    out.add(e);
  }
  out.sort((a, b) => a.start.compareTo(b.start));
  if (out.length > maxCount) return out.sublist(0, maxCount);
  return out;
}

/// Serializes [event] into an RFC 5545 `VEVENT` block.
String buildIcsVEvent(LocalCalendarEvent event, {DateTime? stamp}) {
  final dtStamp = (stamp ?? DateTime.now()).toUtc();
  String fmtUtc(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}T'
      '${d.hour.toString().padLeft(2, '0')}'
      '${d.minute.toString().padLeft(2, '0')}'
      '${d.second.toString().padLeft(2, '0')}Z';
  String fmtLocal(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}T'
      '${d.hour.toString().padLeft(2, '0')}'
      '${d.minute.toString().padLeft(2, '0')}'
      '${d.second.toString().padLeft(2, '0')}';
  String fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  final buf = StringBuffer()
    ..writeln('BEGIN:VEVENT')
    ..writeln('UID:${event.uid}')
    ..writeln('DTSTAMP:${fmtUtc(dtStamp)}');
  if (event.allDay) {
    buf.writeln('DTSTART;VALUE=DATE:${fmtDate(event.start)}');
    final endExclusive =
        event.end ??
        DateTime(event.start.year, event.start.month, event.start.day + 1);
    buf.writeln('DTEND;VALUE=DATE:${fmtDate(endExclusive)}');
  } else {
    buf.writeln('DTSTART:${fmtLocal(event.start)}');
    if (event.end != null) {
      buf.writeln('DTEND:${fmtLocal(event.end!)}');
    }
  }
  buf.writeln('SUMMARY:${_escapeIcsText(event.summary)}');
  if (event.location.trim().isNotEmpty) {
    buf.writeln('LOCATION:${_escapeIcsText(event.location.trim())}');
  }
  if (event.description.trim().isNotEmpty) {
    buf.writeln('DESCRIPTION:${_escapeIcsText(event.description.trim())}');
  }
  if (event.rrule.trim().isNotEmpty) {
    buf.writeln('RRULE:${event.rrule.trim()}');
  }
  buf.write('END:VEVENT');
  return buf.toString();
}

/// Inserts a serialized [event] into an existing `.ics` document (or creates a
/// fresh `VCALENDAR` envelope when [existing] is empty).
String insertVEventIntoIcs(
  String existing,
  LocalCalendarEvent event, {
  String calendarName = 'Personal',
  DateTime? stamp,
}) {
  final block = buildIcsVEvent(event, stamp: stamp);
  final trimmed = existing.trim();
  if (trimmed.isEmpty || !trimmed.contains('END:VCALENDAR')) {
    return 'BEGIN:VCALENDAR\n'
        'VERSION:2.0\n'
        'PRODID:-//Denial//Material You Calendar//EN\n'
        'X-WR-CALNAME:${_escapeIcsText(calendarName)}\n'
        '$block\n'
        'END:VCALENDAR\n';
  }
  final idx = trimmed.lastIndexOf('END:VCALENDAR');
  final before = trimmed.substring(0, idx).trimRight();
  return '$before\n$block\nEND:VCALENDAR\n';
}

/// Removes the `VEVENT` matching [uid] from an `.ics` document.
String removeVEventFromIcs(String content, String uid) {
  final normalized = content.replaceAll('\r\n', '\n');
  final lines = normalized.split('\n');
  final out = <String>[];
  var inEvent = false;
  var buffer = <String>[];
  var matched = false;

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed == 'BEGIN:VEVENT') {
      inEvent = true;
      matched = false;
      buffer = [line];
      continue;
    }
    if (inEvent) {
      buffer.add(line);
      if (trimmed.startsWith('UID:') && trimmed.substring(4).trim() == uid) {
        matched = true;
      }
      if (trimmed == 'END:VEVENT') {
        if (!matched) out.addAll(buffer);
        inEvent = false;
        buffer = [];
      }
      continue;
    }
    out.add(line);
  }
  if (inEvent) out.addAll(buffer);
  return out.join('\n');
}

/// Classifies a notification into the Googlebook OS `Silent` section
/// (`may6.jpg`, `7a.jpg`, `design/gbos/RESEARCH.md`).
///
/// Low-urgency, muted-sound, ongoing/history-only, or non-clearable system
/// notifications group under `Silent`; active alerts stay in the primary stack.
bool isSilentNotification({
  required bool lowUrgency,
  required bool suppressSound,
  required bool historyOnly,
  required bool clearable,
}) => lowUrgency || suppressSound || historyOnly || !clearable;

/// Compact relative notification age matching Googlebook OS (`4m`, `38m`,
/// `3h`, `2d`, `now`).
String formatCompactNotificationAge(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.isNegative || d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays < 1) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return '${then.day} ${_shortMonths[then.month - 1]}';
}

/// Snapshot of a dismissed notification kept for the inline History subpage.
final class NotificationHistoryEntry {
  const NotificationHistoryEntry({
    required this.id,
    required this.appName,
    required this.iconKey,
    required this.title,
    required this.body,
    required this.timestampMs,
    required this.dismissedAtMs,
    this.desktopEntry = '',
  });

  final int id;
  final String appName;
  final String iconKey;
  final String title;
  final String body;
  final int timestampMs;
  final int dismissedAtMs;
  final String desktopEntry;
}

/// Pure-Dart bounded ring buffer of dismissed notifications (newest first).
final class SessionNotificationHistory {
  const SessionNotificationHistory([
    this.entries = const <NotificationHistoryEntry>[],
  ]);

  static const int maxEntries = 40;

  final List<NotificationHistoryEntry> entries;

  bool get isEmpty => entries.isEmpty;

  /// Records [added] entries at the front, deduplicating by `(id, timestampMs)`
  /// and clamping to [maxEntries].
  SessionNotificationHistory record(Iterable<NotificationHistoryEntry> added) {
    final next = <NotificationHistoryEntry>[];
    final seen = <(int, int)>{};
    for (final entry in [...added, ...entries]) {
      final key = (entry.id, entry.timestampMs);
      if (!seen.add(key)) continue;
      next.add(entry);
      if (next.length >= maxEntries) break;
    }
    return SessionNotificationHistory(List.unmodifiable(next));
  }

  /// Removes a single entry identified by `(id, timestampMs)`.
  SessionNotificationHistory remove(int id, int timestampMs) =>
      SessionNotificationHistory(
        List.unmodifiable(
          entries.where((e) => !(e.id == id && e.timestampMs == timestampMs)),
        ),
      );

  SessionNotificationHistory clear() => const SessionNotificationHistory();
}

String _unescapeIcsText(String text) => text
    .replaceAll(r'\n', '\n')
    .replaceAll(r'\N', '\n')
    .replaceAll(r'\,', ',')
    .replaceAll(r'\;', ';')
    .replaceAll(r'\\', r'\');

String _escapeIcsText(String text) => text
    .replaceAll(r'\', r'\\')
    .replaceAll('\r\n', r'\n')
    .replaceAll('\n', r'\n')
    .replaceAll(',', r'\,')
    .replaceAll(';', r'\;');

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
