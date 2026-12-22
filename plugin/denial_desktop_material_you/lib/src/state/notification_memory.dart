import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/models.dart' show DesktopNotification;
import 'package:denial_flutter_sdk/state.dart';

/// A notification that has left the shade.
@immutable
class ClearedNotification {
  const ClearedNotification(this.notification, this.at);

  final DesktopNotification notification;
  final DateTime at;
}

/// What was swiped away last, newest first, to read again. It is held in
/// memory alone and ends with the session.
final clearedNotificationsProvider =
    NotifierProvider<ClearedNotifications, List<ClearedNotification>>(
      ClearedNotifications.new,
    );

class ClearedNotifications extends Notifier<List<ClearedNotification>> {
  static const limit = 20;

  @override
  List<ClearedNotification> build() {
    ref.listen(desktopNotificationsProvider, (before, now) {
      if (before == null || identical(before.history, now.history)) return;
      final time = DateTime.now();
      final gone = [
        for (final record in before.history)
          if (!now.active.containsKey(record.notification.id) &&
              _worthKeeping(record.notification))
            ClearedNotification(record.notification, time),
      ];
      if (gone.isEmpty) return;
      final words = {for (final entry in gone) _words(entry.notification)};
      state = List.unmodifiable(
        [
          ...gone,
          // The same words twice help nobody.
          for (final entry in state)
            if (!words.contains(_words(entry.notification))) entry,
        ].take(limit),
      );
    });
    return const [];
  }

  static Object _words(DesktopNotification notification) =>
      (notification.appName, notification.summary, notification.body);

  /// Neither a progress bar that is done nor a call that has ended.
  static bool _worthKeeping(DesktopNotification notification) =>
      notification.clearable &&
      !notification.hasProgress &&
      !notification.incomingCall &&
      !notification.transient;

  void clear() => state = const [];
}

/// Whether the shade shows what has left it, under the list.
final recentNotificationsOpenProvider =
    NotifierProvider<RecentNotificationsOpen, bool>(
      RecentNotificationsOpen.new,
    );

class RecentNotificationsOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;

  void close() => state = false;
}

/// Notifications put off until later, by id, and when each comes back. The
/// app's notification stays open meanwhile, so all its actions still work.
final snoozedNotificationsProvider =
    NotifierProvider<SnoozedNotifications, Map<int, DateTime>>(
      SnoozedNotifications.new,
    );

class SnoozedNotifications extends Notifier<Map<int, DateTime>> {
  final _timers = <int, Timer>{};

  @override
  Map<int, DateTime> build() {
    ref.onDispose(() {
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    });
    ref.listen(desktopNotificationsProvider.select((state) => state.active), (
      _,
      active,
    ) {
      // Its app may have closed it in the meantime.
      final gone = state.keys.where((id) => !active.containsKey(id));
      for (final id in gone.toList()) {
        _forget(id);
      }
    });
    return const {};
  }

  void snooze(int id, Duration length) {
    _timers[id]?.cancel();
    _timers[id] = Timer(length, () => wake(id, remind: true));
    state = Map.unmodifiable({...state, id: DateTime.now().add(length)});
  }

  /// Puts it back into the shade; [remind] shows it as when it came.
  void wake(int id, {bool remind = false}) {
    if (!state.containsKey(id)) return;
    _forget(id);
    if (remind && !ref.read(desktopNotificationsProvider).doNotDisturb) {
      ref.read(dueNotificationProvider.notifier).announce(id);
    }
  }

  /// Clears what the lists show. What was put off comes back all the same.
  void clearOthers() {
    final notifications = ref.read(desktopNotificationsProvider.notifier);
    if (state.isEmpty) {
      notifications.clearAll();
      return;
    }
    final history = ref.read(desktopNotificationsProvider).history;
    for (final record in history.toList()) {
      final notification = record.notification;
      if (notification.clearable && !state.containsKey(notification.id)) {
        notifications.dismissFromHistory(notification.id);
      }
    }
  }

  /// Clears a group the same way.
  bool dismissGroup(String key) {
    final notifications = ref.read(desktopNotificationsProvider.notifier);
    final group = ref
        .read(desktopNotificationsProvider)
        .groups
        .where((group) => group.key == key)
        .firstOrNull;
    if (group == null ||
        !group.records.any((r) => state.containsKey(r.notification.id))) {
      return notifications.dismissGroupFromHistory(key);
    }
    var dismissed = false;
    for (final record in group.records.toList()) {
      final notification = record.notification;
      if (!notification.clearable || state.containsKey(notification.id)) {
        continue;
      }
      dismissed =
          notifications.dismissFromHistory(notification.id) || dismissed;
    }
    return dismissed;
  }

  void _forget(int id) {
    _timers.remove(id)?.cancel();
    state = Map.unmodifiable({...state}..remove(id));
  }
}

/// The snoozed notification that has just come back, for the popup.
final dueNotificationProvider = NotifierProvider<DueNotification, int?>(
  DueNotification.new,
);

class DueNotification extends Notifier<int?> {
  @override
  int? build() => null;

  void announce(int id) => state = id;

  /// Its popup has had its time.
  void done(int id) {
    if (state == id) state = null;
  }

  // The same one may be put off twice.
  @override
  bool updateShouldNotify(int? previous, int? next) => true;
}

/// How many notifications the lists show that nobody has read.
final unreadNotificationsProvider = Provider<int>((ref) {
  final snoozed = ref.watch(snoozedNotificationsProvider);
  return ref.watch(
    desktopNotificationsProvider.select(
      (state) => state.history
          .where(
            (record) =>
                record.unread && !snoozed.containsKey(record.notification.id),
          )
          .length,
    ),
  );
});

/// [groups] without what is put off until later.
List<DesktopNotificationGroup> withoutSnoozed(
  List<DesktopNotificationGroup> groups,
  Map<int, DateTime> snoozed,
) {
  if (snoozed.isEmpty) return groups;
  bool here(DesktopNotificationRecord record) =>
      !snoozed.containsKey(record.notification.id);
  return [
    for (final group in groups)
      if (group.members.every(here))
        group
      else if (group.members.where(here).toList() case final left
          when left.isNotEmpty)
        DesktopNotificationGroup(
          key: group.key,
          members: left,
          summary: group.summary,
        ),
  ];
}
