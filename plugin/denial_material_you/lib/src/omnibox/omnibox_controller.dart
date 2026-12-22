/// Persistent Omnibox session state & Riverpod provider.
///
/// Owns [TextEditingController], active [OmniboxMode], selection index,
/// clipboard vault (local fallback + optional daemon bridge), emoji recents
/// and skin-tone memory so toggling between `560x640` popup and `1040px`
/// full-screen NEVER unmounts the controller or loses query/selection state.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../launcher/launcher_files.dart';
import '../launcher/launcher_memory.dart';
import 'omnibox_models.dart';
import 'omnibox_router.dart';

/// Pure-data snapshot of the Omnibox session that survives popup <-> full-screen
/// morphs without resetting query, selection, or mode.
class OmniboxSessionState {
  OmniboxSessionState({
    this.query = '',
    this.forcedMode,
    this.selectedIndex = 0,
    this.keyboardNavActive = false,
    this.secondaryMenuOpen = false,
    this.fullScreen = false,
    this.skinToneIndex = 0,
    List<String>? recentEmojis,
    List<OmniboxClipItem>? clips,
  }) : recentEmojis = List<String>.of(recentEmojis ?? const <String>[]),
       clips = List<OmniboxClipItem>.of(clips ?? const <OmniboxClipItem>[]);

  String query;
  OmniboxMode? forcedMode;
  int selectedIndex;
  bool keyboardNavActive;
  bool secondaryMenuOpen;
  bool fullScreen;
  int skinToneIndex;
  final List<String> recentEmojis;
  final List<OmniboxClipItem> clips;

  /// Morphs between popup and full-screen while preserving query, mode, and
  /// keyboard selection verbatim.
  void setFullScreen(bool value) {
    fullScreen = value;
  }

  void openMode(OmniboxMode mode) {
    forcedMode = mode == OmniboxMode.unified ? null : mode;
    query = '';
    selectedIndex = 0;
    keyboardNavActive = false;
    secondaryMenuOpen = false;
  }

  void resetForClose() {
    forcedMode = null;
    query = '';
    selectedIndex = 0;
    keyboardNavActive = false;
    secondaryMenuOpen = false;
  }

  void recordEmojiUse(String glyph) {
    recentEmojis.remove(glyph);
    recentEmojis.insert(0, glyph);
    if (recentEmojis.length > 16) {
      recentEmojis.removeRange(16, recentEmojis.length);
    }
  }

  /// Adds a clipboard item if it is not from an excluded password manager.
  bool addClip(OmniboxClipItem clip, {int maxItems = 500}) {
    if (isSecretClipboardEntry(
      sourceApp: clip.sourceApp,
      mimeType: clip.mimeType,
      isSecret: clip.isSecret,
    )) {
      return false;
    }
    clips.removeWhere((c) => c.id == clip.id || c.content == clip.content);
    clips.insert(0, clip);
    if (clips.length > maxItems) {
      // Preserve pinned items when trimming.
      for (var i = clips.length - 1; i >= 0 && clips.length > maxItems; i--) {
        if (!clips[i].pinned) clips.removeAt(i);
      }
    }
    return true;
  }

  void togglePinClip(String clipId) {
    final idx = clips.indexWhere((c) => c.id == clipId);
    if (idx < 0) return;
    clips[idx] = clips[idx].copyWith(pinned: !clips[idx].pinned);
  }

  void deleteClip(String clipId) {
    clips.removeWhere((c) => c.id == clipId);
  }

  void wipeUnpinnedClips() {
    clips.removeWhere((c) => !c.pinned);
  }
}

/// Global mode trigger invoked by `ShellAction`s (`clipboard`, `emoji`,
/// `windowSwitcher`) before opening the host launcher.
OmniboxMode? pendingOmniboxMode;

/// Controller attached to the launcher host, holding one long-lived
/// [TextEditingController] across popup <-> full-screen transitions.
class OmniboxSessionController extends ChangeNotifier {
  OmniboxSessionController({OmniboxRouter? router})
    : router = router ?? OmniboxRouter(),
      state = OmniboxSessionState() {
    textController.addListener(_onTextChanged);
  }

  final OmniboxRouter router;
  final OmniboxSessionState state;
  final TextEditingController textController = TextEditingController();

  void _onTextChanged() {
    if (textController.text == state.query) return;
    state.query = textController.text;
    state.selectedIndex = 0;
    state.keyboardNavActive = false;
    state.secondaryMenuOpen = false;
    notifyListeners();
  }

  void setQuery(String value) {
    if (textController.text == value) return;
    textController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void openMode(OmniboxMode mode) {
    state.openMode(mode);
    if (textController.text.isNotEmpty) {
      textController.clear();
    }
    notifyListeners();
  }

  void clearMode() {
    if (state.forcedMode == null) return;
    state.forcedMode = null;
    state.selectedIndex = 0;
    state.secondaryMenuOpen = false;
    notifyListeners();
  }

  void setFullScreen(bool value) {
    if (state.fullScreen == value) return;
    state.setFullScreen(value);
    notifyListeners();
  }

  void setSelectedIndex(int index, {bool keyboardNav = true}) {
    if (state.selectedIndex == index &&
        state.keyboardNavActive == keyboardNav) {
      return;
    }
    state.selectedIndex = index;
    state.keyboardNavActive = keyboardNav;
    state.secondaryMenuOpen = false;
    notifyListeners();
  }

  void toggleSecondaryMenu() {
    state.secondaryMenuOpen = !state.secondaryMenuOpen;
    notifyListeners();
  }

  void closeSecondaryMenu() {
    if (!state.secondaryMenuOpen) return;
    state.secondaryMenuOpen = false;
    notifyListeners();
  }

  void setSkinTone(int index) {
    final clamped = index.clamp(0, 5);
    if (state.skinToneIndex == clamped) return;
    state.skinToneIndex = clamped;
    notifyListeners();
  }

  void recordEmojiUse(String glyph) {
    state.recordEmojiUse(glyph);
    router.frecency.recordUse('emoji:$glyph');
    notifyListeners();
  }

  void addClip(OmniboxClipItem clip) {
    if (state.addClip(clip)) notifyListeners();
  }

  void togglePinClip(String clipId) {
    state.togglePinClip(clipId);
    router.daemonBridge?.pinClip(
      clipId,
      pinned: state.clips.any((c) => c.id == clipId && c.pinned),
    );
    notifyListeners();
  }

  void deleteClip(String clipId) {
    state.deleteClip(clipId);
    router.daemonBridge?.deleteClip(clipId);
    notifyListeners();
  }

  void wipeClips() {
    state.wipeUnpinnedClips();
    router.daemonBridge?.wipeClipboard();
    notifyListeners();
  }

  void reset() {
    state.resetForClose();
    if (textController.text.isNotEmpty) {
      textController.clear();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    textController.removeListener(_onTextChanged);
    textController.dispose();
    super.dispose();
  }
}

final launcherMemoryProvider = Provider<LauncherMemory?>((ref) {
  final file = LauncherMemory.defaultFile();
  return file == null ? null : LauncherMemory(file);
});

/// The home folder's file names, for search.
final launcherFilesProvider = Provider<LauncherFiles>(
  (ref) => LauncherFiles(root: Platform.environment['HOME']),
);

/// Shared Omnibox session provider surviving popup <-> full-screen morphs.
final omniboxSessionProvider = Provider<OmniboxSessionController>((ref) {
  final controller = OmniboxSessionController();
  final memory = ref.watch(launcherMemoryProvider);
  if (memory != null) {
    void save() => memory.save(
      controller.router.frecency.snapshot(),
      controller.state.recentEmojis,
    );
    unawaited(
      memory.read().then((known) {
        if (!ref.mounted) return;
        controller.router.frecency.restore(known.used);
        if (controller.state.recentEmojis.isEmpty) {
          controller.state.recentEmojis.addAll(known.emoji);
        }
        controller.router.frecency.onChanged = save;
      }),
    );
    ref.onDispose(memory.dispose);
  }
  ref.onDispose(controller.dispose);
  return controller;
});
