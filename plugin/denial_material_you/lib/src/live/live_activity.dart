/// Something going on right now that the top bar shows as a pill. Plain data,
/// free of Flutter so it can be tested.
library;

enum LiveKind {
  timer('Timers'),
  download('Downloads'),
  job('Copies and other jobs'),
  drive('USB drives'),
  microphone('Microphone in use'),
  memory('Memory almost full');

  const LiveKind(this.label);

  /// What the menu that hides a kind calls it.
  final String label;
}

enum LiveState { running, paused, done, failed }

enum LiveAction {
  open('Open'),
  showInFolder('Show in folder'),
  addMinute('Add a minute'),
  pause('Pause'),
  resume('Resume'),
  mute('Mute the microphone'),
  unmute('Unmute the microphone'),
  eject('Eject'),
  cancel('Cancel'),
  dismiss('Dismiss');

  const LiveAction(this.label);
  final String label;
}

final class LiveActivity {
  const LiveActivity({
    required this.id,
    required this.kind,
    required this.title,
    this.detail = '',
    this.short = '',
    this.progress,
    this.state = LiveState.running,
    this.appId = '',
    this.path = '',
    this.actions = const [],
  });

  final String id;
  final LiveKind kind;
  final String title;
  final String detail;

  /// The few characters the pill has room for, such as `42%`.
  final String short;

  /// 0 to 1, or null when nobody knows how much is left.
  final double? progress;
  final LiveState state;
  final String appId;

  /// The file [LiveAction.open] opens.
  final String path;

  /// The first one is what a click on the card does, when it is safe to do by
  /// accident; see [tapAction].
  final List<LiveAction> actions;

  LiveAction? get tapAction =>
      actions.contains(LiveAction.open) ? LiveAction.open : null;

  /// Whether a ring with an end makes sense. A plugged in drive or a
  /// microphone in use just is.
  bool get hasRing => switch (kind) {
    LiveKind.microphone => false,
    LiveKind.drive => state != LiveState.running || progress != null,
    _ => true,
  };

  @override
  bool operator ==(Object other) =>
      other is LiveActivity &&
      other.id == id &&
      other.kind == kind &&
      other.title == title &&
      other.detail == detail &&
      other.short == short &&
      other.progress == progress &&
      other.state == state &&
      other.appId == appId &&
      other.path == path &&
      other.actions.length == actions.length &&
      other.actions.every(actions.contains);

  @override
  int get hashCode => Object.hash(id, kind, title, detail, progress, state);
}

/// `3.2 MB`, with a decimal only where it says something.
String formatBytes(num bytes) {
  const units = ['B', 'kB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 999.5 && unit < units.length - 1) {
    value /= 1000;
    unit++;
  }
  final digits = unit < 2 || value >= 99.95 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

/// `25 s left`, `4 min left`.
String formatTimeLeft(Duration left) {
  if (left.inSeconds < 60) {
    return '${left.inSeconds < 1 ? 1 : left.inSeconds} s left';
  }
  if (left.inMinutes < 60) return '${(left.inSeconds / 60).round()} min left';
  final hours = left.inHours;
  final minutes = left.inMinutes - hours * 60;
  return minutes == 0 ? '$hours h left' : '$hours h $minutes min left';
}

/// `4:09` or `1:04:09`.
String formatCountdown(Duration left) {
  // Rounded up, so a five minute timer starts at 5:00 and rings at 0:00.
  final total = left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  final h = total ~/ 3600, m = total ~/ 60 % 60, s = total % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// `1.0 of 2.4 GB`, naming the unit once when both share it.
String _doneOf(String done, String total) {
  final unit = done.split(' ').last;
  return total.endsWith(' $unit')
      ? '${done.substring(0, done.length - unit.length - 1)} of $total'
      : '$done of $total';
}

/// `41 MB of 120 MB · 3.2 MB/s · 25 s left`, leaving out what isn't known.
String transferDetail({
  required int done,
  int? total,
  double speed = 0,
  bool paused = false,
}) => [
  if (total != null && total > 0)
    _doneOf(formatBytes(done), formatBytes(total))
  else if (done > 0)
    formatBytes(done),
  if (paused)
    'Paused'
  else if (speed > 0) ...[
    '${formatBytes(speed)}/s',
    if (total != null && total > done)
      formatTimeLeft(Duration(seconds: ((total - done) / speed).ceil())),
  ],
].join(' · ');
