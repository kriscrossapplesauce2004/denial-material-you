import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `org.gnome.Nautilus.desktop` and `org.gnome.nautilus` are the same app.
String normalizeAppId(String id) =>
    id.trim().toLowerCase().replaceFirst(RegExp(r'\.desktop$'), '');

/// Live `com.canonical.Unity.LauncherEntry.Update` signal pushed by
/// `dmy-daemon` (`launcher_signals.rs`) or tests.
@immutable
class UnityLauncherSignal {
  const UnityLauncherSignal({
    required this.appId,
    this.progress,
    this.progressVisible = false,
    this.count,
    this.countVisible = false,
    this.urgent = false,
  });

  final String appId;
  final double? progress;
  final bool progressVisible;
  final int? count;
  final bool countVisible;
  final bool urgent;

  double? get effectiveProgress =>
      progressVisible && progress != null ? progress!.clamp(0.0, 1.0) : null;

  int? get effectiveCount =>
      countVisible && count != null && count! > 0 ? count : null;

  @override
  bool operator ==(Object other) =>
      other is UnityLauncherSignal &&
      other.appId == appId &&
      other.progress == progress &&
      other.progressVisible == progressVisible &&
      other.count == count &&
      other.countVisible == countVisible &&
      other.urgent == urgent;

  @override
  int get hashCode => Object.hash(
    appId,
    progress,
    progressVisible,
    count,
    countVisible,
    urgent,
  );
}

/// Controller for live Unity LauncherEntry D-Bus signals. Wired by `lib/src/ipc/`
/// when `dmy-daemon` is online; stays empty cleanly when offline.
class UnityLauncherSignalsController
    extends Notifier<Map<String, UnityLauncherSignal>> {
  @override
  Map<String, UnityLauncherSignal> build() => const {};

  void updateSignal(UnityLauncherSignal signal) {
    final key = normalizeAppId(signal.appId);
    if (key.isEmpty) return;
    if (signal.effectiveProgress == null &&
        signal.effectiveCount == null &&
        !signal.urgent) {
      if (!state.containsKey(key)) return;
      final next = Map<String, UnityLauncherSignal>.of(state)..remove(key);
      state = Map.unmodifiable(next);
      return;
    }
    if (state[key] == signal) return;
    state = Map.unmodifiable({...state, key: signal});
  }

  void clearApp(String appId) {
    final key = normalizeAppId(appId);
    if (!state.containsKey(key)) return;
    final next = Map<String, UnityLauncherSignal>.of(state)..remove(key);
    state = Map.unmodifiable(next);
  }

  void clearAll() {
    if (state.isEmpty) return;
    state = const {};
  }
}

final unityLauncherSignalsProvider =
    NotifierProvider<
      UnityLauncherSignalsController,
      Map<String, UnityLauncherSignal>
    >(UnityLauncherSignalsController.new);

/// Combined per-app signals for top-bar `AppPills`: Unity LauncherEntry
/// progress/count/urgent signals merged with active desktop notifications.
@immutable
class AppSignal {
  const AppSignal({
    this.progress,
    this.count,
    this.urgent = false,
    this.needsYou = false,
    this.unreadCount = 0,
    this.hasCritical = false,
  });

  /// 0 to 1 while the app reports a job in progress (Unity or notification).
  final double? progress;

  /// Explicit badge count from `com.canonical.Unity.LauncherEntry` (`> 0`).
  final int? count;

  /// Whether the app requests urgent attention (`tertiary` indicator dot).
  final bool urgent;

  /// The app has an unread notification.
  final bool needsYou;

  /// Number of unread notifications for this app.
  final int unreadCount;

  /// Whether any unread/active notification is critical urgency.
  final bool hasCritical;

  bool get hasUnread => unreadCount > 0 || needsYou;
  bool get needsAttention => urgent || hasCritical;

  @override
  bool operator ==(Object other) =>
      other is AppSignal &&
      other.progress == progress &&
      other.count == count &&
      other.urgent == urgent &&
      other.needsYou == needsYou &&
      other.unreadCount == unreadCount &&
      other.hasCritical == hasCritical;

  @override
  int get hashCode =>
      Object.hash(progress, count, urgent, needsYou, unreadCount, hasCritical);
}

Iterable<String> _keysOf(DesktopNotification n) sync* {
  if (n.desktopEntry.isNotEmpty) yield normalizeAppId(n.desktopEntry);
  if (n.appName.isNotEmpty) yield normalizeAppId(n.appName);
}

/// Signals by normalized app id, merging real `com.canonical.Unity.LauncherEntry`
/// D-Bus signals with desktop notification progress and unread counts.
final appSignalsProvider = Provider<Map<String, AppSignal>>((ref) {
  final state = ref.watch(desktopNotificationsProvider);
  final unity = ref.watch(unityLauncherSignalsProvider);
  final progress = <String, double>{};
  final counts = <String, int>{};
  final urgentKeys = <String>{};

  for (final entry in unity.entries) {
    final p = entry.value.effectiveProgress;
    if (p != null) progress[entry.key] = p;
    final c = entry.value.effectiveCount;
    if (c != null) counts[entry.key] = c;
    if (entry.value.urgent) urgentKeys.add(entry.key);
  }

  for (final n in state.active.values) {
    if (n.hasProgress) {
      final value = (n.progress / 100).clamp(0.0, 1.0);
      for (final key in _keysOf(n)) {
        progress.putIfAbsent(key, () => value);
      }
    }
  }

  final unreadCounts = <String, int>{};
  final criticalKeys = <String>{};
  for (final record in state.history) {
    if (!record.unread) continue;
    final isCritical =
        record.notification.urgency == DesktopNotificationUrgency.critical;
    for (final key in _keysOf(record.notification)) {
      unreadCounts[key] = (unreadCounts[key] ?? 0) + 1;
      if (isCritical) criticalKeys.add(key);
    }
  }

  final allKeys = {
    ...progress.keys,
    ...counts.keys,
    ...urgentKeys,
    ...unreadCounts.keys,
  };
  return {
    for (final key in allKeys)
      key: AppSignal(
        progress: progress[key],
        count: counts[key],
        urgent: urgentKeys.contains(key),
        needsYou: (unreadCounts[key] ?? 0) > 0,
        unreadCount: unreadCounts[key] ?? 0,
        hasCritical: criticalKeys.contains(key),
      ),
  };
});

/// The signal for a window's app id. Matches the desktop entry exactly, or
/// the last part of a reverse-domain id against an app name.
AppSignal? signalFor(Map<String, AppSignal> signals, String appId) {
  if (signals.isEmpty) return null;
  final id = normalizeAppId(appId);
  return signals[id] ?? signals[id.split('.').last];
}
