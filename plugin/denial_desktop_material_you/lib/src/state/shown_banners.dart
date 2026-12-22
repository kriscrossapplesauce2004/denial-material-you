import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/state.dart';

import 'phone_desk.dart';

/// What each banner on screen has already done: which part it came up in and
/// when. Outlives the widgets that draw it, so a banner whose widget is built
/// again (the shell switched between phone and desktop, a monitor came or
/// went) is drawn where it had got to instead of arriving a second time.
class ShownBanners {
  final Map<int, ShellPart> _parts = <int, ShellPart>{};
  final Map<int, DateTime> _since = <int, DateTime>{};

  /// Whether banner [id] has already made its entrance.
  bool arrived(int id) => _since.containsKey(id);

  /// Banner [id] shows now, or starts its full time again.
  void show(int id) => _since[id] = DateTime.now();

  /// Banner [id] is over; the next time it arrives again.
  void forget(int id) => _since.remove(id);

  /// What is left of [full] for banner [id], never so little that it would
  /// vanish under the eyes that just found it.
  Duration left(int id, Duration full) {
    final since = _since[id];
    if (since == null) return full;
    final left = full - DateTime.now().difference(since);
    const least = Duration(seconds: 1);
    return left < least ? least : (left > full ? full : left);
  }

  void _keepOnly(Set<int> ids) {
    _parts.removeWhere((id, _) => !ids.contains(id));
    _since.removeWhere((id, _) => !ids.contains(id));
  }
}

final shownBannersProvider = Provider<ShownBanners>((ref) => ShownBanners());

/// The part each banner belongs to: the one in use when it arrived, for as
/// long as it stays up. Reaching for the other screen does not carry it
/// along. Without a desk every banner is the phone's.
final bannerPartsProvider = Provider<Map<int, ShellPart>>((ref) {
  final shown = ref.watch(shownBannersProvider);
  final ids = ref.watch(
    desktopNotificationsProvider.select((state) => state.bannerQueue),
  );
  final docked = ref.watch(
    phoneDeskProvider.select((split) => split != null),
  );
  shown._keepOnly(ids.toSet());
  return <int, ShellPart>{
    for (final id in ids)
      id: docked
          ? shown._parts.putIfAbsent(id, () => ref.read(activeShellPartProvider))
          : shown._parts[id] = ShellPart.phone,
  };
});
