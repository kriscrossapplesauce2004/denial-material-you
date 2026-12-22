/// Pure-Dart data models and pluggable provider contracts for the Denial
/// Material You Omnibox.
///
/// Free of `dart:ui` / Flutter so the router, ranker, calculator, and tests run
/// in pure Dart and degrade cleanly whenever `dmy-daemon` is offline.
library;

/// Active Omnibox query mode, selected explicitly by prefix/action or inferred
/// in [OmniboxMode.unified].
enum OmniboxMode {
  unified,
  calculator,
  windows,
  clipboard,
  files,
  emoji,
  commands,

  /// A conversation with the assistant.
  assistant,
}

/// Result category used for grouping, icons, and keyboard actions.
enum OmniboxResultKind {
  topAnswer,
  window,
  application,

  /// One of an app's own shortcuts, such as New private window.
  shortcut,

  /// Something another plugin found.
  plugin,
  command,
  file,
  clipboard,
  emoji,

  /// Hands the query to the assistant.
  assistant,
  web,
}

/// Secondary action shown in the `Ctrl+Enter` glass action menu.
final class OmniboxSecondaryAction {
  const OmniboxSecondaryAction({
    required this.id,
    required this.label,
    this.shortcutHint,
    this.destructive = false,
  });

  final String id;
  final String label;
  final String? shortcutHint;
  final bool destructive;
}

/// Deterministic calculation, unit, colour, or timezone answer rendered in the
/// Top Answer Card directly below the search bar.
final class OmniboxCalcAnswer {
  const OmniboxCalcAnswer({
    required this.expression,
    required this.value,
    required this.category,
    this.subtitle,
    this.argbColor,
    this.rgbLabel,
    this.oklchLabel,
    this.nearestM3Token,
  });

  final String expression;
  final String value;
  final String category;
  final String? subtitle;

  /// Non-null when the query parsed as a colour (`#RRGGBB`, `0xffRRGGBB`, etc).
  final int? argbColor;
  final String? rgbLabel;
  final String? oklchLabel;
  final String? nearestM3Token;
}

/// Open desktop window record for the Window Switcher (`w ` / `Tab`) and
/// unified prefixless search.
final class OmniboxWindowItem {
  const OmniboxWindowItem({
    required this.windowId,
    required this.appId,
    required this.title,
    this.appName = '',
    this.workspaceId = 1,
    this.focused = false,
    this.minimized = false,
  });

  final int windowId;
  final String appId;
  final String title;

  /// What people call the app; empty when it isn't in the catalog.
  final String appName;
  final int workspaceId;
  final bool focused;
  final bool minimized;
}

/// Application catalog entry for the Omnibox router.
final class OmniboxAppItem {
  const OmniboxAppItem({
    required this.id,
    required this.name,
    this.searchableText = '',
    this.desktopFilePath,
    this.running = false,
    this.focused = false,
    this.pinned = false,
    this.shortcuts = const [],
  });

  final String id;
  final String name;
  final String searchableText;
  final String? desktopFilePath;
  final bool running;
  final bool focused;
  final bool pinned;

  /// The app's own shortcuts.
  final List<({String id, String name})> shortcuts;
}

/// Type of clipboard entry stored in the Clipboard & Snippet Vault.
enum OmniboxClipKind { text, code, url, color, image }

/// Clipboard item from `dmy-daemon` or local in-memory fallback.
final class OmniboxClipItem {
  const OmniboxClipItem({
    required this.id,
    required this.kind,
    required this.content,
    required this.createdAt,
    this.preview,
    this.sourceApp,
    this.mimeType = 'text/plain',
    this.pinned = false,
    this.imagePath,
    this.imageWidth,
    this.imageHeight,
    this.ocrText,
    this.argbColor,
    this.isSecret = false,
  });

  final String id;
  final OmniboxClipKind kind;
  final String content;
  final DateTime createdAt;
  final String? preview;
  final String? sourceApp;
  final String mimeType;
  final bool pinned;
  final String? imagePath;
  final int? imageWidth;
  final int? imageHeight;
  final String? ocrText;
  final int? argbColor;
  final bool isSecret;

  OmniboxClipItem copyWith({bool? pinned}) => OmniboxClipItem(
    id: id,
    kind: kind,
    content: content,
    createdAt: createdAt,
    preview: preview,
    sourceApp: sourceApp,
    mimeType: mimeType,
    pinned: pinned ?? this.pinned,
    imagePath: imagePath,
    imageWidth: imageWidth,
    imageHeight: imageHeight,
    ocrText: ocrText,
    argbColor: argbColor,
    isSecret: isSecret,
  );
}

/// Indexed file or directory entry from `dmy-daemon` (`files.rs`) or local
/// fallback.
final class OmniboxFileItem {
  const OmniboxFileItem({
    required this.path,
    required this.name,
    this.isDirectory = false,
    this.sizeBytes = 0,
    this.modifiedAt,
  });

  final String path;
  final String name;
  final bool isDirectory;
  final int sizeBytes;
  final DateTime? modifiedAt;

  /// Breadcrumb directory path excluding the file name.
  String get parentPath {
    final idx = path.lastIndexOf('/');
    if (idx <= 0) return '/';
    return path.substring(0, idx);
  }

  /// Lowercase file extension without leading dot, or empty string.
  String get extension {
    if (isDirectory) return '';
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  /// RFC 8089 file URI for clipboard copy & drag-and-drop.
  String get fileUri => Uri.file(path).toString();
}

/// Category of glyph in the Emoji, Symbols, NerdFont & LaTeX picker.
enum OmniboxEmojiCategory { emoji, symbol, nerdfont, latex }

/// Single glyph entry for the `:` / `Super+.` picker.
final class OmniboxEmojiItem {
  const OmniboxEmojiItem({
    required this.glyph,
    required this.name,
    required this.keywords,
    required this.category,
    this.supportsSkinTone = false,
    this.shortcode,
  });

  final String glyph;
  final String name;
  final List<String> keywords;
  final OmniboxEmojiCategory category;
  final bool supportsSkinTone;
  final String? shortcode;
}

/// Executable system, audio, Bluetooth, tiling, capture, or `dmyctl` command.
final class OmniboxCommandItem {
  const OmniboxCommandItem({
    required this.id,
    required this.title,
    required this.subtitle,
    this.category = 'System',
    this.keywords = const <String>[],
    this.shortcutHint,
  });

  final String id;
  final String title;
  final String subtitle;
  final String category;
  final List<String> keywords;
  final String? shortcutHint;
}

/// Ranked Omnibox result produced by [OmniboxRouter.query].
final class OmniboxResult {
  const OmniboxResult({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.score,
    this.badge,
    this.calcAnswer,
    this.window,
    this.app,
    this.clip,
    this.file,
    this.emoji,
    this.command,
    this.shortcutId,
    this.secondaryActions = const <OmniboxSecondaryAction>[],
  });

  final String id;
  final OmniboxResultKind kind;
  final String title;
  final String subtitle;
  final double score;
  final String? badge;
  final OmniboxCalcAnswer? calcAnswer;
  final OmniboxWindowItem? window;
  final OmniboxAppItem? app;
  final OmniboxClipItem? clip;
  final OmniboxFileItem? file;
  final OmniboxEmojiItem? emoji;
  final OmniboxCommandItem? command;

  /// The shortcut of [app] this runs.
  final String? shortcutId;
  final List<OmniboxSecondaryAction> secondaryActions;
}

/// Complete response from one [OmniboxRouter.query] call.
final class OmniboxQueryResponse {
  const OmniboxQueryResponse({
    required this.rawQuery,
    required this.strippedQuery,
    required this.mode,
    required this.results,
    this.topAnswer,
    this.elapsedMicros = 0,
  });

  final String rawQuery;
  final String strippedQuery;
  final OmniboxMode mode;
  final List<OmniboxResult> results;
  final OmniboxCalcAnswer? topAnswer;
  final int elapsedMicros;
}

/// Password-manager applications and Wayland MIME hints whose clipboard items
/// must NEVER be recorded or surfaced in the Clipboard Vault.
const Set<String> kClipboardExcludedApps = <String>{
  '1password',
  'bitwarden',
  'keepassxc',
  'keepass',
  'org.keepassxc.keepassxc',
  'com.bitwarden.desktop',
  'pass',
  'gopass',
  'enpass',
  'dashlane',
  'protonpass',
};

const Set<String> kClipboardSecretMimeHints = <String>{
  'x-kde-passwordmanagerhint',
  'application/x-kde-passwordmanagerhint',
  'x-gnome-password-manager-hint',
};

/// Returns `true` if a clipboard entry originates from a password manager or
/// carries a secret hint and must be excluded from the Clipboard Vault.
bool isSecretClipboardEntry({
  String? sourceApp,
  String? mimeType,
  bool isSecret = false,
}) {
  if (isSecret) return true;
  if (mimeType != null && mimeType.isNotEmpty) {
    final lowerMime = mimeType.toLowerCase();
    for (final hint in kClipboardSecretMimeHints) {
      if (lowerMime.contains(hint)) return true;
    }
  }
  if (sourceApp != null && sourceApp.isNotEmpty) {
    final lowerApp = sourceApp.toLowerCase().trim();
    for (final excluded in kClipboardExcludedApps) {
      if (lowerApp == excluded || lowerApp.contains(excluded)) return true;
    }
  }
  return false;
}

/// Optional async/sync bridge to `dmy-daemon` once `lib/src/ipc/` lands.
/// When absent (offline mode), the Omnibox operates 100% cleanly on its
/// built-in pure-Dart evaluator, local file/clip lists, and stock SDK services.
abstract interface class OmniboxDaemonBridge {
  bool get connected;
  OmniboxCalcAnswer? evaluateCalcSync(String expression);
  void pasteClip(String clipId);
  void pinClip(String clipId, {required bool pinned});
  void deleteClip(String clipId);
  void wipeClipboard();
  void openFile(String path);
  void revealFile(String path);
  void runDaemonCommand(String commandId);
}
