import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/models.dart'
    show ClipboardHistoryContentKind, ClipboardHistoryEntry;
import 'package:denial_flutter_sdk/state.dart' show clipboardHistoryProvider;
import 'package:denial_flutter_sdk/system_services.dart'
    show clipboardHistoryServiceProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart';

import '../ai/ai_assistant.dart';
import '../ai/ai_desktop.dart' show readTextFile, readableFileTypes;
import '../ai/ai_client.dart' show AiException;
import '../ai/ai_view.dart';
import '../apps/app_menu.dart';
import '../color/theme.dart' show MaterialYouScope;
import '../desktop/desktop_items.dart';
import '../omnibox/omnibox_controller.dart';
import '../omnibox/omnibox_models.dart';
import '../omnibox/omnibox_router.dart' show parseOmniboxPrefix;
import '../omnibox/omnibox_views.dart';
import '../preferences.dart';
import '../widgets/app_icon_disc.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'launcher_math.dart';

/// Filters and ranks [apps] by whitespace-split words in [query].
List<LauncherApplication> searchApplications(
  List<LauncherApplication> apps,
  String query,
) => searchLauncherEntries(
  apps,
  query,
  nameOf: (a) => a.name,
  searchableTextOf: (a) => a.searchableText,
);

/// Host data & callbacks needed by [LauncherBody], decoupled from protocol
/// internals so tests can mount it cleanly.
class LauncherData {
  const LauncherData({
    required this.applications,
    required this.recentIds,
    required this.buildIcon,
    required this.onLaunch,
    required this.strings,
    required this.linkCursor,
    required this.textCursor,
    this.runningAppIds = const <String>{},
    this.focusedAppIds = const <String>{},
    this.themedIcons = false,
    this.omniboxWindows = const <OmniboxWindowItem>[],
    this.now,
    this.onFocusWindow,
    this.onCloseWindow,
    this.onSnapWindow,
    this.onExecuteCommand,
    this.onSearchWeb,
    this.shortcuts = const {},
    this.onShortcut,
    this.onOpenFile,
    this.onShowFile,
    this.search,
  });

  factory LauncherData.of(
    LauncherContext c, {
    Set<String> runningAppIds = const <String>{},
    Set<String> focusedAppIds = const <String>{},
    bool themedIcons = false,
    List<OmniboxWindowItem> omniboxWindows = const <OmniboxWindowItem>[],
    DateTime? now,
    ValueChanged<int>? onFocusWindow,
    ValueChanged<int>? onCloseWindow,
    void Function(int windowId, bool rightHalf)? onSnapWindow,
    ValueChanged<String>? onExecuteCommand,
    ValueChanged<String>? onSearchWeb,
    Map<String, List<({String id, String name})>> shortcuts = const {},
    void Function(String appId, String shortcutId)? onShortcut,
    ValueChanged<String>? onOpenFile,
    ValueChanged<String>? onShowFile,
  }) => LauncherData(
    applications: c.applications,
    recentIds: c.recentApplicationIds,
    buildIcon: c.buildIcon,
    onLaunch: c.onLaunch,
    strings: c.strings,
    linkCursor: c.linkCursor,
    textCursor: c.textCursor,
    runningAppIds: runningAppIds,
    focusedAppIds: focusedAppIds,
    themedIcons: themedIcons,
    omniboxWindows: omniboxWindows,
    now: now,
    onFocusWindow: onFocusWindow,
    onCloseWindow: onCloseWindow,
    onSnapWindow: onSnapWindow,
    onExecuteCommand: onExecuteCommand,
    onSearchWeb: onSearchWeb,
    shortcuts: shortcuts,
    onShortcut: onShortcut,
    onOpenFile: onOpenFile,
    onShowFile: onShowFile,
    search: c.search,
  );

  final List<LauncherApplication> applications;
  final List<String> recentIds;
  final Widget Function(BuildContext, String) buildIcon;
  final ValueChanged<String> onLaunch;
  final LauncherStrings strings;
  final MouseCursor linkCursor;
  final MouseCursor textCursor;
  final Set<String> runningAppIds;
  final Set<String> focusedAppIds;
  final bool themedIcons;
  final List<OmniboxWindowItem> omniboxWindows;
  final DateTime? now;
  final ValueChanged<int>? onFocusWindow;
  final ValueChanged<int>? onCloseWindow;
  final void Function(int windowId, bool rightHalf)? onSnapWindow;
  final ValueChanged<String>? onExecuteCommand;

  /// Opens a web search in the default browser.
  final ValueChanged<String>? onSearchWeb;

  /// Each app's own shortcuts, by launch ID.
  final Map<String, List<({String id, String name})>> shortcuts;
  final void Function(String appId, String shortcutId)? onShortcut;
  final ValueChanged<String>? onOpenFile;
  final ValueChanged<String>? onShowFile;

  /// What other plugins find. An answer's ID goes to [onLaunch] and
  /// [buildIcon] until the next search.
  final Future<List<LauncherApplication>> Function(String query)? search;

  bool isRunning(String appId) => isAppRunning(runningAppIds, appId);
  bool isFocused(String appId) => isAppRunning(focusedAppIds, appId);
}

/// The launcher sheet: search pill on top, every app below in six columns.
/// Typing turns the grid into Omnibox results.
class LauncherBody extends ConsumerStatefulWidget {
  const LauncherBody({
    required this.data,
    required this.searchFocusNode,
    required this.onDismissed,
    super.key,
  });

  final LauncherData data;
  final FocusNode searchFocusNode;
  final VoidCallback onDismissed;
  @override
  ConsumerState<LauncherBody> createState() => LauncherBodyState();
}

class LauncherBodyState extends ConsumerState<LauncherBody> {
  final _fieldKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  bool _snapToggleRight = false;

  /// Which of the apps, the results and the modes is up. The first one comes
  /// with the sheet; each after it fades in.
  Object? _view;
  var _views = 0;

  /// What other plugins found, and for what.
  ({String query, List<LauncherApplication> results}) _found = (
    query: '',
    results: const [],
  );
  String _asked = '';

  /// The results on screen, for the arrow keys.
  List<OmniboxResult> _listed = const [];

  // Kept: `ref` can't be read any more in dispose.
  late final OmniboxSessionController _session = ref.read(
    omniboxSessionProvider,
  );

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
    unawaited(_readFiles());
  }

  Future<void> _readFiles() async {
    await ref.read(launcherFilesProvider).refresh(_session.router);
    if (mounted) setState(() {});
  }

  /// Asks the other plugins. They get to answer once per change.
  Future<void> _askPlugins() async {
    final search = widget.data.search;
    final query = _session.state.forcedMode == null
        ? parseOmniboxPrefix(_session.textController.text)
        : null;
    final text = query?.mode == OmniboxMode.unified ? query!.query : '';
    if (search == null || text == _asked) return;
    _asked = text;
    final results = await search(text);
    if (!mounted || _asked != text) return;
    setState(() => _found = (query: text, results: results));
  }

  void _onSessionChanged() {
    if (!mounted) return;
    unawaited(_askPlugins());
    setState(() {});
    if (_session.state.keyboardNavActive) {
      // After the build: the list may have changed with the selection.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealSelectedRow();
      });
    }
  }

  /// Scrolls just enough to show what the arrow keys are on.
  void _revealSelectedRow() {
    if (!_scrollController.hasClients) return;
    final double top;
    final double bottom;
    final selected = _session.state.selectedIndex;
    if (_session.textController.text.trim().isEmpty &&
        _session.state.forcedMode == null) {
      const height = LauncherSheetMetrics.rowHeight;
      top = selected ~/ LauncherSheetMetrics.columns * height;
      bottom = top + height;
    } else {
      final answers = _listed
          .takeWhile((r) => r.kind == OmniboxResultKind.topAnswer)
          .length;
      final index = selected - answers;
      if (index < 0 || index >= _listed.length - answers) return;
      (:top, :bottom) = OmniboxResultList.extentOf(
        _listed.sublist(answers),
        index,
      );
    }
    final position = _scrollController.position;
    final offset = position.pixels
        .clamp(math.min(bottom - position.viewportDimension, top), top)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (offset != position.pixels) _scrollController.jumpTo(offset.toDouble());
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _scrollController.dispose();
    super.dispose();
  }

  /// Clears active query/mode when the launcher re-opens fresh.
  void reset() {
    _session.reset();
    unawaited(_readFiles());
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _togglePin(String id) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final next = togglePinnedAppIds(prefs.pinnedApps, id);
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(prefs.copyWith(pinnedApps: next));
  }

  void _launchApp(String id) {
    _session.router.frecency.recordUse('app:$id');
    widget.data.onLaunch(id);
  }

  void _runShortcut(OmniboxResult result) {
    final app = result.app;
    final shortcut = result.shortcutId;
    if (app == null || shortcut == null) return;
    _session.router.frecency.recordUse('app:${app.id}');
    widget.data.onShortcut?.call(app.id, shortcut);
  }

  void _openFile(OmniboxFileItem file) {
    _session.router.frecency.recordUse('file:${file.path}');
    widget.data.onOpenFile?.call(file.path);
  }

  /// Puts an old clipboard entry on the clipboard again.
  void _useClip(OmniboxClipItem clip) {
    final id = int.tryParse(clip.id);
    if (id == null) return;
    unawaited(ref.read(clipboardHistoryProvider.notifier).activate(id));
    widget.onDismissed();
  }

  void _pinClip(OmniboxClipItem clip) {
    final id = int.tryParse(clip.id);
    if (id == null) return;
    unawaited(
      ref
          .read(clipboardHistoryProvider.notifier)
          .setPinned(id, pinned: !clip.pinned),
    );
  }

  void _deleteClip(OmniboxClipItem clip) {
    final id = int.tryParse(clip.id);
    if (id == null) return;
    unawaited(ref.read(clipboardHistoryProvider.notifier).delete(id));
  }

  void _clearClips() =>
      unawaited(ref.read(clipboardHistoryProvider.notifier).clear());

  void _copyFile(OmniboxFileItem file) => unawaited(
    ref.read(desktopItemsProvider.notifier).copy([
      DesktopFile(file.path, directory: file.isDirectory),
    ]),
  );

  void _copyToClipboard(String text) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
  }

  /// What is typed, without the prefix that picks the assistant.
  String get _question => parseOmniboxPrefix(
    _session.textController.text,
    forcedMode: _session.state.forcedMode,
  ).query.trim();

  /// Asks the assistant and shows the conversation. Questions typed while it
  /// answers stay in the field.
  void _ask(String question, {String? content, String? about}) {
    if (ref.read(aiAssistantProvider).busy) {
      if (_session.state.forcedMode != OmniboxMode.assistant) {
        _session.openMode(OmniboxMode.assistant);
      }
      return;
    }
    _session.openMode(OmniboxMode.assistant);
    if (question.trim().isEmpty) return;
    unawaited(
      ref
          .read(aiAssistantProvider.notifier)
          .ask(question, content: content, about: about),
    );
    widget.searchFocusNode.requestFocus();
  }

  Future<void> _askAboutClip(OmniboxClipItem clip, String request) async {
    var text = clip.content;
    // The list has only the start of a long one.
    final entry = ref
        .read(clipboardHistoryProvider)
        .entries
        .where((e) => '${e.id}' == clip.id)
        .firstOrNull;
    final type = entry?.mimeTypes
        .where((t) => t.startsWith('text/plain') || t == 'UTF8_STRING')
        .firstOrNull;
    if (entry != null && type != null) {
      try {
        final data = await ref
            .read(clipboardHistoryServiceProvider)
            .readData(entry.id, type)
            .timeout(const Duration(seconds: 3));
        text = utf8.decode(data.bytes, allowMalformed: true);
      } on Object {
        // The start has to do.
      }
    }
    if (mounted) _ask(request, content: text, about: 'Copied text');
  }

  Future<void> _summarizeFile(OmniboxFileItem file) async {
    try {
      final text = await readTextFile(file.path);
      if (mounted) {
        _ask('Summarize this file.', content: text, about: file.name);
      }
    } on AiException catch (error) {
      if (!mounted) return;
      _ask('');
      ref.read(aiAssistantProvider.notifier).report(error.message);
    }
  }

  void _activateResult(OmniboxResult result) {
    switch (result.kind) {
      case OmniboxResultKind.topAnswer:
        final val = result.calcAnswer?.value ?? result.title;
        _copyToClipboard(val);
        widget.onDismissed();
      case OmniboxResultKind.window:
        final w = result.window;
        if (w != null) {
          _session.router.frecency.recordUse('win:${w.appId}');
          widget.data.onFocusWindow?.call(w.windowId);
        }
      case OmniboxResultKind.application:
        final app = result.app;
        if (app != null) {
          _launchApp(app.id);
        }
      case OmniboxResultKind.shortcut:
        _runShortcut(result);
      case OmniboxResultKind.plugin:
        widget.data.onLaunch(result.id);
      case OmniboxResultKind.command:
        final cmd = result.command;
        if (cmd != null) {
          if (!cmd.id.startsWith('timer:')) {
            _session.router.frecency.recordUse('cmd:${cmd.id}');
          }
          widget.data.onExecuteCommand?.call(cmd.id);
        }
      case OmniboxResultKind.file:
        final f = result.file;
        if (f != null) {
          _openFile(f);
        }
      case OmniboxResultKind.clipboard:
        final clip = result.clip;
        if (clip != null) {
          _useClip(clip);
        }
      case OmniboxResultKind.emoji:
        final glyph = result.title;
        _session.recordEmojiUse(glyph);
        _copyToClipboard(glyph);
        widget.onDismissed();
      case OmniboxResultKind.assistant:
        _ask(result.title);
      case OmniboxResultKind.web:
        widget.data.onSearchWeb?.call(result.title);
    }
  }

  void _executeSecondaryAction(
    OmniboxResult result,
    OmniboxSecondaryAction action,
  ) {
    _session.closeSecondaryMenu();
    switch (action.id) {
      case 'copy_value':
        _copyToClipboard(result.calcAnswer?.value ?? result.title);
        widget.onDismissed();
      case 'copy_expr':
        _copyToClipboard(result.calcAnswer?.expression ?? result.title);
        widget.onDismissed();
      case 'move_here':
      case 'snap_left':
        if (result.window != null) {
          widget.data.onSnapWindow?.call(result.window!.windowId, false);
        }
      case 'snap_right':
        if (result.window != null) {
          widget.data.onSnapWindow?.call(result.window!.windowId, true);
        }
      case 'close_window':
        if (result.window != null) {
          widget.data.onCloseWindow?.call(result.window!.windowId);
        }
      case 'toggle_pin':
        if (result.app != null) _togglePin(result.app!.id);
      case 'copy_app_id':
        if (result.app != null) {
          _copyToClipboard(result.app!.desktopFilePath ?? result.app!.id);
        }
      case 'quit_app':
        final appId = result.app?.id.toLowerCase();
        if (appId != null) {
          for (final w in widget.data.omniboxWindows) {
            if (w.appId.toLowerCase() == appId) {
              widget.data.onCloseWindow?.call(w.windowId);
            }
          }
        }
      case 'paste_clip':
        if (result.clip != null) _activateResult(result);
      case 'pin_clip':
        if (result.clip != null) _pinClip(result.clip!);
      case 'delete_clip':
        if (result.clip != null) _deleteClip(result.clip!);
      case 'wipe_clips':
        _clearClips();
      case 'open_file':
        if (result.file != null) _activateResult(result);
      case 'reveal_file':
        if (result.file != null) {
          widget.data.onShowFile?.call(result.file!.path);
        }
      case 'copy_file_uri':
        if (result.file != null) _copyFile(result.file!);
      case 'copy_file_path':
        if (result.file != null) _copyToClipboard(result.file!.path);
    }
  }

  KeyEventResult _handleKey(
    KeyEvent event, {
    required bool omniboxActive,
    required List<OmniboxResult> omniboxResults,
    required List<LauncherApplication> gridApps,
    required int columns,
    required bool isGrid,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;

    // Escape hierarchy: secondary menu -> query -> forced mode -> directory -> dismiss.
    if (key == LogicalKeyboardKey.escape) {
      if (_session.state.secondaryMenuOpen) {
        _session.closeSecondaryMenu();
        return KeyEventResult.handled;
      }
      if (_session.textController.text.isNotEmpty) {
        _session.setQuery('');
        return KeyEventResult.handled;
      }
      if (_session.state.forcedMode != null) {
        _session.clearMode();
        return KeyEventResult.handled;
      }
      widget.onDismissed();
      return KeyEventResult.handled;
    }

    // The conversation: Enter asks, and the rest is for the text fields.
    final typed = parseOmniboxPrefix(
      _session.textController.text,
      forcedMode: _session.state.forcedMode,
    );
    if (typed.mode == OmniboxMode.assistant) {
      if (widget.searchFocusNode.hasFocus &&
          event is KeyDownEvent &&
          ref.read(aiEnabledProvider) &&
          (key == LogicalKeyboardKey.enter ||
              key == LogicalKeyboardKey.numpadEnter)) {
        _ask(typed.query);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // Tab switches into Window Switcher when idle, or cycles selection.
    if (key == LogicalKeyboardKey.tab && !ctrl) {
      if (!omniboxActive) {
        _session.openMode(OmniboxMode.windows);
        return KeyEventResult.handled;
      }
      if (omniboxResults.isNotEmpty) {
        final next = (_session.state.selectedIndex + 1) % omniboxResults.length;
        _session.setSelectedIndex(next);
        return KeyEventResult.handled;
      }
    }

    // Ctrl+1..9 instant Nth result execution.
    if (ctrl && omniboxActive && omniboxResults.isNotEmpty) {
      final digitIndex = _digitKeyIndex(key);
      if (digitIndex != null && digitIndex < omniboxResults.length) {
        _activateResult(omniboxResults[digitIndex]);
        return KeyEventResult.handled;
      }
    }

    // Ctrl+Enter toggles secondary action glass menu.
    if (ctrl &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        omniboxActive &&
        omniboxResults.isNotEmpty) {
      _session.toggleSecondaryMenu();
      return KeyEventResult.handled;
    }

    // Mode-specific Ctrl shortcuts (Ctrl+W close window, Ctrl+S snap, Ctrl+R reveal, Ctrl+C copy URI).
    if (ctrl && omniboxActive && omniboxResults.isNotEmpty) {
      final idx = _session.state.selectedIndex.clamp(
        0,
        omniboxResults.length - 1,
      );
      final sel = omniboxResults[idx];
      if (key == LogicalKeyboardKey.keyW && sel.window != null) {
        widget.data.onCloseWindow?.call(sel.window!.windowId);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyS && sel.window != null) {
        widget.data.onSnapWindow?.call(sel.window!.windowId, _snapToggleRight);
        _snapToggleRight = !_snapToggleRight;
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyR && sel.file != null) {
        widget.data.onShowFile?.call(sel.file!.path);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyC && sel.file != null) {
        _copyFile(sel.file!);
        return KeyEventResult.handled;
      }
    }

    // Ctrl+N / ArrowDown
    if (key == LogicalKeyboardKey.arrowDown ||
        (ctrl && key == LogicalKeyboardKey.keyN)) {
      if (omniboxActive) {
        if (omniboxResults.isEmpty) return KeyEventResult.handled;
        final step = _session.state.forcedMode == OmniboxMode.emoji ? 8 : 1;
        final next = (_session.state.selectedIndex + step).clamp(
          0,
          omniboxResults.length - 1,
        );
        _session.setSelectedIndex(next);
      } else if (gridApps.isNotEmpty) {
        final next = moveGridSelection(
          current: _session.state.selectedIndex,
          count: gridApps.length,
          columns: isGrid ? columns : 1,
          dx: 0,
          dy: 1,
        );
        _session.setSelectedIndex(next);
      }
      return KeyEventResult.handled;
    }

    // Ctrl+P / ArrowUp
    if (key == LogicalKeyboardKey.arrowUp ||
        (ctrl && key == LogicalKeyboardKey.keyP)) {
      if (omniboxActive) {
        if (omniboxResults.isEmpty) return KeyEventResult.handled;
        final step = _session.state.forcedMode == OmniboxMode.emoji ? 8 : 1;
        final next = (_session.state.selectedIndex - step).clamp(
          0,
          omniboxResults.length - 1,
        );
        _session.setSelectedIndex(next);
      } else if (gridApps.isNotEmpty) {
        final next = moveGridSelection(
          current: _session.state.selectedIndex,
          count: gridApps.length,
          columns: isGrid ? columns : 1,
          dx: 0,
          dy: -1,
        );
        _session.setSelectedIndex(next);
      }
      return KeyEventResult.handled;
    }

    if (!omniboxActive && isGrid && gridApps.isNotEmpty) {
      if (key == LogicalKeyboardKey.arrowRight) {
        _session.setSelectedIndex(
          moveGridSelection(
            current: _session.state.selectedIndex,
            count: gridApps.length,
            columns: columns,
            dx: 1,
            dy: 0,
          ),
        );
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        _session.setSelectedIndex(
          moveGridSelection(
            current: _session.state.selectedIndex,
            count: gridApps.length,
            columns: columns,
            dx: -1,
            dy: 0,
          ),
        );
        return KeyEventResult.handled;
      }
    }

    // Enter executes primary action.
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (omniboxActive && omniboxResults.isNotEmpty) {
        final idx = _session.state.selectedIndex.clamp(
          0,
          omniboxResults.length - 1,
        );
        _activateResult(omniboxResults[idx]);
        return KeyEventResult.handled;
      }
      if (!omniboxActive && gridApps.isNotEmpty) {
        final idx = _session.state.selectedIndex.clamp(0, gridApps.length - 1);
        _launchApp(gridApps[idx].id);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  int? _digitKeyIndex(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.digit1) return 0;
    if (key == LogicalKeyboardKey.digit2) return 1;
    if (key == LogicalKeyboardKey.digit3) return 2;
    if (key == LogicalKeyboardKey.digit4) return 3;
    if (key == LogicalKeyboardKey.digit5) return 4;
    if (key == LogicalKeyboardKey.digit6) return 5;
    if (key == LogicalKeyboardKey.digit7) return 6;
    if (key == LogicalKeyboardKey.digit8) return 7;
    if (key == LogicalKeyboardKey.digit9) return 8;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final base = _ensureM3ETheme(Theme.of(context));
    // Results and menus inherit readable colours on the accent sheet.
    final theme = base.copyWith(
      splashFactory: NoSplash.splashFactory,
      colorScheme: base.colorScheme.copyWith(
        onSurface: sys.onLauncher,
        onSurfaceVariant: sys.onLauncher.withValues(alpha: 0.78),
        surfaceContainerHigh: sys.control,
        surfaceContainerHighest: sys.control,
      ),
    );
    final pinnedIds = ref.watch(
      materialYouPreferencesProvider.select((p) => p.pinnedApps),
    );
    final pinnedSet = pinnedIds.toSet();
    final session = _session;
    final query = session.textController.text;
    final forcedMode = session.state.forcedMode;
    final omniboxActive = query.trim().isNotEmpty || forcedMode != null;

    final omniboxApps = <OmniboxAppItem>[
      for (final a in widget.data.applications)
        OmniboxAppItem(
          id: a.id,
          name: a.name,
          searchableText: a.searchableText,
          running: widget.data.isRunning(a.id),
          focused: widget.data.isFocused(a.id),
          pinned: pinnedSet.contains(a.id),
          shortcuts: widget.data.shortcuts[a.id] ?? const [],
        ),
    ];

    final clips = forcedMode == OmniboxMode.clipboard
        ? [
            for (final entry in ref.watch(clipboardHistoryProvider).entries)
              _clipOf(entry),
          ]
        : const <OmniboxClipItem>[];

    var response = omniboxActive
        ? session.router.query(
            query,
            forcedMode: forcedMode,
            apps: omniboxApps,
            windows: widget.data.omniboxWindows,
            clips: clips,
            recentEmojiGlyphs: session.state.recentEmojis,
            skinToneIndex: session.state.skinToneIndex,
            now: widget.data.now,
            assistant: ref.watch(aiEnabledProvider),
          )
        : null;

    if (response case final found?
        when found.mode == OmniboxMode.unified &&
            _found.query == found.strippedQuery &&
            _found.results.isNotEmpty) {
      response = _withPlugins(found);
    }
    _listed = response?.results ?? const [];

    final chatting = response?.mode == OmniboxMode.assistant;
    // Keeps its focus and what is typed as it moves.
    final field = KeyedSubtree(
      key: _fieldKey,
      child: _buildSearchHeader(
        context,
        searching: omniboxActive,
        activeMode: response?.mode ?? forcedMode,
      ),
    );

    final view = response?.mode ?? 'apps';
    if (view != _view) {
      if (_view != null) _views++;
      _view = view;
    }

    final sortedApps = List<LauncherApplication>.of(widget.data.applications)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final suggested = suggestedApps(
      sortedApps.map((app) => app.id).toList(),
      scoreOf: (id) => session.router.frecency.scoreFor('app:$id'),
      recent: widget.data.recentIds,
      count: LauncherSheetMetrics.columns,
    );
    final byId = {for (final app in sortedApps) app.id: app};
    final gridApps = [for (final id in suggested) byId[id]!, ...sortedApps];

    return Theme(
      data: theme,
      child: Focus(
        onKeyEvent: (_, event) => _handleKey(
          event,
          omniboxActive: omniboxActive,
          omniboxResults: response?.results ?? const <OmniboxResult>[],
          gridApps: gridApps,
          columns: LauncherSheetMetrics.columns,
          isGrid: true,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // A conversation has the field under it.
            if (!chatting) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  LauncherSheetMetrics.padding,
                  LauncherSheetMetrics.paddingTop,
                  LauncherSheetMetrics.padding,
                  0,
                ),
                child: field,
              ),
              const SizedBox(height: LauncherSheetMetrics.searchGap),
            ],
            Expanded(
              child: _Arrival(
                view: _views,
                child: omniboxActive && response != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LauncherSheetMetrics.padding,
                      ),
                      child: _buildOmniboxView(context, response, field),
                    )
                  : (sortedApps.isEmpty
                        ? _EmptyState(
                            message: widget.data.strings.noApplicationsFound,
                          )
                        : _StrictAppGrid(
                            controller: _scrollController,
                            apps: gridApps,
                            suggestions: suggested.length,
                            columns: LauncherSheetMetrics.columns,
                            data: widget.data,
                            selectedIndex: session.state.keyboardNavActive
                                ? session.state.selectedIndex
                                : null,
                            onLaunch: _launchApp,
                            onDismissed: widget.onDismissed,
                          )),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What the plugins found, after what is on this computer and before the
  /// web.
  OmniboxQueryResponse _withPlugins(OmniboxQueryResponse response) {
    final results = [...response.results];
    final web = results.indexWhere(
      (r) =>
          r.kind == OmniboxResultKind.web ||
          r.kind == OmniboxResultKind.assistant,
    );
    results.insertAll(web < 0 ? results.length : web, [
      for (final found in _found.results.take(8))
        OmniboxResult(
          id: found.id,
          kind: OmniboxResultKind.plugin,
          title: found.name,
          subtitle: '',
          score: 0,
        ),
    ]);
    return OmniboxQueryResponse(
      rawQuery: response.rawQuery,
      strippedQuery: response.strippedQuery,
      mode: response.mode,
      results: results,
      topAnswer: response.topAnswer,
      elapsedMicros: response.elapsedMicros,
    );
  }

  static OmniboxClipItem _clipOf(ClipboardHistoryEntry entry) {
    final text = entry.preview.trim();
    return OmniboxClipItem(
      id: '${entry.id}',
      kind: entry.kind == ClipboardHistoryContentKind.image
          ? OmniboxClipKind.image
          : RegExp(r'^https?://\S+$').hasMatch(text)
          ? OmniboxClipKind.url
          : OmniboxClipKind.text,
      content: entry.preview,
      createdAt: entry.capturedAt,
      sourceApp: entry.sourceTitle.isNotEmpty
          ? entry.sourceTitle
          : entry.sourceAppId.isNotEmpty
          ? entry.sourceAppId
          : null,
      pinned: entry.pinned,
      imageWidth: entry.width > 0 ? entry.width : null,
      imageHeight: entry.height > 0 ? entry.height : null,
    );
  }

  /// The right-click menu of a result.
  List<Widget> _menuFor(OmniboxResult result) {
    if (result.kind == OmniboxResultKind.application) {
      final app = result.app!;
      return [
        AppMenuItems(
          id: app.id,
          name: app.name,
          onOpen: () => _launchApp(app.id),
          onRun: widget.onDismissed,
        ),
      ];
    }
    if (result.file case final file?) {
      return [
        MenuEntry('Open', Symbols.openInNew, () => _openFile(file)),
        if (!file.isDirectory)
          OpenWithItem(path: file.path, onRun: widget.onDismissed),
        MenuEntry(
          'Show in folder',
          Symbols.folderOpen,
          () => widget.data.onShowFile?.call(file.path),
          hint: 'Ctrl+R',
        ),
        if (ref.read(aiEnabledProvider) &&
            readableFileTypes.contains(file.extension))
          MenuEntry(
            'Summarize',
            Symbols.autoAwesomeFilled,
            () => unawaited(_summarizeFile(file)),
          ),
        const Divider(),
        MenuEntry(
          'Copy',
          Symbols.contentCopy,
          () => _copyFile(file),
          hint: 'Ctrl+C',
        ),
        MenuEntry(
          'Copy path',
          Symbols.alternateEmail,
          () => _copyToClipboard(file.path),
        ),
      ];
    }
    return [
      if (result.secondaryActions.isNotEmpty &&
          result.kind != OmniboxResultKind.topAnswer)
        MenuEntry(
          result.kind == OmniboxResultKind.window ? 'Switch to' : 'Open',
          Symbols.openInNew,
          () => _activateResult(result),
        ),
      for (final action in result.secondaryActions)
        MenuEntry(
          action.label,
          switch (action.id) {
            'move_here' => Symbols.moveDown,
            'snap_left' => Symbols.alignHorizontalLeft,
            'snap_right' => Symbols.alignHorizontalRight,
            'close_window' => Symbols.close,
            _ => Symbols.contentCopy,
          },
          () => _executeSecondaryAction(result, action),
          hint: action.shortcutHint,
          destructive: action.destructive,
        ),
    ];
  }

  Widget _buildOmniboxView(
    BuildContext context,
    OmniboxQueryResponse response,
    Widget field,
  ) {
    final session = _session;
    final mode = response.mode;

    if (mode == OmniboxMode.assistant) {
      return AiChatView(onAsk: _ask, field: field);
    }

    if (mode == OmniboxMode.clipboard) {
      return OmniboxClipboardVaultView(
        results: response.results,
        selectedIndex: session.state.selectedIndex,
        onSelect: (i) => session.setSelectedIndex(i, keyboardNav: false),
        onPaste: _useClip,
        onTogglePin: _pinClip,
        onDelete: _deleteClip,
        onWipe: _clearClips,
        onAsk: ref.watch(aiEnabledProvider)
            ? (clip, request) => unawaited(_askAboutClip(clip, request))
            : null,
      );
    }

    if (mode == OmniboxMode.emoji) {
      return OmniboxEmojiGridView(
        results: response.results,
        selectedIndex: session.state.selectedIndex,
        skinToneIndex: session.state.skinToneIndex,
        recentGlyphs: session.state.recentEmojis,
        onSelectSkinTone: session.setSkinTone,
        onPickGlyph: (glyph) {
          session.recordEmojiUse(glyph);
          _copyToClipboard(glyph);
          widget.onDismissed();
        },
      );
    }

    final topAnswer = response.topAnswer;
    final listResults = topAnswer != null
        ? response.results
              .where((r) => r.kind != OmniboxResultKind.topAnswer)
              .toList()
        : response.results;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (topAnswer != null) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: OmniboxTopAnswerCard(
              answer: topAnswer,
              selected: session.state.selectedIndex == 0,
              onCopy: () {
                _copyToClipboard(topAnswer.value);
                widget.onDismissed();
              },
            ),
          ),
        ],
        Expanded(
          child: OmniboxResultList(
            results: listResults,
            selectedIndex: topAnswer != null
                ? session.state.selectedIndex - 1
                : session.state.selectedIndex,
            // Ctrl+1 is the answer when there is one.
            firstShortcut: topAnswer != null ? 2 : 1,
            secondaryMenuOpen: session.state.secondaryMenuOpen,
            onSelect: (i) => session.setSelectedIndex(
              topAnswer != null ? i + 1 : i,
              keyboardNav: false,
            ),
            onActivate: _activateResult,
            onSecondaryAction: _executeSecondaryAction,
            menuFor: _menuFor,
            buildAppIcon: widget.data.buildIcon,
            scrollController: _scrollController,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchHeader(
    BuildContext context, {
    required bool searching,
    required OmniboxMode? activeMode,
  }) {
    final sys = MaterialYouScope.of(context).sys;
    final hint = switch (activeMode) {
      OmniboxMode.calculator => 'Calculate or convert',
      OmniboxMode.windows => 'Search open windows',
      OmniboxMode.clipboard => 'Search clipboard',
      OmniboxMode.files => 'Search files',
      OmniboxMode.emoji => 'Search emoji',
      OmniboxMode.commands => 'Search commands',
      OmniboxMode.assistant => 'Ask anything',
      _ => 'Search web and more',
    };
    const textStyle = TextStyle(
      fontSize: 19,
      height: 1.2,
      fontVariations: <FontVariation>[FontVariation('wght', 500)],
    );

    return Container(
      height: LauncherSheetMetrics.searchHeight,
      decoration: ShapeDecoration(
        color: sys.launcherField,
        shape: const StadiumBorder(),
      ),
      padding: const EdgeInsets.only(left: 19, right: 5),
      child: Row(
        children: <Widget>[
          Image.asset(
            'assets/launcher-google.png',
            package: 'denial_material_you',
            width: 20,
            height: 20,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) =>
                Icon(Symbols.search, size: 20, color: sys.onLauncher),
          ),
          const SizedBox(width: 19),
          Expanded(
            child: TextField(
              contextMenuBuilder: shellTextMenu,
              focusNode: widget.searchFocusNode,
              controller: _session.textController,
              cursorColor: sys.onLauncher,
              style: textStyle.copyWith(color: sys.onLauncher),
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: textStyle.copyWith(
                  color: sys.onLauncher.withValues(alpha: 0.86),
                ),
              ),
            ),
          ),
          if (searching)
            IconButton(
              tooltip: widget.data.strings.clearSearch,
              icon: Icon(Symbols.close, size: 20, color: sys.onLauncher),
              onPressed: () {
                _session.setQuery('');
                _session.clearMode();
                widget.searchFocusNode.requestFocus();
              },
            ),
          if (activeMode == OmniboxMode.assistant &&
              _question.isNotEmpty &&
              ref.watch(aiEnabledProvider))
            IconButton(
              tooltip: 'Ask',
              icon: Icon(Symbols.sendFilled, size: 20, color: sys.controlOn),
              onPressed: () => _ask(_question),
            ),
          _ModeMenuButton(
            activeMode: activeMode,
            onSelectMode: (mode) {
              if (mode == null) {
                _session.clearMode();
                _session.setQuery('');
              } else {
                _session.openMode(mode);
              }
              widget.searchFocusNode.requestFocus();
            },
          ),
        ],
      ),
    );
  }
}

/// Fades [child] in with a small rise each time [view] changes; results
/// updating within a view stay put.
class _Arrival extends StatelessWidget {
  const _Arrival({required this.view, required this.child});

  final int view;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringValue(
    key: ValueKey(view),
    from: view == 0 ? 1 : 0,
    value: 1,
    spring: LiquidSprings.layout,
    builder: (context, t, child) => Opacity(
      opacity: (t * 1.5).clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
    ),
    child: child,
  );
}

/// The ▾ at the end of the search pill: what to search.
class _ModeMenuButton extends StatelessWidget {
  const _ModeMenuButton({required this.activeMode, required this.onSelectMode});

  final OmniboxMode? activeMode;
  final ValueChanged<OmniboxMode?> onSelectMode;

  static const _modes = <(OmniboxMode?, String, IconData)>[
    (null, 'Everything', Symbols.apps),
    (OmniboxMode.windows, 'Open windows', Symbols.webAsset),
    (OmniboxMode.files, 'Files', Symbols.folder),
    (OmniboxMode.clipboard, 'Clipboard', Symbols.contentPaste),
    (OmniboxMode.emoji, 'Emoji', Symbols.mood),
    (OmniboxMode.commands, 'Commands', Symbols.terminal),
    (OmniboxMode.assistant, 'Assistant', Symbols.autoAwesomeFilled),
  ];

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return MenuAnchor(
      menuChildren: shellMenu('material_you_launcher_modes', <Widget>[
        for (final (mode, label, icon) in _modes)
          MenuItemButton(
            leadingIcon: Icon(icon, size: 18),
            trailingIcon: activeMode == mode
                ? const Icon(Symbols.check, size: 18)
                : null,
            onPressed: () => onSelectMode(mode),
            child: Text(label),
          ),
      ]),
      builder: (context, controller, _) => Tooltip(
        message: 'Search in',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: SizedBox.square(
              dimension: 38,
              child: Icon(
                controller.isOpen
                    ? Symbols.expandLess
                    : Symbols.expandMore,
                size: 24,
                color: sys.onLauncher,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Six columns, alphabetical under a row of the apps used most: icon over a
/// one-line label, with a scroll thumb on the sheet's edge.
class _StrictAppGrid extends StatelessWidget {
  const _StrictAppGrid({
    required this.controller,
    required this.apps,
    required this.columns,
    required this.data,
    required this.suggestions,
    required this.selectedIndex,
    required this.onLaunch,
    required this.onDismissed,
  });

  final ScrollController controller;
  final List<LauncherApplication> apps;
  final int columns;
  final LauncherData data;

  /// How many of [apps] at the start are suggestions: a whole row or none.
  final int suggestions;
  final int? selectedIndex;
  final ValueChanged<String> onLaunch;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final grid = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: ListView.builder(
        controller: controller,
        padding: const EdgeInsets.symmetric(
          horizontal: LauncherSheetMetrics.gridPadding,
        ),
        itemExtent: LauncherSheetMetrics.rowHeight,
        itemCount: (apps.length / columns).ceil(),
        itemBuilder: (context, row) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: _SuggestionLine(
            row == 0 && suggestions > 0
                ? MaterialYouScope.of(context).sys.onLauncher
                      .withValues(alpha: 0.16)
                : null,
          ),
          child: Row(
            children: <Widget>[
              for (var i = row * columns; i < (row + 1) * columns; i++)
                Expanded(
                  child: i < apps.length
                      ? Align(
                          alignment: Alignment.topCenter,
                          child: _StrictAppTile(
                            key: ValueKey(apps[i].id),
                            app: apps[i],
                            data: data,
                            selected: selectedIndex == i,
                            onLaunch: () => onLaunch(apps[i].id),
                            onDismissed: onDismissed,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ),
    );
    return RawScrollbar(
      controller: controller,
      thumbVisibility: true,
      thumbColor: MaterialYouScope.of(context).sys.launcherThumb,
      thickness: LauncherSheetMetrics.thumbWidth,
      minThumbLength: LauncherSheetMetrics.thumbMinLength,
      radius: const Radius.circular(2),
      child: grid,
    );
  }
}

/// A hairline under the suggestions, clear of the sheet's sides.
class _SuggestionLine extends Decoration {
  const _SuggestionLine(this.color);

  final Color? color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _SuggestionLinePainter(color);

  @override
  bool operator ==(Object other) =>
      other is _SuggestionLine && other.color == color;

  @override
  int get hashCode => color.hashCode;
}

class _SuggestionLinePainter extends BoxPainter {
  _SuggestionLinePainter(this.color);

  final Color? color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (color == null || size == null) return;
    final y = offset.dy + size.height - 8;
    canvas.drawLine(
      Offset(offset.dx + 12, y),
      Offset(offset.dx + size.width - 12, y),
      Paint()..color = color!,
    );
  }
}

class _StrictAppTile extends StatefulWidget {
  const _StrictAppTile({
    required this.app,
    required this.data,
    required this.selected,
    required this.onLaunch,
    required this.onDismissed,
    super.key,
  });

  final LauncherApplication app;
  final LauncherData data;
  final bool selected;
  final VoidCallback onLaunch;
  final VoidCallback onDismissed;

  @override
  State<_StrictAppTile> createState() => _StrictAppTileState();
}

class _StrictAppTileState extends State<_StrictAppTile> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    const iconSize = LauncherSheetMetrics.iconSize;

    return MenuAnchor(
      controller: _menuController,
      menuChildren: shellMenu('material_you_app_menu', [
        AppMenuItems(
          id: widget.app.id,
          name: widget.app.name,
          onOpen: widget.onLaunch,
          onRun: widget.onDismissed,
        ),
      ]),
      child: Squash(
        scaleX: 0.04,
        scaleY: 0.06,
        child: Material(
          color: widget.selected
              ? sys.onLauncher.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            splashFactory: NoSplash.splashFactory,
            mouseCursor: widget.data.linkCursor,
            borderRadius: BorderRadius.circular(20),
            hoverColor: sys.onLauncher.withValues(alpha: 0.10),
            onTap: widget.onLaunch,
            onSecondaryTapDown: (d) =>
                _menuController.open(position: d.localPosition),
            onLongPress: _menuController.open,
            child: SizedBox(
              height: LauncherSheetMetrics.rowHeight - 14,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(5, 10, 5, 0),
                child: Column(
                  children: <Widget>[
                    AppIconDisc(
                      id: widget.app.id,
                      size: iconSize,
                      icon: widget.data.buildIcon(context, widget.app.id),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: sys.onLauncher.withValues(alpha: 0.94),
                        fontSize: LauncherSheetMetrics.labelSize,
                        height: 1.24,
                        fontVariations: const <FontVariation>[
                          FontVariation('wght', 480),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

ThemeData _ensureM3ETheme(ThemeData theme) {
  if (theme.extension<M3ETheme>() != null) return theme;
  return withM3ETheme(theme);
}
