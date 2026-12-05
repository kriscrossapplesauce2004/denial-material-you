import 'dart:async';

import 'package:denial_flutter_sdk/launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart';

import '../denial_settings.dart';
import '../omnibox/omnibox_controller.dart';
import '../omnibox/omnibox_models.dart';
import '../omnibox/omnibox_views.dart';
import '../preferences.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'launcher_math.dart';
import 'power_row.dart';

/// Filter/view tabs shown in the All Apps directory and full-screen launcher.
enum LauncherFilterTab { all, pinned, recent, az }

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
    this.media,
    this.notifications = const <LauncherNotificationSnapshot>[],
    this.runningWindows = const <LauncherWindowSnapshot>[],
    this.omniboxWindows = const <OmniboxWindowItem>[],
    this.now,
    this.footerSubtitle,
    this.onToggleMedia,
    this.onFocusWindow,
    this.onCloseWindow,
    this.onSnapWindow,
    this.onExecuteCommand,
    this.onActivateNotification,
  });

  factory LauncherData.of(
    LauncherContext c, {
    Set<String> runningAppIds = const <String>{},
    Set<String> focusedAppIds = const <String>{},
    bool themedIcons = false,
    LauncherMediaSnapshot? media,
    List<LauncherNotificationSnapshot> notifications =
        const <LauncherNotificationSnapshot>[],
    List<LauncherWindowSnapshot> runningWindows =
        const <LauncherWindowSnapshot>[],
    List<OmniboxWindowItem> omniboxWindows = const <OmniboxWindowItem>[],
    DateTime? now,
    String? footerSubtitle,
    VoidCallback? onToggleMedia,
    ValueChanged<int>? onFocusWindow,
    ValueChanged<int>? onCloseWindow,
    void Function(int windowId, bool rightHalf)? onSnapWindow,
    ValueChanged<String>? onExecuteCommand,
    void Function(int notificationId, String? appId)? onActivateNotification,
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
    media: media,
    notifications: notifications,
    runningWindows: runningWindows,
    omniboxWindows: omniboxWindows,
    now: now,
    footerSubtitle: footerSubtitle,
    onToggleMedia: onToggleMedia,
    onFocusWindow: onFocusWindow,
    onCloseWindow: onCloseWindow,
    onSnapWindow: onSnapWindow,
    onExecuteCommand: onExecuteCommand,
    onActivateNotification: onActivateNotification,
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
  final LauncherMediaSnapshot? media;
  final List<LauncherNotificationSnapshot> notifications;
  final List<LauncherWindowSnapshot> runningWindows;
  final List<OmniboxWindowItem> omniboxWindows;
  final DateTime? now;
  final String? footerSubtitle;
  final VoidCallback? onToggleMedia;
  final ValueChanged<int>? onFocusWindow;
  final ValueChanged<int>? onCloseWindow;
  final void Function(int windowId, bool rightHalf)? onSnapWindow;
  final ValueChanged<String>? onExecuteCommand;
  final void Function(int notificationId, String? appId)?
  onActivateNotification;

  bool isRunning(String appId) => isAppRunning(runningAppIds, appId);
  bool isFocused(String appId) => isAppRunning(focusedAppIds, appId);
}

/// Interactive Raycast-tier Liquid Glass Omnibox & Launcher body.
///
/// Shares one persistent [OmniboxSessionController] (including
/// [TextEditingController], active mode, and selection state) across `560x640`
/// popup and `1040px` centered full-screen modes.
class LauncherBody extends ConsumerStatefulWidget {
  const LauncherBody({
    required this.data,
    required this.searchFocusNode,
    required this.onDismissed,
    this.fullScreen = false,
    this.onToggleFullScreen,
    super.key,
  });

  final LauncherData data;
  final FocusNode searchFocusNode;
  final VoidCallback onDismissed;
  final bool fullScreen;
  final VoidCallback? onToggleFullScreen;

  @override
  ConsumerState<LauncherBody> createState() => LauncherBodyState();
}

class LauncherBodyState extends ConsumerState<LauncherBody> {
  final ScrollController _scrollController = ScrollController();

  bool _allAppsDirectory = false;
  LauncherFilterTab _tab = LauncherFilterTab.all;
  bool _snapToggleRight = false;

  OmniboxSessionController get _session => ref.read(omniboxSessionProvider);

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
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
    if (_allAppsDirectory || _tab != LauncherFilterTab.all) {
      setState(() {
        _allAppsDirectory = false;
        _tab = LauncherFilterTab.all;
      });
    }
  }

  List<LauncherApplication> _resolveAppsByIds(List<String> ids) {
    final byId = <String, LauncherApplication>{
      for (final app in widget.data.applications) app.id: app,
    };
    return <LauncherApplication>[
      for (final id in ids)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  LauncherApplication? _findSettingsApp() {
    for (final app in widget.data.applications) {
      if (isDenialSettingsId(app.id)) return app;
    }
    return null;
  }

  void _togglePin(String id) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final next = togglePinnedAppIds(prefs.pinnedApps, id);
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(prefs.copyWith(pinnedApps: next));
  }

  void _copyToClipboard(String text) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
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
          _session.router.frecency.recordUse('app:${app.id}');
          widget.data.onLaunch(app.id);
        }
      case OmniboxResultKind.command:
        final cmd = result.command;
        if (cmd != null) {
          _session.router.frecency.recordUse('cmd:${cmd.id}');
          widget.data.onExecuteCommand?.call(cmd.id);
        }
      case OmniboxResultKind.file:
        final f = result.file;
        if (f != null) {
          _session.router.daemonBridge?.openFile(f.path);
          widget.onDismissed();
        }
      case OmniboxResultKind.clipboard:
        final clip = result.clip;
        if (clip != null) {
          _copyToClipboard(clip.content);
          _session.router.daemonBridge?.pasteClip(clip.id);
          widget.onDismissed();
        }
      case OmniboxResultKind.emoji:
        final glyph = result.title;
        _session.recordEmojiUse(glyph);
        _copyToClipboard(glyph);
        widget.onDismissed();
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
      case 'launch_dgpu':
        if (result.app != null) {
          widget.data.onLaunch(result.app!.id);
        }
      case 'toggle_pin':
        if (result.app != null) _togglePin(result.app!.id);
      case 'open_desktop_file':
        final p = result.app?.desktopFilePath;
        if (p != null) _session.router.daemonBridge?.openFile(p);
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
        if (result.clip != null) _session.togglePinClip(result.clip!.id);
      case 'delete_clip':
        if (result.clip != null) _session.deleteClip(result.clip!.id);
      case 'wipe_clips':
        _session.wipeClips();
      case 'open_file':
        if (result.file != null) _activateResult(result);
      case 'reveal_file':
        if (result.file != null) {
          _session.router.daemonBridge?.revealFile(result.file!.path);
        }
      case 'copy_file_uri':
        if (result.file != null) _copyToClipboard(result.file!.fileUri);
      case 'copy_file_path':
        if (result.file != null) _copyToClipboard(result.file!.path);
    }
  }

  void _handleSuggestionTap(LauncherSuggestionItem item) {
    switch (item.kind) {
      case LauncherSuggestionKind.media:
        widget.data.onToggleMedia?.call();
      case LauncherSuggestionKind.notification:
        if (item.notificationId != null) {
          widget.data.onActivateNotification?.call(
            item.notificationId!,
            item.appId,
          );
          return;
        }
        if (item.appId != null) widget.data.onLaunch(item.appId!);
      case LauncherSuggestionKind.runningWindow:
        if (item.windowId != null && widget.data.onFocusWindow != null) {
          widget.data.onFocusWindow!(item.windowId!);
          return;
        }
        if (item.appId != null) widget.data.onLaunch(item.appId!);
      case LauncherSuggestionKind.recentApp:
      case LauncherSuggestionKind.settings:
        if (item.appId != null) widget.data.onLaunch(item.appId!);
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
      if (_allAppsDirectory) {
        setState(() => _allAppsDirectory = false);
        return KeyEventResult.handled;
      }
      widget.onDismissed();
      return KeyEventResult.handled;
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
        _session.router.daemonBridge?.revealFile(sel.file!.path);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyC && sel.file != null) {
        _copyToClipboard(sel.file!.fileUri);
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
        widget.data.onLaunch(gridApps[idx].id);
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
    final theme = _ensureM3ETheme(Theme.of(context));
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
        ),
    ];

    final response = omniboxActive
        ? session.router.query(
            query,
            forcedMode: forcedMode,
            apps: omniboxApps,
            windows: widget.data.omniboxWindows,
            clips: session.state.clips,
            recentEmojiGlyphs: session.state.recentEmojis,
            skinToneIndex: session.state.skinToneIndex,
            now: widget.data.now,
          )
        : null;

    final sortedApps = List<LauncherApplication>.of(widget.data.applications)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final pinnedApps = _resolveAppsByIds(pinnedIds);
    final recentApps = _resolveAppsByIds(widget.data.recentIds);
    final settingsApp = _findSettingsApp();

    final pinnedShelf = selectPinnedShelfApps<LauncherApplication>(
      pinned: pinnedApps,
      all: sortedApps,
      idOf: (a) => a.id,
      maxCount: widget.fullScreen ? sortedApps.length : 10,
    );
    final pinnedShelfIds = <String>{for (final a in pinnedShelf) a.id};
    final recentCards = selectRecentSectionApps<LauncherApplication>(
      recent: recentApps,
      all: sortedApps,
      pinnedShelfIds: pinnedShelfIds,
      idOf: (a) => a.id,
      maxCount: 4,
    );

    final suggestions = buildLauncherSuggestions(
      media: widget.data.media,
      notifications: widget.data.notifications,
      runningWindows: widget.data.runningWindows,
      recentApps: const <LauncherEntry>[],
      settingsApp: settingsApp == null
          ? null
          : LauncherEntry(
              id: settingsApp.id,
              name: settingsApp.name,
              searchableText: settingsApp.searchableText,
            ),
      maxItems: 4,
    );

    final List<LauncherApplication> gridApps;
    final bool isGridNav;
    if (_allAppsDirectory || widget.fullScreen) {
      switch (_tab) {
        case LauncherFilterTab.all:
          gridApps = sortedApps;
          isGridNav = true;
        case LauncherFilterTab.pinned:
          gridApps = pinnedApps;
          isGridNav = true;
        case LauncherFilterTab.recent:
          gridApps = recentApps;
          isGridNav = true;
        case LauncherFilterTab.az:
          gridApps = sortedApps;
          isGridNav = false;
      }
    } else {
      gridApps = pinnedShelf;
      isGridNav = true;
    }

    return Theme(
      data: theme.copyWith(splashFactory: NoSplash.splashFactory),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxBodyWidth = widget.fullScreen
              ? 1040.0
              : constraints.maxWidth;
          final effectiveWidth = constraints.maxWidth < maxBodyWidth
              ? constraints.maxWidth
              : maxBodyWidth;
          final contentWidth = (effectiveWidth - (widget.fullScreen ? 48 : 28))
              .clamp(240.0, double.infinity);
          final columns = launcherGridColumns(
            contentWidth,
            fullScreen: widget.fullScreen,
          );

          final body = Focus(
            onKeyEvent: (_, event) => _handleKey(
              event,
              omniboxActive: omniboxActive,
              omniboxResults: response?.results ?? const <OmniboxResult>[],
              gridApps: gridApps,
              columns: columns,
              isGrid: isGridNav,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    widget.fullScreen ? 24 : 14,
                    widget.fullScreen ? 18 : 14,
                    widget.fullScreen ? 24 : 14,
                    6,
                  ),
                  child: widget.fullScreen
                      ? Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: _buildSearchHeader(
                              context,
                              searching: omniboxActive,
                              activeMode: response?.mode ?? forcedMode,
                            ),
                          ),
                        )
                      : _buildSearchHeader(
                          context,
                          searching: omniboxActive,
                          activeMode: response?.mode ?? forcedMode,
                        ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.fullScreen ? 24 : 14,
                  ),
                  child: _OmniboxModeStrip(
                    activeMode: response?.mode ?? forcedMode,
                    onSelectMode: (mode) {
                      if (mode == null) {
                        session.clearMode();
                        session.setQuery('');
                      } else {
                        session.openMode(mode);
                      }
                      widget.searchFocusNode.requestFocus();
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.fullScreen ? 24 : 14,
                    ),
                    child: omniboxActive && response != null
                        ? _buildOmniboxView(context, response)
                        : (_allAppsDirectory
                              ? _buildDirectoryView(
                                  context,
                                  columns: columns,
                                  pinnedApps: pinnedApps,
                                  recentApps: recentApps,
                                  sortedApps: sortedApps,
                                  pinnedSet: pinnedSet,
                                )
                              : (widget.fullScreen
                                    ? _buildFullScreenHome(
                                        context,
                                        columns: columns,
                                        suggestions: suggestions,
                                        pinnedApps: pinnedApps,
                                        recentApps: recentApps,
                                        recentCards: recentCards,
                                        sortedApps: sortedApps,
                                        pinnedSet: pinnedSet,
                                      )
                                    : _buildPopupHome(
                                        context,
                                        columns: columns,
                                        suggestions: suggestions,
                                        pinnedShelf: pinnedShelf,
                                        recentCards: recentCards,
                                        pinnedSet: pinnedSet,
                                      ))),
                  ),
                ),
                PowerRow(
                  now: widget.data.now,
                  subtitle: widget.data.footerSubtitle,
                  onActed: widget.onDismissed,
                  onOpenSettings: settingsApp == null
                      ? null
                      : () => widget.data.onLaunch(settingsApp.id),
                ),
              ],
            ),
          );

          if (!widget.fullScreen) return body;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: body,
            ),
          );
        },
      ),
    );
  }

  Widget _buildOmniboxView(
    BuildContext context,
    OmniboxQueryResponse response,
  ) {
    final session = _session;
    final mode = response.mode;

    if (mode == OmniboxMode.clipboard) {
      return OmniboxClipboardVaultView(
        results: response.results,
        selectedIndex: session.state.selectedIndex,
        onSelect: (i) => session.setSelectedIndex(i, keyboardNav: false),
        onPaste: (clip) {
          _copyToClipboard(clip.content);
          session.router.daemonBridge?.pasteClip(clip.id);
          widget.onDismissed();
        },
        onTogglePin: (clip) => session.togglePinClip(clip.id),
        onDelete: (clip) => session.deleteClip(clip.id),
        onWipe: session.wipeClips,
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
                ? (session.state.selectedIndex - 1).clamp(
                    0,
                    listResults.isEmpty ? 0 : listResults.length - 1,
                  )
                : session.state.selectedIndex,
            secondaryMenuOpen: session.state.secondaryMenuOpen,
            onSelect: (i) => session.setSelectedIndex(
              topAnswer != null ? i + 1 : i,
              keyboardNav: false,
            ),
            onActivate: _activateResult,
            onSecondaryAction: _executeSecondaryAction,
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final onToggleFullScreen = widget.onToggleFullScreen;

    final hint = switch (activeMode) {
      OmniboxMode.calculator => 'Calculate, convert units, hex colour, time…',
      OmniboxMode.windows => 'Filter open windows or ws:N…',
      OmniboxMode.clipboard => 'Search clipboard & snippets…',
      OmniboxMode.files => 'Search files and folders…',
      OmniboxMode.emoji => 'Search emoji, symbols, NerdFont, LaTeX…',
      OmniboxMode.commands => 'Run system, theme, audio, or tiling command…',
      _ => 'Search apps, windows, math, files, or type >',
    };

    return SearchBar(
      focusNode: widget.searchFocusNode,
      controller: _session.textController,
      hintText: hint,
      constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
      elevation: const WidgetStatePropertyAll<double>(0),
      backgroundColor: WidgetStatePropertyAll<Color>(
        scheme.onSurface.withValues(alpha: dark ? 0.09 : 0.07),
      ),
      side: WidgetStateProperty.resolveWith<BorderSide>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: scheme.primary, width: 1.5);
        }
        return BorderSide(
          color: scheme.onSurface.withValues(alpha: dark ? 0.14 : 0.12),
          width: 0.75,
        );
      }),
      padding: const WidgetStatePropertyAll<EdgeInsets>(
        EdgeInsets.fromLTRB(14, 0, 6, 0),
      ),
      textStyle: WidgetStatePropertyAll<TextStyle?>(theme.textTheme.bodyMedium),
      hintStyle: WidgetStatePropertyAll<TextStyle?>(
        theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      leading: Icon(
        Icons.search_rounded,
        size: 20,
        color: scheme.onSurfaceVariant,
      ),
      trailing: <Widget>[
        if (searching)
          Squash(
            scaleX: 0.06,
            scaleY: 0.08,
            child: IconButtonM3E(
              icon: const Icon(Icons.close_rounded, size: 17),
              tooltip: widget.data.strings.clearSearch,
              semanticLabel: widget.data.strings.clearSearch,
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              shape: IconButtonM3EShapeVariant.round,
              onPressed: () {
                _session.setQuery('');
                _session.clearMode();
                widget.searchFocusNode.requestFocus();
              },
            ),
          ),
        if (onToggleFullScreen != null)
          Squash(
            scaleX: 0.06,
            scaleY: 0.08,
            child: IconButtonM3E(
              icon: Icon(
                widget.fullScreen
                    ? Icons.close_fullscreen_rounded
                    : Icons.open_in_full_rounded,
                size: 16,
              ),
              tooltip: widget.fullScreen ? 'Compact view' : 'Expand launcher',
              semanticLabel: widget.fullScreen
                  ? 'Compact view'
                  : 'Expand launcher',
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              shape: IconButtonM3EShapeVariant.round,
              onPressed: onToggleFullScreen,
            ),
          ),
      ],
    );
  }

  Widget _buildPopupHome(
    BuildContext context, {
    required int columns,
    required List<LauncherSuggestionItem> suggestions,
    required List<LauncherApplication> pinnedShelf,
    required List<LauncherApplication> recentCards,
    required Set<String> pinnedSet,
  }) {
    if (widget.data.applications.isEmpty && suggestions.isEmpty) {
      return _EmptyState(message: widget.data.strings.noApplicationsFound);
    }

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      children: <Widget>[
        if (suggestions.isNotEmpty) ...<Widget>[
          _SuggestionsGrid(
            items: suggestions,
            columns: 2,
            data: widget.data,
            onTapItem: _handleSuggestionTap,
          ),
          const SizedBox(height: 12),
        ],
        _SectionHeaderRow(
          label: 'Pinned',
          trailing: Squash(
            scaleX: 0.06,
            scaleY: 0.08,
            child: ButtonM3E(
              style: ButtonM3EStyle.tonal,
              size: ButtonM3ESize.xs,
              onPressed: () => setState(() {
                _allAppsDirectory = true;
                _tab = LauncherFilterTab.az;
                _session.setSelectedIndex(0, keyboardNav: false);
              }),
              label: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('All apps'),
                  SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded, size: 16),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (pinnedShelf.isNotEmpty)
          _StrictAppGrid(
            apps: pinnedShelf,
            columns: columns,
            fullScreen: false,
            data: widget.data,
            pinnedSet: pinnedSet,
            selectedIndex: _session.state.keyboardNavActive
                ? _session.state.selectedIndex
                : null,
            onTogglePin: _togglePin,
          )
        else
          _EmptyState(message: widget.data.strings.noApplicationsFound),
        if (recentCards.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const _SectionHeaderRow(label: 'Recent'),
          const SizedBox(height: 6),
          _RecentCardsGrid(
            apps: recentCards,
            columns: 2,
            data: widget.data,
            pinnedSet: pinnedSet,
            onTogglePin: _togglePin,
          ),
        ],
      ],
    );
  }

  Widget _buildFullScreenHome(
    BuildContext context, {
    required int columns,
    required List<LauncherSuggestionItem> suggestions,
    required List<LauncherApplication> pinnedApps,
    required List<LauncherApplication> recentApps,
    required List<LauncherApplication> recentCards,
    required List<LauncherApplication> sortedApps,
    required Set<String> pinnedSet,
  }) {
    if (widget.data.applications.isEmpty) {
      return _EmptyState(message: widget.data.strings.noApplicationsFound);
    }

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 10, bottom: 20),
      children: <Widget>[
        if (suggestions.isNotEmpty) ...<Widget>[
          _SuggestionsGrid(
            items: suggestions,
            columns: 4,
            data: widget.data,
            onTapItem: _handleSuggestionTap,
          ),
          const SizedBox(height: 16),
        ],
        _StrictAppGrid(
          apps: _tab == LauncherFilterTab.pinned
              ? pinnedApps
              : (_tab == LauncherFilterTab.recent ? recentApps : sortedApps),
          columns: columns,
          fullScreen: true,
          data: widget.data,
          pinnedSet: pinnedSet,
          selectedIndex: _session.state.keyboardNavActive
              ? _session.state.selectedIndex
              : null,
          onTogglePin: _togglePin,
        ),
        if (_tab == LauncherFilterTab.all &&
            recentCards.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const _SectionHeaderRow(label: 'Recent'),
          const SizedBox(height: 8),
          _RecentCardsGrid(
            apps: recentCards,
            columns: 4,
            data: widget.data,
            pinnedSet: pinnedSet,
            onTogglePin: _togglePin,
          ),
        ],
      ],
    );
  }

  Widget _buildDirectoryView(
    BuildContext context, {
    required int columns,
    required List<LauncherApplication> pinnedApps,
    required List<LauncherApplication> recentApps,
    required List<LauncherApplication> sortedApps,
    required Set<String> pinnedSet,
  }) {
    final apps = switch (_tab) {
      LauncherFilterTab.all => sortedApps,
      LauncherFilterTab.pinned => pinnedApps,
      LauncherFilterTab.recent => recentApps,
      LauncherFilterTab.az => sortedApps,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButtonM3E(
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              tooltip: 'Back',
              semanticLabel: 'Back',
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              shape: IconButtonM3EShapeVariant.round,
              onPressed: () => setState(() => _allAppsDirectory = false),
            ),
            const SizedBox(width: 6),
            Text('All apps', style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _tab == LauncherFilterTab.az
              ? _AlphabetDirectory(
                  apps: apps,
                  scrollController: _scrollController,
                  data: widget.data,
                  pinnedSet: pinnedSet,
                  selectedIndex: _session.state.keyboardNavActive
                      ? _session.state.selectedIndex
                      : null,
                  onTogglePin: _togglePin,
                )
              : SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _StrictAppGrid(
                    apps: apps,
                    columns: columns,
                    fullScreen: widget.fullScreen,
                    data: widget.data,
                    pinnedSet: pinnedSet,
                    selectedIndex: _session.state.keyboardNavActive
                        ? _session.state.selectedIndex
                        : null,
                    onTogglePin: _togglePin,
                  ),
                ),
        ),
      ],
    );
  }
}

class _OmniboxModeStrip extends StatelessWidget {
  const _OmniboxModeStrip({
    required this.activeMode,
    required this.onSelectMode,
  });

  final OmniboxMode? activeMode;
  final ValueChanged<OmniboxMode?> onSelectMode;

  static const _modes = <(OmniboxMode?, String, String)>[
    (null, 'All', ''),
    (OmniboxMode.windows, 'Windows', 'w'),
    (OmniboxMode.clipboard, 'Clipboard', 'cb'),
    (OmniboxMode.files, 'Files', 'f'),
    (OmniboxMode.emoji, 'Emoji', ':'),
    (OmniboxMode.commands, 'Commands', '>'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final (mode, label, hint) in _modes) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Material(
                color: activeMode == mode
                    ? scheme.primary.withValues(alpha: dark ? 0.24 : 0.16)
                    : scheme.onSurface.withValues(alpha: dark ? 0.06 : 0.05),
                borderRadius: BorderRadius.circular(999),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  onTap: () => onSelectMode(mode),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: activeMode == mode
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                            fontVariations: <FontVariation>[
                              FontVariation(
                                'wght',
                                activeMode == mode ? 640 : 500,
                              ),
                            ],
                          ),
                        ),
                        if (hint.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 4),
                          Text(
                            hint,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Strictly aligned app grid (`5-column` popup, `8–10-column` full-screen).
/// Zero decorative M3 shape stagger — crisp native icons or uniform monochrome
/// M3 round medallions (`themedIcons == true`), with `6x3px` (`14x3px` focused)
/// `primary` running-app indicator bars beneath icons.
class _StrictAppGrid extends StatelessWidget {
  const _StrictAppGrid({
    required this.apps,
    required this.columns,
    required this.fullScreen,
    required this.data,
    required this.pinnedSet,
    required this.selectedIndex,
    required this.onTogglePin,
  });

  final List<LauncherApplication> apps;
  final int columns;
  final bool fullScreen;
  final LauncherData data;
  final Set<String> pinnedSet;
  final int? selectedIndex;
  final ValueChanged<String> onTogglePin;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < apps.length; i += columns) {
      final slice = apps.sublist(i, (i + columns).clamp(0, apps.length));
      if (rows.isNotEmpty) rows.add(SizedBox(height: fullScreen ? 8 : 4));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var c = 0; c < columns; c++)
              Expanded(
                child: c < slice.length
                    ? _StrictAppTile(
                        app: slice[c],
                        data: data,
                        fullScreen: fullScreen,
                        pinned: pinnedSet.contains(slice[c].id),
                        running: data.isRunning(slice[c].id),
                        focused: data.isFocused(slice[c].id),
                        selected: selectedIndex == i + c,
                        onLaunch: () => data.onLaunch(slice[c].id),
                        onTogglePin: () => onTogglePin(slice[c].id),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

class _StrictAppTile extends StatefulWidget {
  const _StrictAppTile({
    required this.app,
    required this.data,
    required this.fullScreen,
    required this.pinned,
    required this.running,
    required this.focused,
    required this.selected,
    required this.onLaunch,
    required this.onTogglePin,
  });

  final LauncherApplication app;
  final LauncherData data;
  final bool fullScreen;
  final bool pinned;
  final bool running;
  final bool focused;
  final bool selected;
  final VoidCallback onLaunch;
  final VoidCallback onTogglePin;

  @override
  State<_StrictAppTile> createState() => _StrictAppTileState();
}

class _StrictAppTileState extends State<_StrictAppTile> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final iconSize = widget.fullScreen ? 52.0 : 44.0;

    Widget icon = SizedBox.square(
      dimension: iconSize,
      child: widget.data.buildIcon(context, widget.app.id),
    );

    if (widget.data.themedIcons) {
      icon = Container(
        width: iconSize,
        height: iconSize,
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          shape: BoxShape.circle,
        ),
        padding: const EdgeInsets.all(10),
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(scheme.primary, BlendMode.srcIn),
          child: widget.data.buildIcon(context, widget.app.id),
        ),
      );
    }

    return MenuAnchor(
      controller: _menuController,
      menuChildren: _tileMenuChildren(
        app: widget.app,
        pinned: widget.pinned,
        onLaunch: widget.onLaunch,
        onTogglePin: widget.onTogglePin,
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Squash(
          scaleX: 0.04,
          scaleY: 0.06,
          child: Material(
            color: widget.selected
                ? scheme.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              splashFactory: NoSplash.splashFactory,
              mouseCursor: widget.data.linkCursor,
              borderRadius: BorderRadius.circular(16),
              hoverColor: scheme.onSurface.withValues(alpha: 0.08),
              onTap: widget.onLaunch,
              onSecondaryTapDown: (d) =>
                  _menuController.open(position: d.localPosition),
              onLongPress: _menuController.open,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    icon,
                    const SizedBox(height: 6),
                    Text(
                      widget.app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurface,
                        fontVariations: const <FontVariation>[
                          FontVariation('wght', 520),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 3,
                      child: widget.running
                          ? Center(
                              child: _RunningIndicatorBar(
                                color: scheme.primary,
                                focused: widget.focused,
                              ),
                            )
                          : null,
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

/// Strict `6x3px` running indicator bar (`14x3px` when focused on the current
/// workspace).
class _RunningIndicatorBar extends StatelessWidget {
  const _RunningIndicatorBar({required this.color, required this.focused});

  final Color color;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: focused ? 'Focused' : 'Running',
      child: Container(
        width: focused ? 14 : 6,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _SectionHeaderRow extends StatelessWidget {
  const _SectionHeaderRow({required this.label, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
            fontVariations: const <FontVariation>[FontVariation('wght', 600)],
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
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

class _SuggestionsGrid extends StatelessWidget {
  const _SuggestionsGrid({
    required this.items,
    required this.columns,
    required this.data,
    required this.onTapItem,
  });

  final List<LauncherSuggestionItem> items;
  final int columns;
  final LauncherData data;
  final ValueChanged<LauncherSuggestionItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final slice = items.sublist(i, (i + columns).clamp(0, items.length));
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 6));
      rows.add(
        Row(
          children: <Widget>[
            for (var c = 0; c < columns; c++) ...<Widget>[
              if (c > 0) const SizedBox(width: 6),
              Expanded(
                child: c < slice.length
                    ? Material(
                        color: scheme.onSurface.withValues(
                          alpha: dark ? 0.08 : 0.06,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          splashFactory: NoSplash.splashFactory,
                          onTap: () => onTapItem(slice[c]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  _suggestionIcon(slice[c]),
                                  size: 18,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        slice[c].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(color: scheme.onSurface),
                                      ),
                                      Text(
                                        slice[c].subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  IconData _suggestionIcon(LauncherSuggestionItem item) => switch (item.kind) {
    LauncherSuggestionKind.media =>
      item.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
    LauncherSuggestionKind.notification => Icons.notifications_rounded,
    LauncherSuggestionKind.runningWindow => Icons.web_asset_rounded,
    LauncherSuggestionKind.recentApp => Icons.history_rounded,
    LauncherSuggestionKind.settings => Icons.tune_rounded,
  };
}

class _RecentCardsGrid extends StatelessWidget {
  const _RecentCardsGrid({
    required this.apps,
    required this.columns,
    required this.data,
    required this.pinnedSet,
    required this.onTogglePin,
  });

  final List<LauncherApplication> apps;
  final int columns;
  final LauncherData data;
  final Set<String> pinnedSet;
  final ValueChanged<String> onTogglePin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < apps.length; i += columns) {
      final slice = apps.sublist(i, (i + columns).clamp(0, apps.length));
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 4));
      rows.add(
        Row(
          children: <Widget>[
            for (var c = 0; c < columns; c++) ...<Widget>[
              if (c > 0) const SizedBox(width: 6),
              Expanded(
                child: c < slice.length
                    ? Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          splashFactory: NoSplash.splashFactory,
                          mouseCursor: data.linkCursor,
                          onTap: () => data.onLaunch(slice[c].id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Row(
                              children: <Widget>[
                                SizedBox.square(
                                  dimension: 32,
                                  child: data.buildIcon(context, slice[c].id),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        slice[c].name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(color: scheme.onSurface),
                                      ),
                                      Text(
                                        data.isRunning(slice[c].id)
                                            ? 'Running now'
                                            : 'Recently used',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

class _AlphabetDirectory extends StatelessWidget {
  const _AlphabetDirectory({
    required this.apps,
    required this.scrollController,
    required this.data,
    required this.pinnedSet,
    required this.onTogglePin,
    this.selectedIndex,
  });

  final List<LauncherApplication> apps;
  final ScrollController scrollController;
  final LauncherData data;
  final Set<String> pinnedSet;
  final int? selectedIndex;
  final ValueChanged<String> onTogglePin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final groups = groupAlphabetically(apps, nameOf: (app) => app.name);
    final keys = groups.keys.toList();
    final flatIndices = <String, int>{};
    var flat = 0;
    for (final k in keys) {
      for (final app in groups[k]!) {
        flatIndices[app.id] = flat++;
      }
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: keys.length,
      itemBuilder: (context, index) {
        final letter = keys[index];
        final items = groups[letter]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
              child: Text(
                letter,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 700),
                  ],
                ),
              ),
            ),
            for (final app in items)
              Material(
                color: selectedIndex == flatIndices[app.id]
                    ? scheme.primary.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  mouseCursor: data.linkCursor,
                  onTap: () => data.onLaunch(app.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        SizedBox.square(
                          dimension: 30,
                          child: data.buildIcon(context, app.id),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        if (data.isRunning(app.id))
                          _RunningIndicatorBar(
                            color: scheme.primary,
                            focused: data.isFocused(app.id),
                          ),
                        const SizedBox(width: 6),
                        IconButtonM3E(
                          icon: Icon(
                            pinnedSet.contains(app.id)
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            size: 16,
                          ),
                          tooltip: pinnedSet.contains(app.id)
                              ? 'Unpin app'
                              : 'Pin app',
                          semanticLabel: pinnedSet.contains(app.id)
                              ? 'Unpin app'
                              : 'Pin app',
                          variant: IconButtonM3EVariant.standard,
                          size: IconButtonM3ESize.xs,
                          shape: IconButtonM3EShapeVariant.round,
                          isSelected: pinnedSet.contains(app.id),
                          onPressed: () => onTogglePin(app.id),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

List<Widget> _tileMenuChildren({
  required LauncherApplication app,
  required bool pinned,
  required VoidCallback onLaunch,
  required VoidCallback onTogglePin,
}) {
  return shellMenu('material_you_app_menu', <Widget>[
    MenuItemButton(
      leadingIcon: const Icon(Icons.open_in_new_rounded, size: 18),
      onPressed: onLaunch,
      child: Text('Open ${app.name}'),
    ),
    MenuItemButton(
      leadingIcon: Icon(
        pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
        size: 18,
      ),
      onPressed: onTogglePin,
      child: Text(pinned ? 'Unpin' : 'Pin to top'),
    ),
  ]);
}

ThemeData _ensureM3ETheme(ThemeData theme) {
  if (theme.extension<M3ETheme>() != null) return theme;
  return withM3ETheme(theme);
}
