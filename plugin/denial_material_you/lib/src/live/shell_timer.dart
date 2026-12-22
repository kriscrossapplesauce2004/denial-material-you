import 'dart:convert';

/// A countdown started from the launcher.
final class ShellTimer {
  const ShellTimer({
    required this.id,
    required this.label,
    required this.total,
    this.endsAt,
    this.left = Duration.zero,
    this.rung = false,
  });

  final int id;
  final String label;
  final Duration total;

  /// Null while paused, when [left] counts.
  final DateTime? endsAt;
  final Duration left;
  final bool rung;

  bool get paused => endsAt == null;

  Duration remaining(DateTime now) {
    final end = endsAt;
    if (end == null) return left;
    final rest = end.difference(now);
    return rest.isNegative ? Duration.zero : rest;
  }

  /// Empties as the time runs out.
  double progress(DateTime now) => total.inMilliseconds <= 0
      ? 0
      : (remaining(now).inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

  ShellTimer pause(DateTime now) =>
      ShellTimer(id: id, label: label, total: total, left: remaining(now));

  ShellTimer resume(DateTime now) =>
      ShellTimer(id: id, label: label, total: total, endsAt: now.add(left));

  ShellTimer ring() => ShellTimer(
    id: id,
    label: label,
    total: total,
    endsAt: endsAt,
    rung: true,
  );

  /// Also starts a timer that rang again.
  ShellTimer addMinute(DateTime now) {
    const minute = Duration(minutes: 1);
    final rest = remaining(now) + minute;
    return ShellTimer(
      id: id,
      label: label,
      total: rest > total ? rest : total,
      endsAt: paused ? null : now.add(rest),
      left: paused ? rest : Duration.zero,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'total': total.inMilliseconds,
    'ends': endsAt?.millisecondsSinceEpoch,
    'left': left.inMilliseconds,
  };

  static ShellTimer? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], total = json['total'], ends = json['ends'];
    if (id is! int || total is! int) return null;
    return ShellTimer(
      id: id,
      label: '${json['label'] ?? ''}',
      total: Duration(milliseconds: total),
      endsAt: ends is int ? DateTime.fromMillisecondsSinceEpoch(ends) : null,
      left: Duration(milliseconds: (json['left'] as int?) ?? 0),
    );
  }
}

String jsonEncodeTimers(List<Map<String, Object?>> timers) =>
    jsonEncode(timers);

List<ShellTimer> timersFromJson(String text) {
  try {
    final data = jsonDecode(text);
    return [
      if (data is List)
        for (final entry in data) ?ShellTimer.fromJson(entry),
    ];
  } on Object {
    return const [];
  }
}

/// Reads `timer 5m tea`, `5 min timer`, `timer 1h 30m` or `timer 10`, which is
/// in minutes. Null for anything else.
({Duration duration, String label})? parseTimerQuery(String query) {
  final text = query.trim().toLowerCase();
  if (text == 'pomodoro') {
    return (duration: const Duration(minutes: 25), label: 'Focus');
  }
  final word = RegExp(r'^timer\b|\btimer$').firstMatch(text);
  if (word == null) return null;
  // The label keeps the capitals it was typed with.
  final typed = query.trim();
  var rest = word.start == 0
      ? typed.substring(word.end).trim()
      : typed.substring(0, word.start).trim();
  rest = rest.replaceFirst(RegExp(r'^(for|of)\s+', caseSensitive: false), '');

  final part = RegExp(
    r'^(\d+(?:[.,]\d+)?)\s*'
    r'(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?![a-z])\s*',
    caseSensitive: false,
  );
  var seconds = 0.0;
  var found = false;
  for (;;) {
    final match = part.firstMatch(rest);
    if (match == null) break;
    found = true;
    final amount = double.parse(match[1]!.replaceAll(',', '.'));
    seconds +=
        amount *
        switch (match[2]!.toLowerCase()[0]) {
          'h' => 3600,
          'm' => 60,
          _ => 1,
        };
    rest = rest.substring(match.end);
  }
  if (!found) {
    final bare = RegExp(r'^(\d{1,3})(?:\s+|$)').firstMatch(rest);
    if (bare == null) return null;
    seconds = int.parse(bare[1]!) * 60;
    rest = rest.substring(bare.end);
  }
  if (seconds < 1 || seconds > 24 * 3600) return null;
  final label = rest
      .replaceFirst(RegExp(r'^(for|to)\s+', caseSensitive: false), '')
      .trim();
  return (duration: Duration(seconds: seconds.round()), label: label);
}

/// `5 minutes`, `1 hour 30 minutes`.
String spellDuration(Duration d) {
  String unit(int n, String name) => '$n $name${n == 1 ? '' : 's'}';
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return [
    if (h > 0) unit(h, 'hour'),
    if (m > 0) unit(m, 'minute'),
    if (s > 0) unit(s, 'second'),
  ].join(' ');
}
