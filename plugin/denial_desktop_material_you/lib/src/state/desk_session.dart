import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'monitor_identity.dart';
import 'monitor_memory.dart';
import 'phone_desk.dart';
import 'reference_shell_controller.dart';

/// Whether the phone's panel is a trackpad for the desk right now. Apart from
/// the session, so the shell controller can close it without depending on it.
final trackpadOpenProvider = NotifierProvider<TrackpadOpen, bool>(
  TrackpadOpen.new,
);

class TrackpadOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void open() => state = true;

  void close() => state = false;
}

/// What a control on the phone asks of the desktop shell.
enum DeskCommand { overview, showDesktop, nextWindow, previousWindow, settle }

final deskCommandsProvider = Provider<StreamController<DeskCommand>>((ref) {
  final commands = StreamController<DeskCommand>.broadcast(sync: true);
  ref.onDispose(commands.close);
  return commands;
});

/// The monitor beside the phone.
@immutable
class DeskMonitor {
  const DeskMonitor({
    required this.connector,
    required this.key,
    required this.name,
  });

  final String connector;
  final String key;

  /// What people call it, or null when it does not say.
  final String? name;

  @override
  bool operator ==(Object other) =>
      other is DeskMonitor &&
      other.connector == connector &&
      other.key == key &&
      other.name == name;

  @override
  int get hashCode => Object.hash(connector, key, name);
}

/// The one thing worth saying when a monitor comes or goes.
sealed class DeskNotice {
  const DeskNotice();
}

class DeskConnected extends DeskNotice {
  const DeskConnected({required this.known});

  /// It has been here before, so the notice need not explain itself.
  final bool known;
}

class DeskLeft extends DeskNotice {
  const DeskLeft(this.window, this.at);

  /// The app in use on the desk, now waiting on the phone.
  final DenialWindow window;
  final DateTime at;
}

@immutable
class DeskSession {
  const DeskSession({
    this.monitor,
    this.notice,
    this.off,
    this.trackpadOpensItself = false,
  });

  final DeskMonitor? monitor;
  final DeskNotice? notice;

  /// A monitor still plugged in that the user turned off.
  final DeskMonitor? off;

  /// The trackpad comes up whenever this monitor does.
  final bool trackpadOpensItself;
}

/// Follows a monitor from the moment it is plugged in until it is gone.
///
/// Cables bounce and hubs reset, so nothing is said until the change has
/// held: a monitor that drops out and returns at once is the same visit, with
/// its trackpad still open and no second notice.
final deskSessionProvider = NotifierProvider<DeskSessionController, DeskSession>(
  DeskSessionController.new,
);

class DeskSessionController extends Notifier<DeskSession> {
  static const Duration settleTime = Duration(milliseconds: 700);

  /// Closing a trackpad that opened by itself this soon means "not now, and
  /// not next time".
  static const Duration _regret = Duration(seconds: 10);

  Timer? _settling;
  int _visit = 0;
  DenialWindow? _inUse;
  ({DeskSession session, bool trackpad, bool phoneBusy})? _leaving;
  DateTime? _openedItself;

  @override
  DeskSession build() {
    ref.onDispose(() => _settling?.cancel());
    ref.listen(phoneDeskProvider, (previous, next) => _changed(next));
    ref.listen(
      referenceShellProvider.select((shell) => shell.desk.foregroundWindow),
      (_, window) {
        if (window == null || !_docked) return;
        _inUse = window;
        // Clicks inside an app never reach the shell; its focus does.
        ref.read(activeShellPartProvider.notifier).note(ShellPart.desk);
      },
    );
    ref.listen(
      referenceShellProvider.select(
        (shell) => shell.lockLayerVisible || shell.overviewVisible,
      ),
      (_, covered) {
        if (covered) closeTrackpad();
      },
    );
    ref.listen(
      referenceShellProvider.select((shell) => shell.foregroundObjectId),
      (previous, next) {
        // Something was opened on the phone, so the phone is wanted.
        if (next != null && next != previous && _docked) closeTrackpad();
      },
    );
    if (ref.read(phoneDeskProvider) case final split?) {
      Future.microtask(() {
        if (ref.mounted) _changed(split);
      });
    }
    return const DeskSession();
  }

  bool get _docked => ref.read(phoneDeskProvider) != null;

  void _changed(PhoneDeskLayout? split) {
    _settling?.cancel();
    final monitor = state.monitor;
    if (split == null) {
      if (monitor == null) return;
      final shell = ref.read(referenceShellProvider);
      _leaving ??= (
        session: state,
        trackpad: ref.read(trackpadOpenProvider),
        phoneBusy: shell.foregroundWindow != null,
      );
      ref.read(trackpadOpenProvider.notifier).close();
      state = DeskSession(off: state.off);
      _settling = Timer(settleTime, _left);
      return;
    }
    final desk = split.desks.first;
    final leaving = _leaving;
    if (leaving != null && leaving.session.monitor?.connector == desk.name) {
      // Back before anyone could have moved it: the same visit.
      _leaving = null;
      state = leaving.session;
      if (leaving.trackpad) ref.read(trackpadOpenProvider.notifier).open();
      return;
    }
    if (monitor?.connector == desk.name) {
      _keepScale(monitor!, desk.scale);
      return;
    }
    _settling = Timer(settleTime, () => unawaited(_arrived(desk)));
  }

  Future<void> _arrived(DisplayOutput desk) async {
    _leaving = null;
    final visit = ++_visit;
    final memory = ref.read(monitorMemoryProvider);
    final identity = await ref.read(monitorIdentityReaderProvider)(desk.name);
    final monitor = DeskMonitor(
      connector: desk.name,
      key: identity?.key ?? desk.name,
      name: identity?.name,
    );
    final known = await memory.recall(monitor.key);
    if (!ref.mounted || visit != _visit) return;
    // It may have gone again while the file was read.
    if (ref.read(phoneDeskProvider)?.desks.first.name != desk.name) return;
    final itself = (known?.trackpad ?? false) && _phoneIdle && !_hasPointer;
    state = DeskSession(
      monitor: monitor,
      notice: itself ? null : DeskConnected(known: known != null),
      trackpadOpensItself: known?.trackpad ?? false,
    );
    if (itself) {
      _openedItself = DateTime.now();
      ref.read(trackpadOpenProvider.notifier).open();
    }
    unawaited(memory.remember(monitor.key, (known) => known));
    final scale =
        known?.scale ??
        (desk.scale == 1
            ? comfortableMonitorScale(
                desk.pixelSize.width,
                identity?.widthMillimetres ?? 0,
              )
            : null);
    if (scale != null && scale != desk.scale) await setScale(scale);
  }

  void _left() {
    final leaving = _leaving;
    _leaving = null;
    final before = _inUse;
    _inUse = null;
    if (leaving == null || before == null || leaving.phoneBusy) return;
    if (state.off != null) return;
    final shell = ref.read(referenceShellProvider);
    // The very window, wherever the compositor has put it by now.
    final window = shell.windowByObjectId(before.objectId);
    if (window == null || !window.isUserApp || shell.foregroundWindow != null) {
      return;
    }
    state = DeskSession(notice: DeskLeft(window, DateTime.now()));
  }

  bool get _phoneIdle {
    final shell = ref.read(referenceShellProvider);
    return !shell.lockLayerVisible && shell.foregroundWindow == null;
  }

  bool get _hasPointer {
    final devices = ref.read(inputDeviceCapabilitiesProvider).capabilities;
    return devices.hasMouse || devices.hasTouchpad;
  }

  void dismissNotice() {
    if (state.notice == null) return;
    state = DeskSession(
      monitor: state.monitor,
      off: state.off,
      trackpadOpensItself: state.trackpadOpensItself,
    );
  }

  void openTrackpad() {
    if (!_docked) return;
    dismissNotice();
    _openedItself = null;
    ref.read(trackpadOpenProvider.notifier).open();
    unawaited(_learnTrackpad());
  }

  /// The first use says it is wanted here. After that the switch on the
  /// monitor's page decides, and using the trackpad never turns it back on.
  Future<void> _learnTrackpad() async {
    final monitor = state.monitor;
    if (monitor == null) return;
    final known = await ref.read(monitorMemoryProvider).recall(monitor.key);
    if (!ref.mounted || known?.trackpad != null) return;
    if (state.monitor?.key != monitor.key) return;
    await setTrackpadOpensItself(true);
  }

  void closeTrackpad() {
    if (!ref.read(trackpadOpenProvider)) return;
    ref.read(trackpadOpenProvider.notifier).close();
    final opened = _openedItself;
    _openedItself = null;
    if (opened == null || DateTime.now().difference(opened) > _regret) return;
    unawaited(setTrackpadOpensItself(false));
  }

  Future<void> setTrackpadOpensItself(bool opens) async {
    final monitor = state.monitor;
    if (monitor == null) return;
    state = DeskSession(
      monitor: monitor,
      notice: state.notice,
      off: state.off,
      trackpadOpensItself: opens,
    );
    await ref
        .read(monitorMemoryProvider)
        .remember(monitor.key, (known) => known.copyWith(trackpad: opens));
  }

  void _keepScale(DeskMonitor monitor, double scale) {
    unawaited(
      ref
          .read(monitorMemoryProvider)
          .remember(monitor.key, (known) => known.copyWith(scale: scale)),
    );
  }

  /// Sets how large everything is on the monitor and keeps it for next time.
  Future<bool> setScale(double scale) async {
    final monitor = state.monitor;
    if (monitor == null) return false;
    final applied = await _apply(monitor, persistent: true, (output) {
      return output.copyWith(scale: scale);
    });
    if (applied) _keepScale(monitor, scale);
    return applied;
  }

  /// Turns the monitor off while it stays plugged in: the phone is only a
  /// phone again. It lasts until the monitor is unplugged or turned back on.
  Future<bool> turnOff() async {
    final monitor = state.monitor;
    if (monitor == null) return false;
    state = DeskSession(monitor: monitor, off: monitor);
    final off = await _apply(
      monitor,
      persistent: false,
      (output) => output.copyWith(enabled: false),
    );
    if (!off && ref.mounted) state = DeskSession(monitor: monitor);
    return off;
  }

  Future<bool> turnOn() async {
    final monitor = state.off;
    if (monitor == null) return false;
    final on = await _apply(
      monitor,
      persistent: false,
      (output) => output.copyWith(enabled: true),
    );
    // Either it is on, or it has been unplugged and there is nothing to turn
    // on any more.
    if (ref.mounted) state = DeskSession(monitor: state.monitor);
    return on;
  }

  Future<bool> _apply(
    DeskMonitor monitor,
    DenialOutput Function(DenialOutput output) change, {
    required bool persistent,
  }) async {
    final bridge = ref.read(denialBridgeProvider);
    try {
      final now = await bridge.readOutputConfiguration();
      final before = now.outputs
          .where((output) => output.name == monitor.connector)
          .firstOrNull;
      if (before == null || !now.capabilities.apply) return false;
      final after = change(before);
      final wider = after.logicalWidth - before.logicalWidth;
      final taller = after.logicalHeight - before.logicalHeight;
      await bridge.applyOutputConfiguration(
        serial: now.serial,
        persistent: persistent && now.capabilities.persistent,
        primaryOutput: after.enabled || now.primaryOutput != monitor.connector
            ? now.primaryOutput
            : null,
        outputs: [
          for (final output in now.outputs)
            if (output.name == monitor.connector)
              after
            else
              // What lay past its edge stays at its edge, so the pointer
              // still crosses there.
              output.copyWith(
                x: output.x >= before.x + before.logicalWidth
                    ? output.x + wider
                    : output.x,
                y: output.y >= before.y + before.logicalHeight
                    ? output.y + taller
                    : output.y,
              ),
        ],
      );
      return true;
    } on Object {
      // Refused, or the monitor went as we asked: it stays as it is.
      return false;
    }
  }
}

/// The scale at which a monitor never met before reads like others do. Most
/// are fine at 1; a 4K one shows everything at half its size.
double comfortableMonitorScale(double pixelWidth, int widthMillimetres) {
  // At arm's length, about as large as on a 27 inch 1440p monitor.
  const comfortable = 110.0;
  // A desktop needs this much width, and has no use for more than this.
  const least = 1536.0;
  const most = 2560.0;
  if (pixelWidth <= least) return 1;
  final density = widthMillimetres > 0
      ? pixelWidth / (widthMillimetres / 25.4) / comfortable
      : 1.0;
  final scale = density.clamp(
    math.max(1.0, pixelWidth / most),
    math.max(1.0, pixelWidth / least),
  );
  return (scale * 4).round() / 4;
}
