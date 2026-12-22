import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../omnibox/omnibox_fzy.dart';

/// What the launcher learned: how often things are opened and the last emoji,
/// in `$XDG_STATE_HOME/denial/material-you-launcher.json`.
final class LauncherMemory {
  LauncherMemory(this.file);

  final File file;
  Timer? _soon;
  Future<void> _writing = Future.value();

  static const _most = 400;

  static File? defaultFile([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final state = env['XDG_STATE_HOME'];
    final home = env['HOME'];
    final root = state != null && state.startsWith('/')
        ? state
        : home != null && home.startsWith('/')
        ? '$home/.local/state'
        : null;
    return root == null
        ? null
        : File('$root/denial/material-you-launcher.json');
  }

  Future<({Map<String, FrecencyRecord> used, List<String> emoji})>
  read() async {
    try {
      final json = jsonDecode(await file.readAsString());
      if (json case {'used': final Map<String, Object?> used}) {
        return (
          used: {
            for (final MapEntry(:key, :value) in used.entries)
              if (value case [final num score, final int at])
                key: FrecencyRecord(
                  score: score.toDouble(),
                  lastUsed: DateTime.fromMillisecondsSinceEpoch(at),
                ),
          },
          emoji: [
            if (json['emoji'] case final List<Object?> emoji)
              ...emoji.whereType<String>().take(16),
          ],
        );
      }
    } on Object {
      // Nothing learned yet, or nothing readable: it starts over.
    }
    return (used: const <String, FrecencyRecord>{}, emoji: const <String>[]);
  }

  /// Writes a moment later, so a burst is one write.
  void save(Map<String, FrecencyRecord> used, List<String> emoji) {
    final latest = used.entries.toList()
      ..sort((a, b) => b.value.lastUsed.compareTo(a.value.lastUsed));
    final text = jsonEncode({
      'used': {
        for (final MapEntry(:key, :value) in latest.take(_most))
          key: [value.score, value.lastUsed.millisecondsSinceEpoch],
      },
      'emoji': emoji,
    });
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 400), () => _write(text));
  }

  void _write(String text) {
    _writing = _writing.then((_) async {
      try {
        await file.parent.create(recursive: true);
        final temp = File('${file.path}.$pid.tmp');
        await temp.writeAsString(text, flush: true);
        await temp.rename(file.path);
      } on FileSystemException {
        // It is only a convenience.
      }
    });
  }

  void dispose() => _soon?.cancel();
}
