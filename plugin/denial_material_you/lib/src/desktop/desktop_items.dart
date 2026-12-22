import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:denial_flutter_sdk/state.dart' show denialBridgeProvider;
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Offset;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'desktop_items_model.dart';

export 'desktop_items_model.dart';

@immutable
final class DesktopItemsState {
  const DesktopItemsState({
    this.arrangement = const DesktopArrangement(),
    this.files = const [],
    this.landed = const [],
    this.notice,
  });

  final DesktopArrangement arrangement;

  /// What is in the desktop folder, folders first.
  final List<DesktopFile> files;

  /// New downloads and screenshots, newest first.
  final List<DesktopFile> landed;

  /// Something that did not work, for a moment.
  final String? notice;

  List<DesktopItem> get items => arrangement.shown
      ? [
          for (final app in arrangement.apps) DesktopAppIcon(app),
          ...arrangement.folders,
          ...files,
          if (arrangement.arrivals) ...landed,
        ]
      : const [];

  DesktopItemsState copyWith({
    DesktopArrangement? arrangement,
    List<DesktopFile>? files,
    List<DesktopFile>? landed,
    String? Function()? notice,
  }) => DesktopItemsState(
    arrangement: arrangement ?? this.arrangement,
    files: files ?? this.files,
    landed: landed ?? this.landed,
    notice: notice == null ? this.notice : notice(),
  );
}

final desktopFoldersProvider = Provider<DesktopFolders>(
  (ref) => DesktopFolders.read(),
);

final desktopArrangementStoreProvider = Provider<DesktopArrangementStore?>((
  ref,
) {
  final file = DesktopArrangementStore.defaultFile();
  return file == null ? null : DesktopArrangementStore(file);
});

final desktopItemsProvider =
    NotifierProvider<DesktopItemsController, DesktopItemsState>(
      DesktopItemsController.new,
    );

class DesktopItemsController extends Notifier<DesktopItemsState> {
  static const int _most = 400;

  /// How long a new download stays. The file itself is never touched.
  static const Duration stay = Duration(hours: 1);
  static const int _mostLanded = 5;

  DesktopArrangementStore? _store;
  DesktopFolders _folders = const DesktopFolders();
  final _watches = <StreamSubscription<FileSystemEvent>>[];
  final _settling = <String, Timer>{};
  Timer? _reading;
  Timer? _notice;
  Timer? _clock;
  var _saves = false;
  var _reads = 0;
  Completer<void> _loaded = Completer<void>();

  /// The saved arrangement and the folder were read once.
  Future<void> get loaded => _loaded.future;

  String? get folder => _folders.desktop;

  @override
  DesktopItemsState build() {
    _store = ref.watch(desktopArrangementStoreProvider);
    _folders = ref.watch(desktopFoldersProvider);
    _saves = false;
    _loaded = Completer<void>();
    ref.onDispose(() {
      for (final watch in _watches) {
        unawaited(watch.cancel());
      }
      _watches.clear();
      for (final timer in _settling.values) {
        timer.cancel();
      }
      _settling.clear();
      _reading?.cancel();
      _notice?.cancel();
      _clock?.cancel();
      _reads++;
    });
    unawaited(_start(_loaded));
    return const DesktopItemsState();
  }

  Future<void> _start(Completer<void> loaded) async {
    try {
      final saved = await _store?.read();
      if (!ref.mounted || !identical(loaded, _loaded)) return;
      _saves = saved != null;
      if (saved != null) state = state.copyWith(arrangement: saved);
      if (_folders.desktop case final path?) {
        _watch(path, (_) => _readSoon());
        await _read();
      }
      if (!ref.mounted || !identical(loaded, _loaded)) return;
      for (final path in _folders.arrivals) {
        _watch(path, _arrived);
      }
    } finally {
      loaded.complete();
    }
  }

  void _watch(String path, void Function(FileSystemEvent) onEvent) {
    try {
      final folder = Directory(path);
      if (!folder.existsSync()) return;
      _watches.add(folder.watch().listen(onEvent, onError: (Object _) {}));
    } on FileSystemException {
      // It is read once, then.
    }
  }

  void _readSoon() {
    _reading?.cancel();
    _reading = Timer(const Duration(milliseconds: 120), _read);
  }

  Future<void> _read() async {
    final path = _folders.desktop;
    if (path == null) return;
    final read = ++_reads;
    final files = <DesktopFile>[];
    try {
      await for (final entity in Directory(path).list().take(_most * 2)) {
        final file = DesktopFile(
          entity.path,
          directory: FileSystemEntity.isDirectorySync(entity.path),
        );
        if (isPassingFile(file.name)) continue;
        files.add(
          file.kind == DesktopFileKind.shortcut
              ? DesktopFile(file.path, title: await _shortcutName(file.path))
              : file,
        );
        if (files.length == _most) break;
      }
    } on FileSystemException {
      // Gone, or not ours to read: nothing to show.
    }
    if (!ref.mounted || read != _reads) return;
    files.sort((a, b) {
      if (a.directory != b.directory) return a.directory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    if (!listEquals(files, state.files)) state = state.copyWith(files: files);
  }

  static Future<String?> _shortcutName(String path) async {
    try {
      final file = File(path);
      if (await file.length() > 256 * 1024) return null;
      return RegExp(
        r'^Name=(.+)$',
        multiLine: true,
      ).firstMatch(await file.readAsString())?[1]?.trim();
    } on Object {
      return null;
    }
  }

  // Arrivals.

  void _arrived(FileSystemEvent event) {
    if (event is FileSystemDeleteEvent) return _leave(event.path);
    var path = event.path;
    if (event is FileSystemMoveEvent) {
      _leave(path);
      final to = event.destination;
      if (to == null) return;
      path = to;
    } else if (event is! FileSystemCreateEvent &&
        !_settling.containsKey(path)) {
      // An old file someone edits did not just land.
      return;
    }
    if (isPassingFile(path.substring(path.lastIndexOf('/') + 1))) return;
    _settling.remove(path)?.cancel();
    _settling[path] = Timer(const Duration(milliseconds: 1200), () {
      _settling.remove(path);
      unawaited(land(path));
    });
  }

  @visibleForTesting
  Future<void> land(String path, {DateTime? at}) async {
    final stat = await FileStat.stat(path);
    // Browsers hold the name with an empty file first.
    if (!ref.mounted ||
        stat.type != FileSystemEntityType.file ||
        stat.size == 0) {
      return;
    }
    state = state.copyWith(
      landed: [
        DesktopFile(path, landed: at ?? DateTime.now()),
        for (final file in state.landed)
          if (file.path != path) file,
      ].take(_mostLanded).toList(),
    );
    _clock ??= Timer.periodic(const Duration(seconds: 30), (_) => _expire());
  }

  void _expire() {
    final now = DateTime.now();
    // A new list even when all stay: the rings run on.
    final staying = [
      for (final file in state.landed)
        if (now.difference(file.landed!) < stay) file,
    ];
    state = state.copyWith(landed: staying);
    if (staying.isEmpty) {
      _clock?.cancel();
      _clock = null;
    }
  }

  void _leave(String path) {
    _settling.remove(path)?.cancel();
    if (state.landed.any((file) => file.path == path)) {
      state = state.copyWith(
        landed: [
          for (final file in state.landed)
            if (file.path != path) file,
        ],
      );
    }
  }

  /// Takes a new arrival off the desktop. The file stays where it is.
  void dismiss(DesktopFile file) => _leave(file.path);

  /// Moves an arrival into the desktop folder, for good.
  Future<void> keep(DesktopFile file, {DesktopCell? cell}) async {
    final moved = await _moveTo(folder, [file.path]);
    if (cell != null && moved.length == 1) {
      place({'file:${_nameOf(moved.first)}': cell});
    }
  }

  // The arrangement.

  void _arrange(DesktopArrangement next) {
    state = state.copyWith(arrangement: next);
    final store = _store;
    if (store == null || !_saves) return;
    unawaited(store.write(next).catchError((Object _) {}));
  }

  void place(Map<String, DesktopCell> cells) => _arrange(
    state.arrangement.copyWith(cells: {...state.arrangement.cells, ...cells}),
  );

  /// Back to neat columns.
  void tidy() => _arrange(state.arrangement.copyWith(cells: const {}));

  void show(bool shown) => _arrange(state.arrangement.copyWith(shown: shown));

  void showArrivals(bool shown) =>
      _arrange(state.arrangement.copyWith(arrivals: shown));

  void addApp(String appId) {
    final now = state.arrangement;
    if (now.hasApp(appId)) {
      if (!now.shown) show(true);
      return;
    }
    _arrange(now.copyWith(shown: true, apps: [...now.apps, appId]));
  }

  DesktopArrangement _without(String appId, DesktopArrangement from) {
    final apps = [
      for (final app in from.apps)
        if (app != appId) app,
    ];
    final folders = <DesktopAppFolder>[];
    final cells = {...from.cells}..remove('app:$appId');
    for (final folder in from.folders) {
      final left = [
        for (final app in folder.apps)
          if (app != appId) app,
      ];
      if (left.length > 1 || left.length == folder.apps.length) {
        folders.add(DesktopAppFolder(folder.key, folder.name, left));
        continue;
      }
      // As on Android, a folder of one is that app again, in its place.
      final cell = cells.remove(folder.id);
      if (left.isEmpty) continue;
      apps.add(left.single);
      if (cell != null) cells['app:${left.single}'] = cell;
    }
    return from.copyWith(apps: apps, folders: folders, cells: cells);
  }

  void removeApp(String appId) => _arrange(_without(appId, state.arrangement));

  void removeFolder(DesktopAppFolder folder) {
    final now = state.arrangement;
    _arrange(
      now.copyWith(
        folders: [
          for (final other in now.folders)
            if (other.key != folder.key) other,
        ],
        cells: {...now.cells}..remove(folder.id),
      ),
    );
  }

  /// Takes one app out of its folder and puts it back on the desktop.
  void takeOut(String appId) {
    final left = _without(appId, state.arrangement);
    _arrange(
      left.copyWith(
        apps: [
          for (final app in left.apps)
            if (app != appId) app,
          appId,
        ],
      ),
    );
  }

  /// Drops the app [appId] on [target], an app or a folder of apps, which is
  /// at [cell].
  void combine(String appId, DesktopItem target, DesktopCell cell) {
    if (target case DesktopAppIcon(appId: final other)) {
      if (other == appId) return;
      final left = _without(other, _without(appId, state.arrangement));
      final keys = {for (final folder in left.folders) folder.key};
      var key = 1;
      while (keys.contains('$key')) {
        key++;
      }
      final folder = DesktopAppFolder('$key', 'Apps', [other, appId]);
      _arrange(
        left.copyWith(
          folders: [...left.folders, folder],
          cells: {...left.cells, folder.id: cell},
        ),
      );
    } else if (target is DesktopAppFolder) {
      if (target.apps.contains(appId)) return;
      final left = _without(appId, state.arrangement);
      _arrange(
        left.copyWith(
          folders: [
            for (final folder in left.folders)
              folder.key == target.key
                  ? DesktopAppFolder(folder.key, folder.name, [
                      ...folder.apps,
                      appId,
                    ])
                  : folder,
          ],
        ),
      );
    }
  }

  // Files.

  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  static bool _exists(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false) !=
      FileSystemEntityType.notFound;

  void _say(String notice) {
    if (!ref.mounted) return;
    state = state.copyWith(notice: () => notice);
    _notice?.cancel();
    _notice = Timer(const Duration(seconds: 4), () {
      state = state.copyWith(notice: () => null);
    });
  }

  Future<bool> _run(
    String program,
    List<String> arguments, {
    String? workingDirectory,
  }) async {
    try {
      final result = await Process.run(
        program,
        arguments,
        workingDirectory: workingDirectory,
      );
      return result.exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  void open(DesktopFile file) {
    // Like other desktops, one that is not marked executable is only text.
    final launch =
        file.kind == DesktopFileKind.shortcut &&
        FileStat.statSync(file.path).mode & 0x40 != 0;
    ref
        .read(denialBridgeProvider)
        .launchApplication(
          launch ? ['gio', 'launch', file.path] : ['xdg-open', file.path],
        );
  }

  /// Opens the folder a file is in.
  void openFolder([String? path]) {
    final target = path ?? folder;
    if (target != null) {
      ref.read(denialBridgeProvider).launchApplication(['xdg-open', target]);
    }
  }

  Future<String?> newFolder({DesktopCell? cell}) async {
    final parent = folder;
    if (parent == null) return null;
    try {
      final name = freeName('New folder', (name) => _exists('$parent/$name'));
      await Directory('$parent/$name').create(recursive: true);
      if (cell != null) place({'file:$name': cell});
      await _read();
      return name;
    } on FileSystemException {
      _say('Couldn’t make a folder');
      return null;
    }
  }

  /// An empty text file, or a copy of [template]. Answers its name.
  Future<String?> newFile({String? template, DesktopCell? cell}) async {
    final parent = folder;
    if (parent == null) return null;
    final name = freeName(
      template == null ? 'New text file.txt' : _nameOf(template),
      (name) => _exists('$parent/$name'),
    );
    final path = '$parent/$name';
    try {
      await Directory(parent).create(recursive: true);
      if (template == null) {
        await File(path).create(exclusive: true);
      } else {
        await File(template).copy(path);
      }
    } on FileSystemException {
      _say('Couldn’t make “$name”');
      return null;
    }
    if (cell != null) place({'file:$name': cell});
    await _read();
    return name;
  }

  /// The files in the user's Templates folder.
  List<String> get templates {
    final path = _folders.templates;
    if (path == null) return const [];
    try {
      return [
        for (final entity in Directory(path).listSync().take(200))
          if (entity is File && !isPassingFile(_nameOf(entity.path)))
            entity.path,
      ]..sort();
    } on FileSystemException {
      return const [];
    }
  }

  /// Makes a copy of each of [files] beside it.
  Future<void> duplicate(List<DesktopFile> files) async {
    for (final file in files) {
      final parent = File(file.path).parent.path;
      final name = freeName(file.name, (name) => _exists('$parent/$name'));
      if (!await _run('cp', [
        '-r',
        '-n',
        '-T',
        '--',
        file.path,
        '$parent/$name',
      ])) {
        _say('Couldn’t copy “${file.name}”');
      }
    }
    await _read();
  }

  /// Puts the copied files, or a copied picture, on the desktop.
  Future<void> paste({DesktopCell? cell}) async {
    final parent = folder;
    if (parent == null) return;
    try {
      final listed = await Process.run('wl-paste', ['--list-types']);
      final types = '${listed.stdout}'.split('\n').map((t) => t.trim()).toSet();
      if (listed.exitCode != 0) return _say('Nothing to paste');
      if (types.contains('text/uri-list')) {
        final copied = await Process.run('wl-paste', [
          '--no-newline',
          '--type',
          'text/uri-list',
        ]);
        return await copyHere([
          for (final line in '${copied.stdout}'.split('\n'))
            if (line.trim().isNotEmpty && !line.startsWith('#'))
              ?Uri.tryParse(line.trim()),
        ], cell: cell);
      }
      if (types.contains('image/png')) {
        final picture = await Process.run('wl-paste', [
          '--type',
          'image/png',
        ], stdoutEncoding: null);
        final name = freeName(
          'Pasted picture.png',
          (name) => _exists('$parent/$name'),
        );
        await File('$parent/$name')
            .writeAsBytes(picture.stdout as List<int>, flush: true);
        if (cell != null) place({'file:$name': cell});
        return await _read();
      }
      _say('Only files and pictures can be pasted here');
    } on ProcessException {
      _say('Pasting needs wl-clipboard');
    } on FileSystemException {
      _say('Couldn’t paste');
    }
  }

  /// [state]'s items in the order [by] asks for: apps, then folders, then
  /// files.
  Future<List<DesktopItem>> sorted(DesktopSort by) async {
    final stats = {
      for (final file in state.files) file.path: await FileStat.stat(file.path),
    };
    final files = [...state.files]
      ..sort((a, b) {
        if (a.directory != b.directory) return a.directory ? -1 : 1;
        final first = switch (by) {
          DesktopSort.name => 0,
          DesktopSort.type => a.kind.index.compareTo(b.kind.index),
          DesktopSort.newest => stats[b.path]!.modified.compareTo(
            stats[a.path]!.modified,
          ),
          DesktopSort.size => stats[b.path]!.size.compareTo(
            stats[a.path]!.size,
          ),
        };
        return first != 0
            ? first
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return [
      for (final item in state.items)
        if (item is! DesktopFile) item,
      ...files,
    ];
  }

  /// Renames [item]; false when the name can't be used.
  Future<bool> rename(DesktopItem item, String name) async {
    final to = name.trim();
    if (to.isEmpty) return false;
    if (item is DesktopAppFolder) {
      final now = state.arrangement;
      _arrange(
        now.copyWith(
          folders: [
            for (final folder in now.folders)
              folder.key == item.key
                  ? DesktopAppFolder(folder.key, to, folder.apps)
                  : folder,
          ],
        ),
      );
      return true;
    }
    if (item is! DesktopFile || item.name == to) return item is DesktopFile;
    if (to.contains('/') || to == '.' || to == '..') {
      _say('That name can’t be used');
      return false;
    }
    final path = '${File(item.path).parent.path}/$to';
    if (_exists(path)) {
      _say('“$to” is already there');
      return false;
    }
    try {
      item.directory
          ? await Directory(item.path).rename(path)
          : await File(item.path).rename(path);
    } on FileSystemException {
      _say('Couldn’t rename “${item.name}”');
      return false;
    }
    final cell = state.arrangement.cells[item.id];
    if (cell != null && item.landed == null) place({'file:$to': cell});
    await _read();
    return true;
  }

  Future<void> trash(List<DesktopFile> files) async {
    if (files.isEmpty) return;
    if (!await _run('gio', ['trash', for (final file in files) file.path])) {
      _say('Couldn’t move to Trash');
    }
    await _read();
  }

  /// Moves [paths] into [target] without writing over anything. Answers where
  /// they are now.
  Future<List<String>> _moveTo(String? target, List<String> paths) async {
    if (target == null) return const [];
    final moved = <String>[];
    for (final path in paths) {
      if (path == target || File(path).parent.path == target) continue;
      if (target.startsWith('$path/')) continue;
      final name = freeName(_nameOf(path), (name) => _exists('$target/$name'));
      final to = '$target/$name';
      // `mv` also crosses file systems.
      if (await _run('mv', ['-n', '-T', '--', path, to]) && !_exists(path)) {
        moved.add(to);
      } else {
        _say('Couldn’t move “${_nameOf(path)}”');
      }
    }
    await _read();
    return moved;
  }

  Future<void> moveInto(DesktopFile into, List<DesktopFile> files) =>
      _moveTo(into.path, [for (final file in files) file.path]);

  /// A new folder around [files].
  Future<String?> gather(List<DesktopFile> files, {DesktopCell? cell}) async {
    final name = await newFolder(cell: cell);
    if (name == null) return null;
    await _moveTo('$folder/$name', [for (final file in files) file.path]);
    return name;
  }

  /// Copies files dropped here from an app.
  Future<void> copyHere(List<Uri> uris, {DesktopCell? cell}) async {
    final parent = folder;
    if (parent == null) return;
    for (final uri in uris) {
      if (!uri.isScheme('file')) continue;
      final String path;
      try {
        path = uri.toFilePath();
      } on Object {
        continue;
      }
      if (File(path).parent.path == parent) continue;
      final name = freeName(_nameOf(path), (name) => _exists('$parent/$name'));
      if (uris.length == 1 && cell != null) place({'file:$name': cell});
      if (!await _run('cp', ['-r', '-n', '-T', '--', path, '$parent/$name'])) {
        _say('Couldn’t copy “${_nameOf(path)}”');
      }
    }
    await _read();
  }

  Future<void> compress(List<DesktopFile> files) async {
    if (files.isEmpty) return;
    final parent = File(files.first.path).parent.path;
    final name = freeName(
      files.length == 1 ? '${files.single.name}.zip' : 'Archive.zip',
      (name) => _exists('$parent/$name'),
    );
    if (!await _run('zip', [
      '-q',
      '-r',
      './$name',
      for (final file in files) './${file.name}',
    ], workingDirectory: parent)) {
      _say('Couldn’t make a zip file');
    }
    await _read();
  }

  Future<void> extract(DesktopFile file) async {
    final parent = folder ?? File(file.path).parent.path;
    final stem = file.name.replaceFirst(
      RegExp(r'(\.tar)?\.[^.]+$', caseSensitive: false),
      '',
    );
    final name = freeName(stem, (name) => _exists('$parent/$name'));
    final target = Directory('$parent/$name');
    try {
      await target.create(recursive: true);
    } on FileSystemException {
      return _say('Couldn’t extract “${file.name}”');
    }
    final zip = file.name.toLowerCase().endsWith('.zip');
    final ok = zip
        ? await _run('unzip', ['-q', '-n', file.path, '-d', target.path])
        : await _run('tar', ['-xf', file.path, '-C', target.path]);
    if (!ok) {
      _say('Couldn’t extract “${file.name}”');
      try {
        // Only goes if nothing came out.
        await target.delete();
      } on FileSystemException {
        // What did come out stays.
      }
    }
    await _read();
  }

  /// Puts [files] on the clipboard, to paste in a file manager or a chat.
  Future<void> copy(List<DesktopFile> files) async {
    try {
      final process = await Process.start('wl-copy', ['-t', 'text/uri-list']);
      process.stdin.write(
        [for (final file in files) '${Uri.file(file.path)}\r\n'].join(),
      );
      await process.stdin.close();
      unawaited(process.stdout.drain<void>());
      unawaited(process.stderr.transform(utf8.decoder).drain<void>());
      if (await process.exitCode != 0) _say('Couldn’t copy');
    } on Object {
      _say('Copying needs wl-clipboard');
    }
  }

  /// Hangs a picture on every display, spreading from [origin], a fraction
  /// of the screen.
  void useAsWallpaper(DesktopFile file, Offset origin) {
    final resource = WallpaperResource.file(file.path);
    ref
        .read(wallpaperControllerProvider.notifier)
        .commitCandidate(
          WallpaperCandidate(
            id: file.path,
            providerId: 'local',
            label: file.name,
            previewUri: Uri.file(file.path),
            width: 0,
            height: 0,
            resource: resource,
          ),
          resource,
          revealOriginFraction: origin,
          target: const WallpaperTarget.all(),
        );
  }
}
