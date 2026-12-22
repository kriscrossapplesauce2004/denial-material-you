import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Where an icon sits, counted from the top right: the clock and the first
/// widgets have the left.
typedef DesktopCell = ({int column, int row});

/// The least a cell takes. Cells stretch to fill the desktop, as on Android.
const Size desktopCellSize = Size(96, 120);

enum DesktopFileKind {
  folder,
  image,
  video,
  audio,
  pdf,
  document,
  sheet,
  slides,
  archive,
  code,
  shortcut,
  other;

  static DesktopFileKind of(String name, {bool directory = false}) {
    if (directory) return folder;
    final dot = name.lastIndexOf('.');
    return switch (dot < 1 ? '' : name.substring(dot + 1).toLowerCase()) {
      'png' || 'jpg' || 'jpeg' || 'webp' || 'gif' || 'bmp' => image,
      'mp4' || 'mkv' || 'webm' || 'mov' || 'avi' => video,
      'mp3' || 'flac' || 'ogg' || 'opus' || 'wav' || 'm4a' => audio,
      'pdf' => pdf,
      'doc' || 'docx' || 'odt' || 'rtf' || 'txt' || 'md' => document,
      'xls' || 'xlsx' || 'ods' || 'csv' => sheet,
      'ppt' || 'pptx' || 'odp' => slides,
      'zip' ||
      'tar' ||
      'gz' ||
      'tgz' ||
      'xz' ||
      'txz' ||
      'zst' ||
      'bz2' => archive,
      'dart' ||
      'rs' ||
      'py' ||
      'js' ||
      'ts' ||
      'c' ||
      'cpp' ||
      'h' ||
      'sh' ||
      'json' ||
      'toml' ||
      'yaml' ||
      'html' ||
      'css' => code,
      'desktop' => shortcut,
      _ => other,
    };
  }

  /// Formats Denial can hang as a wallpaper.
  static bool canBeWallpaper(String name) =>
      RegExp(r'\.(png|jpe?g|webp)$', caseSensitive: false).hasMatch(name);

  /// Archives [DesktopItemsController.extract] has a program for.
  static bool canExtract(String name) => RegExp(
    r'\.(zip|tar|tgz|txz|tar\.(gz|xz|zst|bz2))$',
    caseSensitive: false,
  ).hasMatch(name);
}

@immutable
sealed class DesktopItem {
  const DesktopItem();

  /// Unique, and the same from one session to the next.
  String get id;
}

final class DesktopFile extends DesktopItem {
  const DesktopFile(
    this.path, {
    this.directory = false,
    this.title,
    this.landed,
  });

  final String path;
  final bool directory;

  /// The `Name` of a `.desktop` file.
  final String? title;

  /// When it came into Downloads or Screenshots; null for a file that is on
  /// the desktop itself.
  final DateTime? landed;

  String get name => path.substring(path.lastIndexOf('/') + 1);
  String get label => title ?? name;
  DesktopFileKind get kind => DesktopFileKind.of(name, directory: directory);

  @override
  String get id => landed == null ? 'file:$name' : 'landed:$path';

  @override
  bool operator ==(Object other) =>
      other is DesktopFile &&
      other.path == path &&
      other.directory == directory &&
      other.title == title &&
      other.landed == landed;

  @override
  int get hashCode => Object.hash(path, directory, title, landed);
}

final class DesktopAppIcon extends DesktopItem {
  const DesktopAppIcon(this.appId);

  final String appId;

  @override
  String get id => 'app:$appId';

  @override
  bool operator ==(Object other) =>
      other is DesktopAppIcon && other.appId == appId;

  @override
  int get hashCode => appId.hashCode;
}

/// Apps dropped onto each other, as on an Android home screen.
final class DesktopAppFolder extends DesktopItem {
  const DesktopAppFolder(this.key, this.name, this.apps);

  final String key;
  final String name;
  final List<String> apps;

  @override
  String get id => 'folder:$key';

  @override
  bool operator ==(Object other) =>
      other is DesktopAppFolder &&
      other.key == key &&
      other.name == name &&
      listEquals(other.apps, apps);

  @override
  int get hashCode => Object.hash(key, name, Object.hashAll(apps));
}

/// What is saved: apps, their folders, where everything was put.
@immutable
final class DesktopArrangement {
  const DesktopArrangement({
    this.shown = true,
    this.arrivals = true,
    this.apps = const [],
    this.folders = const [],
    this.cells = const {},
  });

  factory DesktopArrangement.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const DesktopArrangement();
    List<String> strings(Object? value) => [
      if (value is List)
        for (final entry in value)
          if (entry is String && entry.isNotEmpty) entry,
    ];
    final used = <String>{};
    final folders = <DesktopAppFolder>[
      if (json['folders'] case final List<Object?> list)
        for (final entry in list)
          if (entry case {
            'id': final String key,
            'name': final String name,
            'apps': final List<Object?> apps,
          })
            DesktopAppFolder(key, name, [
              for (final app in strings(apps))
                if (used.add(app)) app,
            ]),
    ];
    final cells = <String, DesktopCell>{};
    if (json['cells'] case final Map<String, Object?> map) {
      for (final MapEntry(:key, :value) in map.entries) {
        if (value case [final int column, final int row]
            when column >= 0 && row >= 0) {
          cells[key] = (column: column, row: row);
        }
      }
    }
    return DesktopArrangement(
      shown: json['shown'] != false,
      arrivals: json['arrivals'] != false,
      apps: [
        for (final app in strings(json['apps']))
          if (used.add(app)) app,
      ],
      folders: [
        for (final folder in folders)
          if (folder.apps.isNotEmpty) folder,
      ],
      cells: cells,
    );
  }

  final bool shown;

  /// New downloads and screenshots show on the desktop for a while.
  final bool arrivals;
  final List<String> apps;
  final List<DesktopAppFolder> folders;
  final Map<String, DesktopCell> cells;

  bool hasApp(String appId) =>
      apps.contains(appId) || folders.any((f) => f.apps.contains(appId));

  Map<String, Object?> toJson() => {
    'shown': shown,
    'arrivals': arrivals,
    'apps': apps,
    'folders': [
      for (final folder in folders)
        {'id': folder.key, 'name': folder.name, 'apps': folder.apps},
    ],
    'cells': {
      for (final MapEntry(:key, :value) in cells.entries)
        key: [value.column, value.row],
    },
  };

  DesktopArrangement copyWith({
    bool? shown,
    bool? arrivals,
    List<String>? apps,
    List<DesktopAppFolder>? folders,
    Map<String, DesktopCell>? cells,
  }) => DesktopArrangement(
    shown: shown ?? this.shown,
    arrivals: arrivals ?? this.arrivals,
    apps: apps ?? this.apps,
    folders: folders ?? this.folders,
    cells: cells ?? this.cells,
  );
}

/// The cells of a desktop of [area].
@immutable
final class DesktopGrid {
  DesktopGrid(this.area)
    : columns = area.width ~/ desktopCellSize.width,
      rows = area.height ~/ desktopCellSize.height;

  late final Size cell = Size(
    area.width / math.max(1, columns),
    area.height / math.max(1, rows),
  );

  final Size area;
  final int columns;
  final int rows;

  Rect rectOf(DesktopCell cell) =>
      Offset(
        area.width - (cell.column + 1) * this.cell.width,
        cell.row * this.cell.height,
      ) &
      this.cell;

  bool has(DesktopCell cell) => cell.column < columns && cell.row < rows;

  /// The cell under [point], or the nearest one.
  DesktopCell? cellAt(Offset point) => columns == 0 || rows == 0
      ? null
      : (
          column: ((area.width - point.dx) ~/ cell.width).clamp(0, columns - 1),
          row: (point.dy ~/ cell.height).clamp(0, rows - 1),
        );

  /// Going down from the top right.
  Iterable<DesktopCell> get _down sync* {
    for (var column = 0; column < columns; column++) {
      for (var row = 0; row < rows; row++) {
        yield (column: column, row: row);
      }
    }
  }

  /// Along the bottom, from the left.
  Iterable<DesktopCell> get _along sync* {
    for (var row = rows - 1; row >= 0; row--) {
      for (var column = columns - 1; column >= 0; column--) {
        yield (column: column, row: row);
      }
    }
  }

  /// Where [items] go around [taken]. One whose own place is gone moves to a
  /// free one without forgetting it; one there is no room for is left out.
  Map<String, DesktopCell> place(
    Iterable<DesktopItem> items,
    Map<String, DesktopCell> cells,
    Iterable<Rect> taken,
  ) {
    final result = <String, DesktopCell>{};
    final used = <DesktopCell>{};
    bool free(DesktopCell cell) =>
        has(cell) &&
        !used.contains(cell) &&
        !taken.any((rect) => rect.overlaps(rectOf(cell).deflate(1)));
    final rest = <DesktopItem>[];
    for (final item in items) {
      final cell = cells[item.id];
      if (cell != null && free(cell)) {
        used.add(cell);
        result[item.id] = cell;
      } else {
        rest.add(item);
      }
    }
    for (final item in rest) {
      final arrival = item is DesktopFile && item.landed != null;
      final cell = (arrival ? _along : _down).where(free).firstOrNull;
      if (cell == null) continue;
      used.add(cell);
      result[item.id] = cell;
    }
    return result;
  }

  /// The free cell nearest to [wanted].
  DesktopCell? nearestFree(
    DesktopCell wanted,
    Set<DesktopCell> used,
    Iterable<Rect> taken,
  ) {
    DesktopCell? best;
    var distance = double.infinity;
    for (final cell in _down) {
      if (used.contains(cell) ||
          taken.any((rect) => rect.overlaps(rectOf(cell).deflate(1)))) {
        continue;
      }
      final d = (rectOf(cell).center - rectOf(wanted).center).distance;
      if (d < distance) {
        distance = d;
        best = cell;
      }
    }
    return best;
  }
}

/// Notices a pointer shaken from side to side.
final class WiggleDetector {
  static const _window = Duration(milliseconds: 750);
  static const _turns = 4;

  /// How far each stroke has to go; a hand at rest shakes less.
  static const _stroke = 16.0;

  final _times = <Duration>[];
  double? _extreme;
  var _direction = 0;

  void reset() {
    _times.clear();
    _extreme = null;
    _direction = 0;
  }

  /// True once enough strokes came one after the other.
  bool add(double x, Duration time) {
    final extreme = _extreme;
    if (extreme == null) {
      _extreme = x;
      return false;
    }
    final travel = x - extreme;
    if (_direction != 0 && travel.sign == _direction) {
      _extreme = x;
      return false;
    }
    if (travel.abs() < _stroke) return false;
    _direction = travel.sign.toInt();
    _extreme = x;
    _times
      ..add(time)
      ..removeWhere((earlier) => time - earlier > _window);
    if (_times.length < _turns) return false;
    reset();
    return true;
  }
}

/// How the icons can be put in order, once.
enum DesktopSort { name, type, newest, size }

/// The folders this desktop reads, from the user's XDG settings.
@immutable
final class DesktopFolders {
  const DesktopFolders({
    this.desktop,
    this.arrivals = const [],
    this.templates,
    this.downloads,
  });

  final String? desktop;
  final List<String> arrivals;

  /// Files to start new ones from.
  final String? templates;

  /// Where browsers put what they download.
  final String? downloads;

  static DesktopFolders read([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final home = env['HOME'];
    if (home == null || !home.startsWith('/')) return const DesktopFolders();
    final config = env['XDG_CONFIG_HOME'];
    var text = '';
    try {
      text = File(
        '${config != null && config.startsWith('/') ? config : '$home/.config'}'
        '/user-dirs.dirs',
      ).readAsStringSync();
    } on FileSystemException {
      // The usual names, then.
    } on FormatException {
      // The same.
    }
    String? folder(String key, String fallback) {
      final match = RegExp(
        '^XDG_${key}_DIR="(.*)"',
        multiLine: true,
      ).firstMatch(text);
      var path = (match?[1] ?? '$home/$fallback').replaceFirst(r'$HOME', home);
      while (path.length > 1 && path.endsWith('/')) {
        path = path.substring(0, path.length - 1);
      }
      // A folder that is turned off points at the home folder.
      return path == home || !path.startsWith('/') ? null : path;
    }

    final desktop = folder('DESKTOP', 'Desktop');
    final pictures = folder('PICTURES', 'Pictures');
    return DesktopFolders(
      desktop: desktop,
      templates: folder('TEMPLATES', 'Templates'),
      downloads: folder('DOWNLOAD', 'Downloads'),
      arrivals: [
        for (final path in {
          ?folder('DOWNLOAD', 'Downloads'),
          if (pictures != null) '$pictures/Screenshots',
        })
          if (path != desktop) path,
      ],
    );
  }
}

/// A file still being written, or not meant to be seen.
bool isPassingFile(String name) =>
    name.startsWith('.') ||
    RegExp(
      r'(\.(part|crdownload|tmp|download|partial)|~)$',
      caseSensitive: false,
    ).hasMatch(name);

/// [name], or `name (2)` and on, whichever [taken] does not have.
String freeName(String name, bool Function(String) taken) {
  if (!taken(name)) return name;
  final dot = name.startsWith(RegExp('.+\\.tar\\.'))
      ? name.lastIndexOf('.tar.')
      : name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final end = dot > 0 ? name.substring(dot) : '';
  for (var n = 2; ; n++) {
    final next = '$stem ($n)$end';
    if (!taken(next)) return next;
  }
}

/// The arrangement, in `$XDG_CONFIG_HOME/denial/material-you-desktop.json`.
final class DesktopArrangementStore {
  DesktopArrangementStore(this.file);

  final File file;
  Future<void> _pending = Future.value();

  static File? defaultFile([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final configured = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    final root = configured != null && configured.startsWith('/')
        ? configured
        : home != null && home.startsWith('/')
        ? '$home/.config'
        : null;
    return root == null ? null : File('$root/denial/material-you-desktop.json');
  }

  /// Null when there is a file but it can't be read: it is not written over.
  Future<DesktopArrangement?> read() async {
    try {
      return DesktopArrangement.fromJson(jsonDecode(await file.readAsString()));
    } on PathNotFoundException {
      return const DesktopArrangement();
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(DesktopArrangement arrangement) {
    final text = const JsonEncoder.withIndent('  ')
        .convert(arrangement.toJson());
    final task = _pending.then((_) async {
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.$pid.tmp');
      await temp.writeAsString('$text\n', flush: true);
      await temp.rename(file.path);
    });
    _pending = task.catchError((Object _) {});
    return task;
  }
}

/// How much of its stay a file that landed at [landed] has left, 1 to 0.
double stayLeft(DateTime landed, DateTime now, Duration stay) => math.max(
  0,
  math.min(1, 1 - now.difference(landed).inMilliseconds / stay.inMilliseconds),
);
