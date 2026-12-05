import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'bar_math.dart';

export 'bar_math.dart' show normalizeBarAppId;

/// `org.gnome.Nautilus.desktop` and `org.gnome.nautilus` are the same app.
String normalizeAppId(String id) => normalizeBarAppId(id);

/// What an app's notifications say about it, for its pill in the bar.
@immutable
class AppSignal {
  const AppSignal({
    this.progress,
    this.needsYou = false,
    this.needsAttention = false,
    this.unreadCount = 0,
    this.hasCritical = false,
  });

  /// 0 to 1 while the app reports a job in progress.
  final double? progress;

  /// True when the app has unread items or explicitly needs user attention.
  final bool needsYou;

  /// True when the app has an urgent, incoming-call, or actionable prompt
  /// that warrants the tertiary/error attention badge rather than a soft
  /// primary unread dot.
  final bool needsAttention;

  /// Number of unread notifications matching this app.
  final int unreadCount;

  /// At least one unread notification has critical urgency or incoming call.
  final bool hasCritical;

  /// Convenience flag for rendering the soft primary unread indicator dot.
  bool get hasUnread => unreadCount > 0;

  @override
  bool operator ==(Object other) =>
      other is AppSignal &&
      other.progress == progress &&
      other.needsYou == needsYou &&
      other.needsAttention == needsAttention &&
      other.unreadCount == unreadCount &&
      other.hasCritical == hasCritical;

  @override
  int get hashCode =>
      Object.hash(progress, needsYou, needsAttention, unreadCount, hasCritical);
}

/// Every key an app's notifications can be found under: its desktop entry,
/// and its name, both normalized.
Iterable<String> _keysOf(DesktopNotification n) sync* {
  if (n.desktopEntry.isNotEmpty) yield normalizeAppId(n.desktopEntry);
  if (n.appName.isNotEmpty) yield normalizeAppId(n.appName);
}

/// Pure computation of per-app signals from notification state.
Map<String, AppSignal> computeAppSignals(DesktopNotificationsState state) {
  final progress = <String, double>{};
  final attention = <String>{};
  final critical = <String>{};
  for (final n in state.active.values) {
    if (n.hasProgress) {
      final value = (n.progress / 100).clamp(0.0, 1.0);
      for (final key in _keysOf(n)) {
        progress[key] = value;
      }
    }
    final isUrgent =
        n.urgency == DesktopNotificationUrgency.critical || n.incomingCall;
    if (isUrgent || n.actions.isNotEmpty) {
      for (final key in _keysOf(n)) {
        attention.add(key);
        if (isUrgent) critical.add(key);
      }
    }
  }
  final unreadCounts = <String, int>{};
  for (final record in state.history) {
    if (!record.unread) continue;
    final n = record.notification;
    final isUrgent =
        n.urgency == DesktopNotificationUrgency.critical || n.incomingCall;
    for (final key in _keysOf(n)) {
      unreadCounts[key] = (unreadCounts[key] ?? 0) + 1;
      if (isUrgent) {
        critical.add(key);
        attention.add(key);
      }
    }
  }
  return {
    for (final key in {...progress.keys, ...unreadCounts.keys, ...attention})
      key: AppSignal(
        progress: progress[key],
        needsYou: (unreadCounts[key] ?? 0) > 0 || attention.contains(key),
        needsAttention: attention.contains(key),
        unreadCount: unreadCounts[key] ?? 0,
        hasCritical: critical.contains(key),
      ),
  };
}

/// Signals by normalized app id. Progress comes from live notifications that
/// carry a progress value; "needs you" and unread counts come from live
/// notification state.
final appSignalsProvider = Provider<Map<String, AppSignal>>((ref) {
  final state = ref.watch(desktopNotificationsProvider);
  return computeAppSignals(state);
});

/// The signal for a window's app id. Matches the desktop entry exactly, or
/// the last part of a reverse-domain id against an app name.
AppSignal? signalFor(Map<String, AppSignal> signals, String appId) {
  if (signals.isEmpty) return null;
  final id = normalizeAppId(appId);
  return signals[id] ?? signals[id.split('.').last];
}
