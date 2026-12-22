import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// How browsers and download tools name a file they are still writing.
const _partialSuffixes = ['.crdownload', '.part', '.opdownload'];

String? _partialSuffix(String path) {
  for (final suffix in _partialSuffixes) {
    if (path.endsWith(suffix)) return suffix;
  }
  return null;
}

String _name(String path) => path.substring(path.lastIndexOf('/') + 1);

/// What a browser wrote down about a file it is downloading.
typedef DownloadFacts = ({int total, String target});

final class WatchedDownload {
  WatchedDownload({
    required this.partial,
    required this.bytes,
    required this.seen,
  }) : found = seen;

  /// Where the unfinished file is.
  String partial;
  int bytes;
  int? total;

  /// Where the finished file goes, once a browser told or it is there.
  String? target;
  double speed = 0;
  bool stalled = false;
  bool done = false;

  final DateTime found;
  DateTime seen;
  DateTime? _grew;
  DateTime? _asked;
  DateTime? doneAt;

  /// An old leftover never grows, and never shows.
  bool get started => _grew != null;

  double? get progress {
    final total = this.total;
    if (done) return 1;
    if (total == null || total <= 0) return null;
    return (bytes / total).clamp(0.0, 1.0);
  }

  String get title {
    final target = this.target;
    if (target != null) return _name(target);
    final name = _name(partial);
    final suffix = _partialSuffix(name) ?? '';
    final bare = name.substring(0, name.length - suffix.length);
    // Chromium's name until it knows where the file goes.
    return RegExp(r'^Unconfirmed \d+$').hasMatch(bare) ? 'Download' : bare;
  }
}

/// Follows the unfinished files in the downloads folder. No browser tells the
/// desktop about its downloads here: Chromium only does on Unity and Plasma,
/// and Firefox not at all.
class DownloadWatch {
  DownloadWatch({
    required this.folder,
    required this.facts,
    required this.onChanged,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final String folder;

  /// Looks up the size and name of an unfinished file.
  final Future<DownloadFacts?> Function(String partial) facts;
  final void Function() onChanged;
  final DateTime Function() _now;

  /// How long a finished download stays.
  static const linger = Duration(seconds: 12);
  static const _stall = Duration(seconds: 8);
  static const _forget = Duration(minutes: 5);

  final _known = <String, WatchedDownload>{};
  StreamSubscription<FileSystemEvent>? _events;
  Timer? _tick;
  var _scanning = false;
  var _disposed = false;

  List<WatchedDownload> get downloads => [
    for (final d in _known.values)
      if (d.started) d,
  ];

  void start() {
    try {
      _events = Directory(folder)
          .watch(events: FileSystemEvent.create | FileSystemEvent.move)
          .listen(
            (event) {
              if (_tick != null && !_idle) return;
              final moved = event is FileSystemMoveEvent
                  ? event.destination
                  : null;
              if (_partialSuffix(event.path) != null ||
                  (moved != null && _partialSuffix(moved) != null)) {
                _wake();
              }
            },
            onError: (Object _) {},
            cancelOnError: true,
          );
    } on FileSystemException {
      return;
    }
    unawaited(scan());
  }

  void _wake() {
    if (_disposed) return;
    _idle = false;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => scan());
    unawaited(scan());
  }

  void dismiss(String partial) {
    if (_known.remove(partial) != null) onChanged();
  }

  void dispose() {
    _disposed = true;
    _tick?.cancel();
    unawaited(_events?.cancel());
  }

  /// Reads the folder once. Public for tests.
  Future<void> scan() async {
    if (_scanning || _disposed) return;
    _scanning = true;
    try {
      await _scan();
    } on FileSystemException {
      // The folder went away, or a file did while it was looked at.
    } finally {
      _scanning = false;
    }
  }

  Future<void> _scan() async {
    final now = _now();
    final sizes = <String, int>{};
    await for (final entity in Directory(folder).list(followLinks: false)) {
      if (entity is! File || _partialSuffix(entity.path) == null) continue;
      final stat = await entity.stat();
      if (stat.type == FileSystemEntityType.file) {
        sizes[entity.path] = stat.size;
      }
    }

    var changed = false;
    final added = {
      for (final path in sizes.keys)
        if (!_known.containsKey(path)) path,
    };
    for (final download in [..._known.values]) {
      if (download.done) {
        if (now.difference(download.doneAt!) > linger) {
          _known.remove(download.partial);
          changed = true;
        }
        continue;
      }
      final size = sizes[download.partial];
      if (size == null) {
        // Chromium renames the file once it knows what to call it.
        final renamed = added
            .where((path) => sizes[path]! >= download.bytes)
            .firstOrNull;
        _known.remove(download.partial);
        if (renamed != null &&
            download.partial.contains('Unconfirmed ') &&
            !renamed.contains('Unconfirmed ')) {
          added.remove(renamed);
          download.partial = renamed;
          _known[renamed] = download;
          changed = true;
          continue;
        }
        final finished = await _finished(download, now);
        if (finished != null) {
          download
            ..target = finished
            ..done = true
            ..doneAt = now;
          if (download.started) _known[download.partial] = download;
        }
        changed = true;
        continue;
      }

      final elapsed = now.difference(download.seen).inMilliseconds / 1000;
      if (size > download.bytes) {
        final speed = elapsed <= 0 ? 0.0 : (size - download.bytes) / elapsed;
        // Steady enough to read, quick enough to follow.
        download.speed = download.speed == 0
            ? speed
            : download.speed * 0.7 + speed * 0.3;
        download
          ..bytes = size
          .._grew = now
          ..stalled = false;
        changed = true;
      } else {
        final quiet = now.difference(download._grew ?? download.seen);
        if (download.started && quiet > _forget) {
          // Paused for good, or the browser is gone. It shows again when it
          // grows again.
          download._grew = null;
          changed = true;
        } else if (download.started && !download.stalled && quiet > _stall) {
          download
            ..stalled = true
            ..speed = 0;
          changed = true;
        }
      }
      download.seen = now;
      final asked = download._asked;
      if (download.started &&
          download.total == null &&
          (asked == null || now.difference(asked).inSeconds >= 3)) {
        download._asked = now;
        final known = await facts(download.partial);
        if (known != null) {
          if (known.total > 0) download.total = known.total;
          if (known.target.isNotEmpty) download.target = known.target;
          changed = true;
        }
      }
    }
    for (final path in added) {
      _known[path] = WatchedDownload(
        partial: path,
        bytes: sizes[path]!,
        seen: now,
      );
    }
    if (_disposed) return;
    if (_known.isEmpty) {
      _tick?.cancel();
      _tick = null;
    } else {
      final idle = _known.values.every(
        (d) =>
            d.stalled ||
            !d.started && !d.done && now.difference(d.found) > _stall,
      );
      _setPace(idle);
    }
    if (changed) onChanged();
  }

  /// Leftovers and paused files are looked at less often.
  void _setPace(bool idle) {
    if (_events == null) return;
    if (_tick != null && _idle == idle) return;
    _idle = idle;
    _tick?.cancel();
    _tick = Timer.periodic(Duration(seconds: idle ? 5 : 1), (_) => scan());
  }

  bool _idle = false;

  /// The finished file, or null for a download that was cancelled.
  Future<String?> _finished(WatchedDownload download, DateTime now) async {
    final suffix = _partialSuffix(download.partial)!;
    final bare = download.partial.substring(
      0,
      download.partial.length - suffix.length,
    );
    for (final path in [?download.target, bare]) {
      final stat = await FileStat.stat(path);
      if (stat.type == FileSystemEntityType.file && stat.size > 0) return path;
    }
    // Nobody said where it went: it is as large, and just got there.
    await for (final entity in Directory(folder).list(followLinks: false)) {
      if (entity is! File || _partialSuffix(entity.path) != null) continue;
      final stat = await entity.stat();
      if (stat.size >= download.bytes &&
          stat.size > 0 &&
          now.difference(stat.changed).inSeconds.abs() <= 5) {
        return entity.path;
      }
    }
    return null;
  }
}

/// Reads what Firefox and Chromium keep about the downloads they are at. Only
/// the size and the file name of the file asked about are looked at.
class BrowserDownloadFacts {
  BrowserDownloadFacts(this.home, {this.sqlite = 'sqlite3'});

  final String home;
  final String sqlite;

  static const _firefox = [
    '.mozilla/firefox',
    '.config/mozilla/firefox',
    '.librewolf',
    '.config/librewolf/librewolf',
    '.waterfox',
    '.zen',
    '.config/zen',
    '.floorp',
    'snap/firefox/common/.mozilla/firefox',
    '.var/app/org.mozilla.firefox/.mozilla/firefox',
    '.var/app/io.gitlab.librewolf-community/.librewolf',
    '.var/app/app.zen_browser.zen/.zen',
  ];

  static const _chromium = [
    '.config/google-chrome',
    '.config/google-chrome-beta',
    '.config/google-chrome-unstable',
    '.config/chromium',
    '.config/BraveSoftware/Brave-Browser',
    '.config/vivaldi',
    '.config/microsoft-edge',
    '.config/opera',
    '.var/app/com.google.Chrome/config/google-chrome',
    '.var/app/org.chromium.Chromium/config/chromium',
    '.var/app/com.brave.Browser/config/BraveSoftware/Brave-Browser',
  ];

  Future<DownloadFacts?> call(String partial) =>
      partial.endsWith('.part') ? _askFirefox(partial) : _askChromium(partial);

  Stream<File> _inProfiles(List<String> roots, String name) async* {
    for (final root in roots) {
      final folder = Directory('$home/$root');
      if (!await folder.exists()) continue;
      // Opera keeps its only profile in the folder itself.
      final own = File('${folder.path}/$name');
      if (await own.exists()) yield own;
      try {
        await for (final profile in folder.list()) {
          if (profile is! Directory) continue;
          final file = File('${profile.path}/$name');
          if (await file.exists()) yield file;
        }
      } on FileSystemException {
        continue;
      }
    }
  }

  Future<DownloadFacts?> _askFirefox(String partial) async {
    await for (final file in _inProfiles(_firefox, 'downloads.json')) {
      try {
        if (await file.length() > 4 << 20) continue;
        final facts = factsFromFirefox(await file.readAsString(), partial);
        if (facts != null) return facts;
      } on Object {
        // Half written, or not ours to read.
      }
    }
    return null;
  }

  Future<DownloadFacts?> _askChromium(String partial) async {
    final quoted = partial.replaceAll("'", "''");
    await for (final file in _inProfiles(_chromium, 'History')) {
      try {
        final result = await Process.run(sqlite, [
          '-readonly',
          '-batch',
          '-noheader',
          // Chromium holds a lock on it for as long as it runs.
          '${Uri.file(file.path)}?immutable=1',
          'SELECT total_bytes, target_path FROM downloads '
              "WHERE current_path = '$quoted' ORDER BY id DESC LIMIT 1;",
        ]).timeout(const Duration(seconds: 2));
        final line = (result.stdout as String).trim();
        final bar = line.indexOf('|');
        if (bar < 1) continue;
        return (
          total: int.tryParse(line.substring(0, bar)) ?? 0,
          target: line.substring(bar + 1),
        );
      } on Object {
        // No sqlite3: the ring turns without an end.
        return null;
      }
    }
    return null;
  }
}

/// Finds [partial] in the text of Firefox's `downloads.json`.
DownloadFacts? factsFromFirefox(String json, String partial) {
  final data = jsonDecode(json);
  if (data is! Map || data['list'] is! List) return null;
  for (final entry in data['list'] as List) {
    if (entry is! Map) continue;
    final target = entry['target'];
    final path = target is Map ? target['path'] : target;
    final part = target is Map ? target['partFilePath'] : null;
    if (path is! String) continue;
    if (part != partial && '$path.part' != partial) continue;
    final total = entry['totalBytes'];
    return (total: total is num ? total.toInt() : 0, target: path);
  }
  return null;
}
