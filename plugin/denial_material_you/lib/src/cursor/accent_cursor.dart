import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/environment.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/scheme.dart';
import '../preferences.dart';
import 'cursor_artwork.dart';
import 'cursor_render.dart';

export 'cursor_artwork.dart';
export 'cursor_render.dart';

/// What the cursor should look like right now, or null until Denial's
/// settings have loaded (before then the saved cursor choice is unknown).
final accentCursorSpecProvider = Provider<AccentCursorSpec?>((ref) {
  final ready =
      ref.watch(shellSettingsSyncStatusProvider).phase ==
      ShellSettingsSyncPhase.ready;
  if (!ready) return null;
  final seed = ref.watch(shellAccentProvider).color;
  final style = ref.watch(
    materialYouPreferencesProvider.select((p) => p.colorStyle),
  );
  final contrast = ref.watch(
    materialYouPreferencesProvider.select((p) => p.contrast),
  );
  final size = ref.watch(
    shellSettingsProvider.select((s) => s.appearance.cursorSize),
  );
  // The cursor size is logical: drawn at the densest display's scale it is
  // sharp there and only ever scaled down elsewhere.
  final scale = ref.watch(
    displayLayoutProvider.select(
      (layout) => (layout?.outputs ?? const <DisplayOutput>[])
          .map((output) => output.scale)
          .where((scale) => scale.isFinite && scale > 0)
          .fold(1.0, math.max),
    ),
  );
  final tones = MaterialYouTones.from(
    seed.toARGB32(),
    style: style,
    dark: true,
    contrast: contrast.level,
  );
  return AccentCursorSpec.fromPrimary(
    primary: tones.primary,
    pixels: (size * scale).ceil().clamp(16, 256),
  );
});

/// Keeps Denial's cursor in the scheme's colours. Watch it from a surface
/// that is always up; one instance serves the whole shell.
final materialYouCursorProvider = Provider<void>((ref) {
  final sync = _AccentCursorSync(ref);
  ref.onDispose(sync.dispose);
  ref.listen<AccentCursorSpec?>(
    accentCursorSpecProvider,
    (_, spec) => sync.request(spec),
    fireImmediately: true,
  );
  // A cursor picked in Settings decides whether the colours are followed.
  ref.listen<String>(
    shellSettingsProvider.select((s) => s.appearance.cursorThemeId),
    (_, _) => sync.request(ref.read(accentCursorSpecProvider)),
  );
});

bool _isAccentCursor(ShellCursorThemeData theme) =>
    theme.isImported &&
    theme.label == accentCursorLabel &&
    theme.author == accentCursorAuthor;

final class _AccentCursorSync {
  _AccentCursorSync(this.ref);

  final Ref ref;
  Timer? _debounce;
  Timer? _tidy;
  AccentCursorSpec? _pending;

  /// The settled colours on screen now, which the next change pours from.
  AccentCursorSpec? _shown;

  /// Drawn artwork for the current cursor size.
  AccentCursorKeys? _keys;
  var _running = false;
  var _again = false;
  var _disposed = false;

  /// Set once rsvg-convert is found missing; there is nothing to draw with.
  static var _noRenderer = false;

  void request(AccentCursorSpec? spec) {
    _pending = spec;
    _debounce?.cancel();
    if (spec == null || _disposed || _noRenderer) return;
    // Wallpaper changes and settings loads come in bursts; paint once.
    _debounce = Timer(const Duration(milliseconds: 150), _run);
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _tidy?.cancel();
  }

  Future<void> _run() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        final spec = _pending;
        if (spec != null && !_disposed) await _sync(spec);
      } while (_again && !_disposed);
    } on AccentCursorRendererMissing {
      _noRenderer = true;
      debugPrint(
        'Material You cursor: rsvg-convert is not installed; '
        'keeping the current cursor.',
      );
    } on Object catch (error) {
      debugPrint('Material You cursor: $error');
    } finally {
      _running = false;
    }
  }

  Future<void> _sync(AccentCursorSpec spec) async {
    final preferencesController = ref.read(
      materialYouPreferencesProvider.notifier,
    );
    await preferencesController.loaded;
    if (_disposed) return;
    var preferences = ref.read(materialYouPreferencesProvider);
    final current = ref.read(shellSettingsProvider).appearance.cursorThemeId;
    final catalog = ref.read(cursorThemeCatalogProvider.notifier);
    final themes = await ref.read(cursorThemeCatalogProvider.future);
    if (_disposed) return;
    bool ours(String id) =>
        themes.any((theme) => theme.id == id && _isAccentCursor(theme));

    final last = preferences.accentCursorThemeId;
    if (!preferences.accentCursor) {
      // Off until "Material You" is picked again in Settings.
      if (!ours(current)) return;
      preferences = preferences.copyWith(accentCursor: true);
      preferencesController.update(preferences);
    } else if (current != last && !ours(current)) {
      // The first run takes over only from Denial's default cursor or a
      // plain Bibata Modern, the same artwork uncoloured; after that, any
      // other cursor picked in Settings is the user's choice.
      final firstRun =
          last == null &&
          (current == ShellCursorThemes.bibataModernIce.id ||
              themes.any(
                (theme) =>
                    theme.id == current &&
                    theme.label.startsWith('Bibata Modern'),
              ));
      if (!firstRun) {
        preferencesController.update(preferences.copyWith(accentCursor: false));
        return;
      }
    }

    final paths = RuntimePaths(
      environment: ref.read(startupEnvironmentProvider).values,
    );
    final root = '${paths.dataHome}/denial/cursors';
    var keys = _keys;
    if (keys == null || keys.pixels != spec.pixels) {
      keys = _keys = await AccentCursorKeys.load(
        spec.pixels,
        cacheDirectory: '${paths.cacheHome}/denial-material-you/cursor',
        loadSvg: rootBundle.loadString,
        // Leave four CPUs free, as for every build here.
        concurrency: math.max(1, Platform.numberOfProcessors - 4),
      );
    }
    final still = AccentCursorPlan.still(spec);
    await writeAccentCursorTheme(still, keys: keys, root: root);
    if (_disposed) return;

    if (current == still.themeId) {
      _shown = spec;
      if (last != still.themeId) {
        preferencesController.update(
          preferences.copyWith(accentCursorThemeId: still.themeId),
        );
      }
      return;
    }

    // Pour from the colours on screen, unless this is the first cursor
    // since the shell started, the size changed, or animations are off.
    final from = _shown;
    final timeScale = ref.read(shellSettingsProvider).animations.durationScale;
    var expected = current;
    if (from != null &&
        from.pixels == spec.pixels &&
        from != spec &&
        timeScale > 0) {
      final pour = AccentCursorPlan.pour(from, spec, timeScale: timeScale);
      await writeAccentCursorTheme(pour, keys: keys, root: root);
      if (!await _select(pour.themeId, expected)) return;
      expected = pour.themeId;
      await Future<void>.delayed(pour.length);
      if (_disposed) return;
    }
    if (!await _select(still.themeId, expected)) return;
    _shown = spec;

    // Older colours, once the new cursor has had time to load.
    _tidy?.cancel();
    _tidy = Timer(const Duration(seconds: 5), () async {
      if (_disposed) return;
      final keep = ref.read(shellSettingsProvider).appearance.cursorThemeId;
      for (final theme in ref.read(availableShellCursorThemesProvider)) {
        if (_isAccentCursor(theme) &&
            theme.id != spec.themeId &&
            theme.id != keep) {
          await catalog.remove(theme).catchError((Object _) {});
        }
      }
    });
  }

  /// Shows the installed theme [themeId] if the cursor is still the
  /// [expected] one; false when a cursor picked in Settings since wins (its
  /// own change has already asked for another pass).
  Future<bool> _select(String themeId, String expected) async {
    if (_disposed) return false;
    final settings = ref.read(shellSettingsProvider.notifier);
    if (ref.read(shellSettingsProvider).appearance.cursorThemeId != expected) {
      return false;
    }
    await ref.read(cursorThemeCatalogProvider.notifier).refresh();
    if (_disposed) return false;
    if (!ref
        .read(availableShellCursorThemesProvider)
        .any((theme) => theme.id == themeId)) {
      throw StateError('Denial did not accept the cursor $themeId');
    }
    if (ref.read(shellSettingsProvider).appearance.cursorThemeId != expected) {
      return false;
    }
    // Remember the choice before making it, so the settings change it
    // causes is recognised as ours.
    final preferences = ref.read(materialYouPreferencesProvider);
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(preferences.copyWith(accentCursorThemeId: themeId));
    settings.setCursorThemeId(themeId);
    return true;
  }
}
