import 'dart:convert';
import 'dart:io';

import 'package:denial_flutter_sdk/applications.dart' show runtimePathsProvider;
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the phone keeps about one monitor between visits.
@immutable
class RememberedMonitor {
  const RememberedMonitor({this.scale, this.trackpad});

  /// The size things were last shown at there.
  final double? scale;

  /// Whether the phone becomes its trackpad when it comes back; null until
  /// that was used or settled once.
  final bool? trackpad;

  RememberedMonitor copyWith({double? scale, bool? trackpad}) =>
      RememberedMonitor(
        scale: scale ?? this.scale,
        trackpad: trackpad ?? this.trackpad,
      );

  Map<String, Object> toJson() => {'scale': ?scale, 'trackpad': ?trackpad};

  static RememberedMonitor? fromJson(Object? json) {
    if (json is! Map) return null;
    final scale = json['scale'];
    return RememberedMonitor(
      scale: scale is num && scale >= 0.5 && scale <= 4
          ? scale.toDouble()
          : null,
      trackpad: switch (json['trackpad']) {
        final bool opens => opens,
        _ => null,
      },
    );
  }
}

/// The monitors met so far, in a small file next to the shell's other state.
class MonitorMemory {
  MonitorMemory(this._path);

  static const int _most = 32;

  final String _path;
  Map<String, RememberedMonitor>? _known;
  Future<void> _writing = Future<void>.value();

  Future<Map<String, RememberedMonitor>> _load() async {
    if (_known case final known?) return known;
    final read = <String, RememberedMonitor>{};
    try {
      final json = jsonDecode(await File(_path).readAsString());
      if (json is Map && json['version'] == 1 && json['monitors'] is Map) {
        for (final entry in (json['monitors'] as Map).entries) {
          final monitor = RememberedMonitor.fromJson(entry.value);
          if (entry.key is String && monitor != null) {
            read[entry.key as String] = monitor;
          }
        }
      }
    } on Object {
      // No file yet, or not one of ours: every monitor is new.
    }
    return _known ??= read;
  }

  Future<RememberedMonitor?> recall(String key) async => (await _load())[key];

  /// Best effort: forgetting a monitor costs a second look at its notice.
  Future<void> remember(
    String key,
    RememberedMonitor Function(RememberedMonitor known) change,
  ) async {
    final known = await _load();
    // Last met goes last, so the longest unseen is the one let go.
    final monitor = change(known.remove(key) ?? const RememberedMonitor());
    known[key] = monitor;
    while (known.length > _most) {
      known.remove(known.keys.first);
    }
    final text = jsonEncode({
      'version': 1,
      'monitors': {
        for (final entry in known.entries) entry.key: entry.value.toJson(),
      },
    });
    await (_writing = _writing.then((_) async {
      try {
        final temporary = File('$_path.tmp');
        await temporary.parent.create(recursive: true);
        await temporary.writeAsString('$text\n', flush: true);
        await temporary.rename(_path);
      } on FileSystemException {
        // Read-only or full: the choice holds for this session.
      }
    }));
  }
}

final monitorMemoryProvider = Provider<MonitorMemory>(
  (ref) => MonitorMemory(
    '${ref.watch(runtimePathsProvider).stateHome}/denial/monitors.json',
  ),
);
