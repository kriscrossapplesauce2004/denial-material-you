import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Widgets move and resize in steps of this many logical pixels.
const double appWidgetGrid = 24;

/// The least room left between a widget and its neighbours.
const double appWidgetGap = 12;

/// One app widget on the desktop: which it is, and where it sits from the top
/// left of the work area.
@immutable
final class AppWidgetPlacement {
  const AppWidgetPlacement({
    required this.instanceId,
    required this.providerId,
    required this.kind,
    required this.rect,
  });

  /// Null for an entry that can't be one: the file is the user's to edit.
  static AppWidgetPlacement? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final instanceId = json['instance'];
    final providerId = json['provider'];
    final kind = json['kind'];
    if (instanceId is! String ||
        !_uuid.hasMatch(instanceId) ||
        providerId is! String ||
        providerId.isEmpty ||
        kind is! String ||
        kind.isEmpty) {
      return null;
    }
    final [x, y, w, h] = [
      for (final key in const ['x', 'y', 'w', 'h'])
        switch (json[key]) {
          final num n when n.isFinite => n.toDouble(),
          _ => -1.0,
        },
    ];
    if (x < 0 || y < 0 || w < 1 || h < 1 || w > 16384 || h > 16384) return null;
    return AppWidgetPlacement(
      instanceId: instanceId,
      providerId: providerId,
      kind: kind,
      rect: Rect.fromLTWH(x, y, w, h),
    );
  }

  // The compositor names snapshot files after it.
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  final String instanceId;
  final String providerId;
  final String kind;
  final Rect rect;

  AppWidgetPlacement at(Rect rect) => AppWidgetPlacement(
    instanceId: instanceId,
    providerId: providerId,
    kind: kind,
    rect: rect,
  );

  Map<String, Object?> toJson() => {
    'instance': instanceId,
    'provider': providerId,
    'kind': kind,
    'x': rect.left,
    'y': rect.top,
    'w': rect.width,
    'h': rect.height,
  };

  @override
  bool operator ==(Object other) =>
      other is AppWidgetPlacement &&
      other.instanceId == instanceId &&
      other.providerId == providerId &&
      other.kind == kind &&
      other.rect == rect;

  @override
  int get hashCode => Object.hash(instanceId, providerId, kind, rect);
}

double _snap(double value) => (value / appWidgetGrid).round() * appWidgetGrid;

/// [rect] moved, and shrunk if it must be, to lie within [area].
Rect fitAppWidget(Rect rect, Size area) {
  final width = math.min(rect.width, area.width);
  final height = math.min(rect.height, area.height);
  return Rect.fromLTWH(
    rect.left.clamp(0.0, math.max(0.0, area.width - width)),
    rect.top.clamp(0.0, math.max(0.0, area.height - height)),
    width,
    height,
  );
}

/// Where a widget let go at [rect] comes to rest: on the grid and inside
/// [area].
Rect snapAppWidget(Rect rect, Size area) => fitAppWidget(
  Rect.fromLTWH(_snap(rect.left), _snap(rect.top), rect.width, rect.height),
  area,
);

/// What a widget may be resized to. A zero maximum is no maximum.
typedef AppWidgetLimits = ({
  Size min,
  Size max,
  bool horizontal,
  bool vertical,
});

/// [rect] dragged by its bottom right corner to [corner].
Rect resizeAppWidget(
  Rect rect,
  Offset corner,
  Size area,
  AppWidgetLimits limits,
) {
  double side(
    double from,
    double to,
    double now,
    double least,
    double most,
    double end,
    bool free,
  ) {
    if (!free) return now;
    final low = math.max(appWidgetGrid * 2, least);
    final high = math.max(low, math.min(most > 0 ? most : end, end - from));
    return _snap(to - from).clamp(low, high);
  }

  return Rect.fromLTWH(
    rect.left,
    rect.top,
    side(
      rect.left,
      corner.dx,
      rect.width,
      limits.min.width,
      limits.max.width,
      area.width,
      limits.horizontal,
    ),
    side(
      rect.top,
      corner.dy,
      rect.height,
      limits.min.height,
      limits.max.height,
      area.height,
      limits.vertical,
    ),
  );
}

bool appWidgetFits(Rect rect, Iterable<Rect> taken) {
  final room = rect.inflate(appWidgetGap / 2);
  return !taken.any((other) => other.overlaps(room));
}

/// The first free spot for a widget of [size], going down from the top left
/// and then to the right, or null when the desktop is full.
Rect? findAppWidgetSpot(Size size, Size area, Iterable<Rect> taken) {
  if (size.width > area.width || size.height > area.height) return null;
  for (var x = 0.0; x + size.width <= area.width; x += appWidgetGrid) {
    for (var y = 0.0; y + size.height <= area.height; y += appWidgetGrid) {
      final rect = Offset(x, y) & size;
      if (appWidgetFits(rect, taken)) return rect;
    }
  }
  return null;
}

/// The placed widgets, in `$XDG_CONFIG_HOME/denial/material-you-widgets.json`.
final class AppWidgetStore {
  AppWidgetStore(this.file);

  final File file;
  Future<void> _pending = Future.value();
  int _sequence = 0;

  static File? defaultFile([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final configured = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    final root = configured != null && configured.startsWith('/')
        ? configured
        : home != null && home.startsWith('/')
        ? '$home/.config'
        : null;
    return root == null ? null : File('$root/denial/material-you-widgets.json');
  }

  /// The saved widgets; null when the file is there but can't be read, so
  /// nothing overwrites it.
  Future<List<AppWidgetPlacement>?> read() async {
    try {
      final json = jsonDecode(await file.readAsString());
      if (json is! Map<String, Object?>) return null;
      final entries = json['widgets'];
      if (entries is! List<Object?>) return null;
      final seen = <String>{};
      return [
        for (final entry in entries)
          if (AppWidgetPlacement.fromJson(entry) case final placement?)
            if (seen.add(placement.instanceId)) placement,
      ];
    } on PathNotFoundException {
      return const [];
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(List<AppWidgetPlacement> widgets) {
    final text = const JsonEncoder.withIndent('  ').convert({
      'widgets': [for (final widget in widgets) widget.toJson()],
    });
    final task = _pending.then((_) => _write('$text\n'));
    _pending = task.catchError((Object _) {});
    return task;
  }

  Future<void> _write(String text) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.$pid.${_sequence++}.tmp');
    try {
      await temp.writeAsString(text, flush: true);
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}
