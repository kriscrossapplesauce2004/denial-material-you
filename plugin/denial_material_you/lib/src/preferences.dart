import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences_model.dart';

export 'preferences_model.dart';

/// `$XDG_CONFIG_HOME/denial/plugins/denial_material_you.json`, next to the
/// other plugins' files. Writes are atomic and keep unknown keys; a file that
/// cannot be read is left alone rather than replaced.
final class MaterialYouPreferencesStore {
  MaterialYouPreferencesStore(this.file);

  final File file;
  int _sequence = 0;

  static File? defaultFile() {
    final env = Platform.environment;
    final configured = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    final root = configured != null && configured.startsWith('/')
        ? configured
        : home != null && home.startsWith('/')
        ? '$home/.config'
        : null;
    return root == null
        ? null
        : File('$root/denial/plugins/denial_material_you.json');
  }

  Future<Map<String, Object?>?> _readJson() async {
    try {
      final value = jsonDecode(await file.readAsString());
      return value is Map<String, Object?> ? value : null;
    } on FileSystemException catch (error) {
      // A missing file is a fresh start; anything else is not ours to fix.
      return error.osError?.errorCode == 2 ? <String, Object?>{} : null;
    } on FormatException {
      return null;
    }
  }

  Future<MaterialYouPreferences> read() async =>
      MaterialYouPreferences.fromJson(await _readJson() ?? const {});

  Future<void> write(MaterialYouPreferences preferences) async {
    final existing = await _readJson();
    if (existing == null) return;
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.$pid.${_sequence++}.tmp');
    try {
      await temp.writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(preferences.mergeInto(existing))}\n',
        flush: true,
      );
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}

/// One shared copy for every output's bar and the launcher.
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
  /// nothing to load. Code that writes on its own, not on a user's tap,
  /// waits for this so it never acts on the defaults.
  Future<void> get loaded => _loaded.future;

  @override
  MaterialYouPreferences build() {
    final loaded = _loaded = Completer<void>();
    final file = MaterialYouPreferencesStore.defaultFile();
    if (file != null) {
      final store = _store = MaterialYouPreferencesStore(file);
      unawaited(
        store
            .read()
            .then((value) {
              // A choice made while the file loaded wins over the file.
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

  void update(MaterialYouPreferences next) {
    if (next == state) return;
    _edited = true;
    state = next;
    final store = _store;
    if (store != null) unawaited(store.write(next).catchError((Object _) {}));
  }
}
