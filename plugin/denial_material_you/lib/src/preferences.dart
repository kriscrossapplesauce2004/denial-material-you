import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences_model.dart';

export 'preferences_model.dart';

/// Persists plugin preferences to `$XDG_CONFIG_HOME/denial/material-you.toml`
/// (migrating any legacy `$XDG_CONFIG_HOME/denial/plugins/denial_material_you.json`
/// on first read). Also supports direct `.json` files when constructed with a
/// JSON path in tests. All writes are atomic via temporary rename.
final class MaterialYouPreferencesStore {
  MaterialYouPreferencesStore(this.file, {this.legacyJsonFile});

  final File file;
  final File? legacyJsonFile;
  int _sequence = 0;
  Future<void> _pending = Future.value();

  bool get _isToml => file.path.toLowerCase().endsWith('.toml');

  static String? _configRoot() {
    final env = Platform.environment;
    final configured = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    if (configured != null && configured.startsWith('/')) return configured;
    if (home != null && home.startsWith('/')) return '$home/.config';
    return null;
  }

  /// Canonical declarative TOML configuration path (`material-you.toml`).
  static File? defaultTomlFile() {
    final root = _configRoot();
    return root == null ? null : File('$root/denial/material-you.toml');
  }

  /// Legacy JSON path preserved for automatic one-time migration.
  static File? defaultFile() {
    final root = _configRoot();
    return root == null
        ? null
        : File('$root/denial/plugins/denial_material_you.json');
  }

  Future<Map<String, Object?>?> _readJsonFile(File target) async {
    try {
      final value = jsonDecode(await target.readAsString());
      return value is Map<String, Object?> ? value : null;
    } on FileSystemException catch (error) {
      return error.osError?.errorCode == 2 ? <String, Object?>{} : null;
    } on FormatException {
      return null;
    }
  }

  Future<MaterialYouPreferences> read() async {
    if (_isToml) {
      try {
        if (await file.exists()) {
          return MaterialYouPreferences.fromToml(await file.readAsString());
        }
      } on FileSystemException {
        return const MaterialYouPreferences();
      }
      final legacy = legacyJsonFile;
      if (legacy != null && await legacy.exists()) {
        final migrated = MaterialYouPreferences.fromJson(
          await _readJsonFile(legacy) ?? const {},
        );
        unawaited(write(migrated).catchError((Object _) {}));
        return migrated;
      }
      return const MaterialYouPreferences();
    }
    return MaterialYouPreferences.fromJson(
      await _readJsonFile(file) ?? const {},
    );
  }

  // Preserve edit order when tile moves and Undo happen faster than fsync.
  Future<void> write(MaterialYouPreferences preferences) {
    final task = _pending.then((_) => _write(preferences));
    _pending = task.catchError((Object _) {});
    return task;
  }

  Future<void> _write(MaterialYouPreferences preferences) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.$pid.${_sequence++}.tmp');
    try {
      if (_isToml) {
        await temp.writeAsString(preferences.toToml(), flush: true);
      } else {
        final existing = await _readJsonFile(file);
        if (existing == null) return;
        await temp.writeAsString(
          '${const JsonEncoder.withIndent('  ').convert(preferences.mergeInto(existing))}\n',
          flush: true,
        );
      }
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}

/// Optional callback hook wired by the daemon IPC layer once connected so
/// preference changes broadcast to `dmy-daemon` over Unix socket.
final preferencesSyncHookProvider =
    Provider<void Function(MaterialYouPreferences)?>((_) => null);

/// One shared copy for every output's bar, panels, overlays, and launcher.
final materialYouPreferencesProvider =
    NotifierProvider<MaterialYouPreferencesController, MaterialYouPreferences>(
      MaterialYouPreferencesController.new,
    );

class MaterialYouPreferencesController
    extends Notifier<MaterialYouPreferences> {
  MaterialYouPreferencesStore? _store;
  var _edited = false;
  var _loaded = Completer<void>();

  /// Completes once the saved preferences are in [state], or when there is
  /// nothing to load.
  Future<void> get loaded => _loaded.future;

  @override
  MaterialYouPreferences build() {
    final loaded = _loaded = Completer<void>();
    final tomlFile = MaterialYouPreferencesStore.defaultTomlFile();
    final legacyFile = MaterialYouPreferencesStore.defaultFile();
    if (tomlFile != null) {
      final store = _store = MaterialYouPreferencesStore(
        tomlFile,
        legacyJsonFile: legacyFile,
      );
      unawaited(
        store
            .read()
            .then((value) {
              if (!_edited && ref.mounted) state = value;
            })
            .catchError((Object _) {})
            .whenComplete(loaded.complete),
      );
    } else {
      loaded.complete();
    }
    return const MaterialYouPreferences();
  }

  /// Applies an external hot-reload update (e.g. from `dmy-daemon` `inotify`)
  /// without echoing a redundant file write.
  void applyExternal(MaterialYouPreferences next) {
    if (next == state) return;
    _edited = true;
    state = next;
  }

  void update(MaterialYouPreferences next) {
    if (next == state) return;
    _edited = true;
    state = next;
    final store = _store;
    if (store != null) unawaited(store.write(next).catchError((Object _) {}));
    ref.read(preferencesSyncHookProvider)?.call(next);
  }
}
