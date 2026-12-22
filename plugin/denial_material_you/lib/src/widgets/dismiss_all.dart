import 'package:flutter/foundation.dart';

/// Every plugin surface that can be open and hold the keyboard: bar panels,
/// menus, the snap layout popup and the launcher.
///
/// While one of them is open Denial gives it the keyboard ahead of anything
/// else, including a full-screen overlay such as a screenshot tool, which
/// then never sees Escape. [closeAll] puts them all away.
abstract final class OpenSurfaces {
  static final _closers = <Object, VoidCallback>{};
  static final _menus = <Object>{};

  /// [close] must do nothing when its surface is already closed.
  static void register(Object owner, VoidCallback close, {bool menu = false}) {
    _closers[owner] = close;
    if (menu) _menus.add(owner);
  }

  static void unregister(Object owner) {
    _closers.remove(owner);
    _menus.remove(owner);
  }

  /// Only the menus, for when what they were opened over has changed.
  static void closeMenus() {
    for (final owner in List.of(_menus)) {
      _closers[owner]?.call();
    }
  }

  static void closeAll() {
    for (final close in List.of(_closers.values)) {
      close();
    }
  }
}
