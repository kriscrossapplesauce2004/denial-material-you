import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file and the apps that opened it, as the desktop's shared list of recent
/// documents (`recently-used.xbel`) has it. GTK, Qt and KDE apps write there.
final class RecentFile {
  const RecentFile(this.path, this.apps, this.opened);

  final String path;

  /// The apps' names and commands, in lower case.
  final Set<String> apps;
  final DateTime opened;

  String get name => path.substring(path.lastIndexOf('/') + 1);
}

final _bookmark = RegExp(r'<bookmark\s([^>]*)>(.*?)</bookmark>', dotAll: true);
final _application = RegExp(r'<bookmark:application\s([^>]*?)/?>');
final _attribute = RegExp(r'''([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''');

String _unescape(String text) => text
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

Map<String, String> _attributes(String text) => {
  for (final match in _attribute.allMatches(text))
    match[1]!: _unescape(match[2] ?? match[3] ?? ''),
};

/// The program an `Exec` line or a saved command runs: `gimp` for
/// `'/usr/bin/gimp %U'`.
String? _program(String command) {
  final words = command.replaceAll(RegExp('''["']'''), '').trim();
  if (words.isEmpty) return null;
  return words.split(RegExp(r'\s+')).first.split('/').last.toLowerCase();
}

/// These run other apps, so sharing one says nothing.
const _runners = {
  'env', 'sh', 'bash', 'flatpak', 'snap', 'gtk-launch', 'gio', //
  'python', 'python3', 'java', 'electron',
};

/// The local files in [xbel], newest first. Those an app marked private stay
/// out.
List<RecentFile> parseRecentFiles(String xbel) {
  final files = <RecentFile>[];
  for (final bookmark in _bookmark.allMatches(xbel)) {
    final about = _attributes(bookmark[1]!);
    final body = bookmark[2]!;
    final uri = Uri.tryParse(about['href'] ?? '');
    if (uri == null || !uri.isScheme('file')) continue;
    if (body.contains('<bookmark:private')) continue;
    final String path;
    try {
      path = uri.toFilePath(windows: false);
    } on Object {
      continue;
    }
    if (path.length < 2 || path.endsWith('/')) continue;
    DateTime? opened;
    final apps = <String>{};
    for (final match in _application.allMatches(body)) {
      final app = _attributes(match[1]!);
      if (app['name'] case final name? when name.trim().isNotEmpty) {
        apps.add(name.trim().toLowerCase());
      }
      final program = _program(app['exec'] ?? '');
      if (program != null && !_runners.contains(program)) apps.add(program);
      final at = DateTime.tryParse(app['modified'] ?? '');
      if (at != null && (opened == null || at.isAfter(opened))) opened = at;
    }
    opened ??= DateTime.tryParse(about['modified'] ?? about['added'] ?? '');
    if (apps.isEmpty || opened == null) continue;
    files.add(RecentFile(path, apps, opened));
  }
  return files..sort((a, b) => b.opened.compareTo(a.opened));
}

/// What [app] may be called in the list.
Set<String> recentNamesOf(DesktopApp app) {
  final id = app.id.toLowerCase();
  final program = _program(app.exec);
  return {
    app.name.trim().toLowerCase(),
    id.endsWith('.desktop') ? id.substring(0, id.length - 8) : id,
    if (program != null && !_runners.contains(program)) program,
  };
}

/// The last [most] files of [app].
List<RecentFile> recentFilesOf(
  DesktopApp app,
  List<RecentFile> files, {
  int most = 4,
}) {
  final names = recentNamesOf(app);
  return files.where((f) => f.apps.any(names.contains)).take(most).toList();
}

/// Where the list is kept, or null to do without.
final recentFilesPathProvider = Provider<String?>((ref) {
  final env = Platform.environment;
  if (env.containsKey('FLUTTER_TEST')) return null;
  final data = env['XDG_DATA_HOME'];
  if (data != null && data.startsWith('/')) return '$data/recently-used.xbel';
  final home = env['HOME'];
  return home != null && home.startsWith('/')
      ? '$home/.local/share/recently-used.xbel'
      : null;
});

/// The recent files that are still there. Read again once the list changes, so
/// a menu has them the moment it opens.
final recentFilesProvider = FutureProvider<List<RecentFile>>((ref) async {
  final path = ref.watch(recentFilesPathProvider);
  if (path == null) return const [];
  Timer? again;
  StreamSubscription<FileSystemEvent>? changes;
  ref.onDispose(() {
    again?.cancel();
    changes?.cancel();
  });
  try {
    // Apps replace the file instead of writing to it: only its folder tells.
    changes = File(path).parent.watch().listen((event) {
      final moved = event is FileSystemMoveEvent ? event.destination : null;
      if (event.path != path && moved != path) return;
      again?.cancel();
      again = Timer(const Duration(milliseconds: 500), ref.invalidateSelf);
    }, onError: (Object _) {});
  } on FileSystemException {
    // It is read once, then.
  }
  return readRecentFiles(path);
});

/// Reads [path] away from the interface: the list can be megabytes long.
Future<List<RecentFile>> readRecentFiles(String path) =>
    Isolate.run(() {
      try {
        return [
          for (final file in parseRecentFiles(File(path).readAsStringSync()))
            if (FileSystemEntity.isFileSync(file.path)) file,
        ];
      } on Object {
        return const [];
      }
    });
