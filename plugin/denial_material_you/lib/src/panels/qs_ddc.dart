import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'qs_math.dart';

/// Hardware DDC/CI external monitor brightness entry (from `dmy-daemon` `ddc.rs`).
@immutable
final class DdcMonitorInfo {
  const DdcMonitorInfo({
    required this.monitorId,
    required this.outputName,
    required this.level,
    this.busName = '',
    this.modelName = '',
  });

  final int monitorId;
  final String outputName;
  final double level;
  final String busName;
  final String modelName;

  DdcMonitorInfo copyWith({double? level}) => DdcMonitorInfo(
    monitorId: monitorId,
    outputName: outputName,
    level: (level ?? this.level).clamp(0.0, 1.0).toDouble(),
    busName: busName,
    modelName: modelName,
  );
}

/// Pluggable daemon dispatch callback for setting hardware DDC/CI brightness
/// (`VCP 0x10`, `0..100`). Wired by `lib/src/ipc/` when `dmy-daemon` is online.
typedef DdcSetBrightnessCallback = FutureOr<void> Function(
  String outputName,
  int percent,
);

final ddcSetBrightnessHookProvider = Provider<DdcSetBrightnessCallback?>(
  (_) => null,
);

/// Per-monitor hardware DDC/CI brightness controller with `12 Hz` coalescing.
class DdcBrightnessController extends Notifier<Map<int, DdcMonitorInfo>> {
  final Map<int, DdcBrightnessCoalescer> _coalescers = {};
  final Map<int, Timer> _flushTimers = {};

  @override
  Map<int, DdcMonitorInfo> build() {
    ref.onDispose(() {
      for (final timer in _flushTimers.values) {
        timer.cancel();
      }
      _flushTimers.clear();
    });
    return const {};
  }

  /// Registers or refreshes DDC/CI monitor telemetry pushed by `dmy-daemon`.
  void setMonitors(Iterable<DdcMonitorInfo> monitors) {
    state = Map.unmodifiable({for (final m in monitors) m.monitorId: m});
  }

  /// Updates brightness during slider drag, coalescing hardware I2C writes to
  /// `<= 12 Hz` while updating local UI state immediately at 120/144 Hz.
  void setLevel(int monitorId, double level) {
    final info = state[monitorId];
    if (info == null) return;
    final clamped = level.clamp(0.0, 1.0).toDouble();
    state = Map.unmodifiable({
      ...state,
      monitorId: info.copyWith(level: clamped),
    });

    final coalescer = _coalescers.putIfAbsent(
      monitorId,
      DdcBrightnessCoalescer.new,
    );
    final now = DateTime.now();
    final immediate = coalescer.submit(clamped, now);
    if (immediate != null) {
      _dispatch(info.outputName, immediate);
    } else {
      _flushTimers[monitorId]?.cancel();
      _flushTimers[monitorId] = Timer(coalescer.minInterval, () {
        final trailing = coalescer.flush(DateTime.now());
        if (trailing != null) _dispatch(info.outputName, trailing);
      });
    }
  }

  /// Flushes the final slider position on drag release.
  void commitLevel(int monitorId, double level) {
    final info = state[monitorId];
    if (info == null) return;
    _flushTimers.remove(monitorId)?.cancel();
    final clamped = level.clamp(0.0, 1.0).toDouble();
    state = Map.unmodifiable({
      ...state,
      monitorId: info.copyWith(level: clamped),
    });
    _coalescers[monitorId]?.flush(DateTime.now());
    _dispatch(info.outputName, clamped);
  }

  void _dispatch(String outputName, double level) {
    final percent = (level.clamp(0.0, 1.0) * 100).round();
    ref.read(ddcSetBrightnessHookProvider)?.call(outputName, percent);
  }
}

final ddcBrightnessProvider =
    NotifierProvider<DdcBrightnessController, Map<int, DdcMonitorInfo>>(
      DdcBrightnessController.new,
    );

/// One live PipeWire application audio stream for the Sound & Per-App Mixer
/// subpage.
@immutable
final class PipeWireAppStream {
  const PipeWireAppStream({
    required this.id,
    required this.appName,
    required this.volume,
    this.muted = false,
    this.appId = '',
  });

  final int id;
  final String appName;
  final String appId;
  final double volume;
  final bool muted;

  PipeWireAppStream copyWith({double? volume, bool? muted}) =>
      PipeWireAppStream(
        id: id,
        appName: appName,
        appId: appId,
        volume: (volume ?? this.volume).clamp(0.0, 1.5).toDouble(),
        muted: muted ?? this.muted,
      );
}

typedef PipeWireStreamVolumeCallback = FutureOr<void> Function(
  int streamId,
  double volume, {
  required bool muted,
});

final pipeWireStreamHookProvider = Provider<PipeWireStreamVolumeCallback?>(
  (_) => null,
);

class PipeWireStreamsController extends Notifier<List<PipeWireAppStream>> {
  @override
  List<PipeWireAppStream> build() => const [];

  void setStreams(List<PipeWireAppStream> streams) {
    state = List.unmodifiable(streams);
  }

  void setVolume(int streamId, double volume) {
    final clamped = volume.clamp(0.0, 1.0).toDouble();
    state = [
      for (final s in state)
        if (s.id == streamId) s.copyWith(volume: clamped, muted: false) else s,
    ];
    ref.read(pipeWireStreamHookProvider)?.call(streamId, clamped, muted: false);
  }

  void toggleMute(int streamId) {
    PipeWireAppStream? target;
    state = [
      for (final s in state)
        if (s.id == streamId) (target = s.copyWith(muted: !s.muted)) else s,
    ];
    if (target != null) {
      ref
          .read(pipeWireStreamHookProvider)
          ?.call(streamId, target.volume, muted: target.muted);
    }
  }
}

final pipeWireStreamsProvider =
    NotifierProvider<PipeWireStreamsController, List<PipeWireAppStream>>(
      PipeWireStreamsController.new,
    );

/// Optional daemon hook for applying Night Light colour temperature (`2700K–6500K`).
final nightLightHookProvider =
    Provider<
      FutureOr<void> Function({required bool enabled, required int tempK})?
    >((_) => null);
