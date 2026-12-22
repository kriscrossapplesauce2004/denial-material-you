import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which monitor is on a connector, from the block it describes itself with.
/// The compositor names displays by connector only, and one USB-C port meets
/// the desk at home, the one at work and the living room's TV.
@immutable
class MonitorIdentity {
  const MonitorIdentity({
    required this.key,
    this.name,
    this.widthMillimetres = 0,
  });

  /// Stays the same whatever connector the monitor is plugged into.
  final String key;

  /// The name on the box, if the monitor says it.
  final String? name;
  final int widthMillimetres;

  static const List<int> _header = [0, 255, 255, 255, 255, 255, 255, 0];

  /// Reads an EDID base block, or returns null when it is not one.
  static MonitorIdentity? parse(Uint8List bytes) {
    if (bytes.length < 128) return null;
    for (var i = 0; i < _header.length; i++) {
      if (bytes[i] != _header[i]) return null;
    }
    final maker = bytes[8] << 8 | bytes[9];
    final letters = String.fromCharCodes([
      for (final shift in const [10, 5, 0]) 64 + (maker >> shift & 31),
    ]);
    final product = bytes[10] | bytes[11] << 8;
    final number =
        bytes[12] | bytes[13] << 8 | bytes[14] << 16 | bytes[15] << 24;
    String? name;
    String? serial;
    for (var at = 54; at <= 108; at += 18) {
      if (bytes[at] != 0 || bytes[at + 1] != 0) continue;
      final kind = bytes[at + 3];
      if (kind != 0xfc && kind != 0xff) continue;
      final text = String.fromCharCodes(
        bytes
            .sublist(at + 5, at + 18)
            .takeWhile((byte) => byte != 10 && byte != 0)
            .where((byte) => byte >= 32 && byte < 127),
      ).trim();
      if (text.isEmpty) continue;
      if (kind == 0xfc) {
        name = text;
      } else {
        serial = text;
      }
    }
    return MonitorIdentity(
      key: '$letters-$product-${serial ?? number}',
      name: name,
      widthMillimetres: bytes[21] * 10,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MonitorIdentity && other.key == key && other.name == name;

  @override
  int get hashCode => Object.hash(key, name);
}

typedef MonitorIdentityReader = Future<MonitorIdentity?> Function(
  String connector,
);

final monitorIdentityReaderProvider = Provider<MonitorIdentityReader>(
  (ref) => (connector) => readMonitorIdentity(connector),
);

/// Looks [connector] up under the kernel's display devices.
Future<MonitorIdentity?> readMonitorIdentity(
  String connector, {
  String root = '/sys/class/drm',
}) async {
  try {
    await for (final entry in Directory(root).list()) {
      final name = entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
      final dash = name.indexOf('-');
      if (dash < 0 || name.substring(dash + 1) != connector) continue;
      final bytes = await File('${entry.path}/edid').readAsBytes();
      if (MonitorIdentity.parse(bytes) case final identity?) return identity;
    }
  } on FileSystemException {
    // Nested sessions and virtual displays have no kernel connector.
  }
  return null;
}
