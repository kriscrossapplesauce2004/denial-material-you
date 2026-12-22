import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_icon_locator.dart';
import 'home_preferences.dart';

/// The unread notifications home shows on its icons, the newest first.
@immutable
class HomeNotifications {
  const HomeNotifications(this._unread);

  static const none = HomeNotifications([]);

  final List<DesktopNotification> _unread;

  /// Those of [item], or of any app in it when it is a folder.
  Iterable<DesktopNotification> of(HomeGridItem item) => _unread.isEmpty
      ? const []
      : _unread.where(
          (notification) => item.apps.any((app) => _isFrom(notification, app)),
        );

  bool any(HomeGridItem item) => of(item).isNotEmpty;

  static bool _isFrom(DesktopNotification notification, HomeGridItem item) {
    final entry = notification.desktopEntry;
    final app = item.app;
    // The entry names the app for certain; the name decides without one.
    if (entry.isEmpty) {
      final name = (app?.name ?? item.localApp?.title ?? '').toLowerCase();
      return name.isNotEmpty && notification.appName.toLowerCase() == name;
    }
    final identity = launcherAppIdentity(entry);
    return [
      app?.id,
      app?.startupWmClass,
      item.localApp?.id,
    ].any((id) => id != null && launcherAppIdentity(id) == identity);
  }

  @override
  bool operator ==(Object other) =>
      other is HomeNotifications && listEquals(other._unread, _unread);

  @override
  int get hashCode => Object.hashAll(_unread);
}

/// What the shade holds and nobody has looked at yet. Progress and passing
/// notes are no reason to open an app. Empty while the dots are switched off.
final homeNotificationsProvider = Provider<HomeNotifications>((ref) {
  if (!ref.watch(homeNotificationDotsEnabledProvider)) {
    return HomeNotifications.none;
  }
  final history = ref.watch(
    desktopNotificationsProvider.select((state) => state.history),
  );
  return HomeNotifications([
    for (final record in history)
      if (record.unread &&
          !record.notification.hasProgress &&
          !record.notification.transient &&
          !record.notification.groupSummary)
        record.notification,
  ]);
});
