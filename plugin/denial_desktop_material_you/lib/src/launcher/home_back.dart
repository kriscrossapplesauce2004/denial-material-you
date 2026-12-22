import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Closes what home has open, such as the drawer or a folder: what Back does
/// on home, and what the home gesture does before it opens recents. Null
/// while home shows nothing but its pages.
class HomeBackController extends Notifier<VoidCallback?> {
  @override
  VoidCallback? build() => null;

  void set(VoidCallback? close) => state = close;
}

final homeBackProvider = NotifierProvider<HomeBackController, VoidCallback?>(
  HomeBackController.new,
);

/// Whether the open drawer lies under the status bar, whose ink then has to
/// suit the drawer instead of the wallpaper.
class HomeDrawerCoversController extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool covers) {
    if (covers != state) state = covers;
  }
}

final homeDrawerCoversProvider =
    NotifierProvider<HomeDrawerCoversController, bool>(
      HomeDrawerCoversController.new,
    );
