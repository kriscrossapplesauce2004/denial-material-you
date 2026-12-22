import 'dart:math' as math;
import 'dart:ui';

import 'package:denial_sdk/input.dart';

import '../../state/desk_session.dart';

/// Turns touches on the phone into what a laptop's trackpad does. One and two
/// fingers are the shared [TouchpadGesture]; this adds the pointer's
/// acceleration and three-finger swipes.
class TrackpadGestures {
  TrackpadGestures({
    required this._motion,
    required void Function(double dx, double dy, bool stop) scroll,
    required void Function(int button, bool pressed) button,
    required this.command,
  }) {
    _pad = TouchpadGesture(motion: _move, scroll: scroll, button: button);
  }

  /// How far three fingers go before it means something.
  static const double _swipe = 48;

  /// Each further step of a sideways swipe goes one window further.
  static const double _step = 88;

  final void Function(double dx, double dy) _motion;
  final void Function(DeskCommand command) command;
  late final TouchpadGesture _pad;

  final Map<int, Offset> _fingers = {};
  Offset _travel = Offset.zero;
  bool _three = false;
  bool _vertical = false;
  int _windows = 0;
  Duration _last = Duration.zero;
  double _gain = _slow;

  /// Slow fingers place the pointer, quick ones cross the screen.
  static const double _slow = 1;
  static const double _fast = 3.4;

  void down(int pointer, Offset at, Duration time) {
    if (_fingers.isEmpty) {
      _three = false;
      _last = time;
      _gain = _slow;
    }
    _fingers[pointer] = at;
    if (_fingers.length == 3 && !_three) {
      _three = true;
      _vertical = false;
      _windows = 0;
      _travel = Offset.zero;
    }
    _pad.down(pointer, at.dx, at.dy, time);
  }

  void move(int pointer, Offset at, Duration time) {
    final before = _fingers[pointer];
    if (before == null) return;
    _fingers[pointer] = at;
    if (_fingers.length == 1) {
      final elapsed = (time - _last).inMicroseconds / 1000;
      _last = time;
      final speed = (at - before).distance / math.max(1, elapsed);
      final aim = _slow + math.min(_fast - _slow, speed * 1.1);
      // Even out the panel's own jitter between reports.
      _gain += (aim - _gain) * 0.4;
    }
    _pad.move(pointer, at.dx, at.dy);
    if (_three && _fingers.length == 3) _swiped((at - before) / 3);
  }

  void up(int pointer, Duration time, {bool cancelled = false}) {
    if (_fingers.remove(pointer) == null) return;
    _pad.up(pointer, time, cancelled: cancelled);
    if (_three && _fingers.length == 2 && _windows != 0) {
      command(DeskCommand.settle);
      _windows = 0;
    }
  }

  void cancel() {
    if (_windows != 0) command(DeskCommand.settle);
    _windows = 0;
    _fingers.clear();
    _pad.cancel();
  }

  void _move(double dx, double dy) => _motion(dx * _gain, dy * _gain);

  void _swiped(Offset delta) {
    if (_vertical) return;
    _travel += delta;
    if (_windows == 0 &&
        _travel.dy.abs() > _swipe &&
        _travel.dy.abs() > _travel.dx.abs()) {
      _vertical = true;
      command(_travel.dy < 0 ? DeskCommand.overview : DeskCommand.showDesktop);
      return;
    }
    final along = _travel.dx.abs();
    if (along < _swipe) return;
    final windows =
        ((along - _swipe) / _step).floor() * _travel.dx.sign.toInt() +
        _travel.dx.sign.toInt();
    while (_windows != windows) {
      final next = windows > _windows;
      command(next ? DeskCommand.nextWindow : DeskCommand.previousWindow);
      _windows += next ? 1 : -1;
      // Zero is where the swipe began, not a window.
      if (_windows == 0 && windows != 0) _windows += next ? 1 : -1;
    }
  }
}

/// Where the pointer may go: anywhere but onto the phone, whose own screen is
/// the trackpad.
class DeskPointer {
  DeskPointer({required this.move});

  final void Function(double dx, double dy) move;
  Rect phone = Rect.zero;
  Rect desk = Rect.zero;
  Offset? _at;

  /// The compositor's word on where the pointer is.
  set at(Offset position) => _at = position;

  /// Brings a pointer left on the phone over to the desk.
  void enter() {
    if (desk.isEmpty) return;
    final at = _at;
    if (at != null && desk.contains(at)) return;
    final centre = desk.center;
    if (at == null) {
      // Unknown: into the corner all displays share, then out to the middle.
      move(-8000, -8000);
      _at = Offset(
        math.min(phone.left, desk.left),
        math.min(phone.top, desk.top),
      );
    }
    final from = _at!;
    move(centre.dx - from.dx, centre.dy - from.dy);
    _at = centre;
  }

  void shift(double dx, double dy) {
    final at = _at;
    if (at == null || !desk.contains(at)) {
      enter();
      return;
    }
    // Several monitors make an outline with corners missing; the compositor
    // keeps the pointer out of those.
    final to = Offset(
      (at.dx + dx).clamp(desk.left, desk.right - 1),
      (at.dy + dy).clamp(desk.top, desk.bottom - 1),
    );
    final stays = phone.contains(to) ? at : to;
    if (stays == at) return;
    move(stays.dx - at.dx, stays.dy - at.dy);
    _at = stays;
  }
}
