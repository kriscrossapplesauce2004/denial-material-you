import 'dart:collection';
import 'dart:io';
import 'dart:isolate';

import '../omnibox/omnibox_models.dart';
import '../omnibox/omnibox_router.dart';

/// Folders full of files nobody looks for by name.
const _skipped = {
  'node_modules',
  '__pycache__',
  'target',
  'build',
  'dist',
  'vendor',
  'venv',
  'site-packages',
  'snap',
  'lost+found',
};

/// The names of the files under [root], nearest first. Hidden ones, links and
/// [_skipped] folders stay out.
List<OmniboxFileItem> listUserFiles(
  String root, {
  int most = 40000,
  int depth = 7,
}) {
  final files = <OmniboxFileItem>[];
  final folders = Queue<(String, int)>()..add((root, 0));
  while (folders.isNotEmpty && files.length < most) {
    final (folder, level) = folders.removeFirst();
    final List<FileSystemEntity> entries;
    try {
      entries = Directory(folder).listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    for (final entry in entries) {
      final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
      if (name.startsWith('.') || entry is Link) continue;
      final directory = entry is Directory;
      if (directory && _skipped.contains(name)) continue;
      files.add(
        OmniboxFileItem(path: entry.path, name: name, isDirectory: directory),
      );
      if (files.length == most) break;
      if (directory && level + 1 < depth) folders.add((entry.path, level + 1));
    }
  }
  return files;
}

/// Reads the home folder's file names away from the interface.
Future<OmniboxFileIndex> indexUserFiles(String root) =>
    Isolate.run(() => OmniboxFileIndex(listUserFiles(root)));

/// Keeps [OmniboxRouter.fileIndex] fresh enough: each opening of the launcher
/// asks, and names older than [age] are read again.
class LauncherFiles {
  LauncherFiles({this.root, this.age = const Duration(minutes: 3)});

  final String? root;
  final Duration age;
  DateTime? _read;
  Future<void>? _reading;

  Future<void> refresh(OmniboxRouter router, {DateTime? now}) {
    final path = root;
    final at = now ?? DateTime.now();
    if (path == null || (_read != null && at.difference(_read!) < age)) {
      return _reading ?? Future.value();
    }
    return _reading ??= () async {
      try {
        router.fileIndex = await indexUserFiles(path);
        _read = at;
      } on Object {
        // Search goes on without files.
      } finally {
        _reading = null;
      }
    }();
  }
}
