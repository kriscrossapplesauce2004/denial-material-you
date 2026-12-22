import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/models.dart' show DesktopNotification;
import 'package:denial_flutter_sdk/state.dart';

import 'notification_memory.dart';
import 'phone_desk.dart';
import 'reference_shell_controller.dart';
import 'reference_shell_presentation.dart';
import 'reference_shell_profile.dart';
import 'shown_banners.dart';

/// The notification over the phone's screen.
final class HeadsUp {
  const HeadsUp({this.notification, this.entry = 0});

  final DesktopNotification? notification;

  /// Counts what came in from the top. An update takes the place of what
  /// shows and keeps this.
  final int entry;
}

final headsUpProvider = NotifierProvider<HeadsUpController, HeadsUp>(
  HeadsUpController.new,
);

/// Lets every notification come in once, as Android does. It is kept apart
/// from the widget that draws it: the shade opening, the lock screen and a
/// rebuilt layer must not run an entrance a second time.
class HeadsUpController extends Notifier<HeadsUp> {
  static const shownFor = Duration(seconds: 5);

  /// How long the same words from the same app count as sent twice.
  static const repeatWindow = Duration(seconds: 5);

  /// Some apps close a notification and send it anew at once.
  static const _replaceGrace = Duration(milliseconds: 120);

  Timer? _timer;
  Timer? _grace;
  bool _held = false;
  int _entered = 0;

  /// One put off until now. The queue let go of it long ago.
  int? _reminder;
  final _waiting = <int, Timer>{};
  final _recent = <Object, Timer>{};

  @override
  HeadsUp build() {
    ref.onDispose(() {
      _timer?.cancel();
      _grace?.cancel();
      for (final timer in [..._waiting.values, ..._recent.values]) {
        timer.cancel();
      }
    });
    ref.listen(desktopNotificationsProvider, (_, _) => _update());
    // A monitor that goes leaves its popups to the phone.
    ref.listen(bannerPartsProvider, (_, _) => _update());
    // It remembers what goes only while someone listens.
    ref.listen(clearedNotificationsProvider, (_, _) {});
    ref.listen(dueNotificationProvider, (_, id) {
      // Without a phone the desktop's popups show it.
      if (id == null || !ref.read(_phoneProvider)) return;
      _remind(id);
      scheduleMicrotask(() {
        if (ref.mounted) ref.read(dueNotificationProvider.notifier).done(id);
      });
    });
    ref.listen(snoozedNotificationsProvider, (_, _) => _update());
    ref.listen(_coveredProvider, (_, _) => _update());
    ref.listen(_phoneProvider, (_, _) => _update());
    // Not from build itself, which may not change other providers.
    scheduleMicrotask(() {
      if (ref.mounted) _update();
    });
    return const HeadsUp();
  }

  /// True the first time [entry] is asked about.
  bool enter(int entry) {
    if (_entered == entry) return false;
    _entered = entry;
    return true;
  }

  /// A finger rests on it.
  void hold() {
    _held = true;
    _timer?.cancel();
  }

  void release() {
    _held = false;
    _arm(state.notification);
  }

  /// Takes it off the screen; it stays in the shade.
  void hide(int id) {
    if (id != _reminder) {
      _notifications.hideBanner(id);
      return;
    }
    _reminder = null;
    _update();
  }

  /// Shows a notification again that was put off until now.
  void _remind(int id) {
    final notification = ref.read(desktopNotificationsProvider).active[id];
    if (notification == null) return;
    _recent.remove(_words(notification))?.cancel();
    _reminder = id;
    // It went a while ago, so it comes in anew.
    _shownBanners.forget(id);
    _update();
  }

  DesktopNotificationsController get _notifications =>
      ref.read(desktopNotificationsProvider.notifier);

  ShownBanners get _shownBanners => ref.read(shownBannersProvider);

  static Object _words(DesktopNotification notification) => (
    notification.appName,
    notification.desktopEntry,
    notification.summary,
    notification.body,
  );

  void _update() {
    if (!ref.read(_phoneProvider)) {
      _show(null);
      return;
    }
    final all = ref.read(desktopNotificationsProvider);
    final parts = ref.read(bannerPartsProvider);
    final snoozed = ref.read(snoozedNotificationsProvider);
    bool here(int id) => parts[id] != ShellPart.desk;
    final reminder = all.active[_reminder];
    if (reminder == null) _reminder = null;
    final banners = [
      ?reminder,
      for (final banner in all.bannerNotifications)
        if (here(banner.id) &&
            banner.id != reminder?.id &&
            !snoozed.containsKey(banner.id))
          banner,
    ];
    final queue = all.bannerQueue.where(here).toList();
    final covered = ref.read(_coveredProvider);
    final ringing = banners.where((n) => n.incomingCall).firstOrNull;
    if (covered) {
      // The shade and the lock screen list them all. Only a call that still
      // rings may show afterwards.
      _reminder = null;
      _retire(queue, except: ringing?.id);
      _show(null);
      return;
    }

    final shown = state.notification;
    DesktopNotification? next = ringing;
    if (next == null) {
      for (final notification in banners) {
        final repeated =
            notification.id != shown?.id &&
            _recent.containsKey(_words(notification));
        if (!repeated ||
            (shown != null && _words(shown) == _words(notification))) {
          next = notification;
          break;
        }
      }
      _retire(queue, except: next?.id);
    } else {
      for (final notification in banners) {
        if (notification.id == next.id) continue;
        _waiting[notification.id] ??= Timer(shownFor, () {
          _waiting.remove(notification.id);
          hide(notification.id);
        });
      }
    }

    if (next == null &&
        shown != null &&
        !shown.incomingCall &&
        !all.active.containsKey(shown.id)) {
      _grace ??= Timer(_replaceGrace, () {
        _grace = null;
        _show(null);
      });
      return;
    }
    _show(next);
  }

  void _show(DesktopNotification? next) {
    _grace?.cancel();
    _grace = null;
    final shown = state.notification;
    if (identical(shown, next)) return;
    if (next == null) {
      _held = false;
      _timer?.cancel();
      state = HeadsUp(entry: state.entry);
      return;
    }
    _waiting.remove(next.id)?.cancel();
    final repeated = shown != null && _words(shown) == _words(next);
    final updates =
        shown != null &&
        (shown.id == next.id ||
            repeated ||
            (shown.groupKey.isNotEmpty && shown.groupKey == next.groupKey));
    _recent.remove(_words(next))?.cancel();
    final words = _words(next);
    _recent[words] = Timer(repeatWindow, () => _recent.remove(words));
    state = HeadsUp(
      notification: next,
      entry: updates ? state.entry : state.entry + 1,
    );
    if (!updates) _held = false;
    if (!updates && _shownBanners.arrived(next.id)) {
      // Up before, on the desktop or under a layer: it is simply here.
      _entered = state.entry;
      _arm(next, _shownBanners.left(next.id, shownFor));
      return;
    }
    // A quiet update keeps the time that is left.
    if (!updates || (next.alert && !repeated)) {
      _shownBanners.show(next.id);
      _arm(next);
    }
  }

  void _arm(DesktopNotification? notification, [Duration time = shownFor]) {
    _timer?.cancel();
    // A call, or anything else as urgent, stays until it is closed.
    if (_held || notification == null || notification.bannerDuration == null) {
      return;
    }
    _timer = Timer(time, () => hide(notification.id));
  }

  void _retire(List<int> queue, {int? except}) {
    final ids = queue.where((id) => id != except).toList();
    if (ids.isEmpty) return;
    scheduleMicrotask(() {
      if (!ref.mounted) return;
      for (final id in ids) {
        hide(id);
      }
    });
  }
}

/// The open shade or the lock screen is over the phone's apps.
final _coveredProvider = Provider<bool>(
  (ref) => ref.watch(
    referenceShellProvider.select(
      (state) => state.quickSettingsEngaged || state.lockLayerVisible,
    ),
  ),
);

final _phoneProvider = Provider<bool>(
  (ref) =>
      ref.watch(referenceShellPresentationProvider) ==
      ReferenceShellProfile.mobile,
);
