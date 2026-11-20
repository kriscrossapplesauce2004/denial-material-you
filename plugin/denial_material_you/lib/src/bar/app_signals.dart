import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `org.gnome.Nautilus.desktop` and `org.gnome.nautilus` are the same app.
String normalizeAppId(String id) =>
    id.trim().toLowerCase().replaceFirst(RegExp(r'\.desktop$'), '');

/// What an app's notifications say about it, for its pill in the bar.
@immutable
class AppSignal {
  const AppSignal({this.progress, this.needsYou = false});

  /// 0 to 1 while the app reports a job in progress.
  final double? progress;

  /// The app has an unread notification.
  final bool needsYou;

  @override
  bool operator ==(Object other) =>
      other is AppSignal &&
      other.progress == progress &&
      other.needsYou == needsYou;

  @override
  int get hashCode => Object.hash(progress, needsYou);
}

/// Every key an app's notifications can be found under: its desktop entry,
/// and its name, both normalized.
Iterable<String> _keysOf(DesktopNotification n) sync* {
  if (n.desktopEntry.isNotEmpty) yield normalizeAppId(n.desktopEntry);
  if (n.appName.isNotEmpty) yield normalizeAppId(n.appName);
}

/// Signals by normalized app id. Progress comes from live notifications that
/// carry a progress value; "needs you" from unread history.
final appSignalsProvider = Provider<Map<String, AppSignal>>((ref) {
  final state = ref.watch(desktopNotificationsProvider);
  final progress = <String, double>{};
  for (final n in state.active.values) {
    if (!n.hasProgress) continue;
    final value = (n.progress / 100).clamp(0.0, 1.0);
    for (final key in _keysOf(n)) {
      progress[key] = value;
    }
  }
  final unread = <String>{};
  for (final record in state.history) {
    if (record.unread) unread.addAll(_keysOf(record.notification));
  }
  return {
    for (final key in {...progress.keys, ...unread})
      key: AppSignal(progress: progress[key], needsYou: unread.contains(key)),
  };
});

/// The signal for a window's app id. Matches the desktop entry exactly, or
/// the last part of a reverse-domain id against an app name.
AppSignal? signalFor(Map<String, AppSignal> signals, String appId) {
  if (signals.isEmpty) return null;
  final id = normalizeAppId(appId);
  return signals[id] ?? signals[id.split('.').last];
}
