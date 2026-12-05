import 'package:denial_flutter_sdk/launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart';

import '../denial_settings.dart';
import '../preferences.dart';
import '../widgets/expressive_shape.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'launcher_math.dart';
import 'power_row.dart';

/// Filter/view tabs shown in the All Apps directory and full-screen launcher.
enum LauncherFilterTab { all, pinned, recent, az }

/// Filters and ranks [apps] by whitespace-split words in [query].
/// Start-of-name matches rank ahead of substring matches.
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
/// internals so widget tests can mount it cleanly.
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
    this.media,
    this.notifications = const <LauncherNotificationSnapshot>[],
    this.runningWindows = const <LauncherWindowSnapshot>[],
    this.now,
    this.footerSubtitle,
    this.onToggleMedia,
    this.onFocusWindow,
    this.onActivateNotification,
  });

  factory LauncherData.of(
    LauncherContext c, {
    Set<String> runningAppIds = const <String>{},
    LauncherMediaSnapshot? media,
    List<LauncherNotificationSnapshot> notifications =
        const <LauncherNotificationSnapshot>[],
    List<LauncherWindowSnapshot> runningWindows =
        const <LauncherWindowSnapshot>[],
    DateTime? now,
    String? footerSubtitle,
    VoidCallback? onToggleMedia,
    ValueChanged<int>? onFocusWindow,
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
    media: media,
    notifications: notifications,
    runningWindows: runningWindows,
    now: now,
    footerSubtitle: footerSubtitle,
    onToggleMedia: onToggleMedia,
    onFocusWindow: onFocusWindow,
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
  final LauncherMediaSnapshot? media;
  final List<LauncherNotificationSnapshot> notifications;
  final List<LauncherWindowSnapshot> runningWindows;
  final DateTime? now;
  final String? footerSubtitle;
  final VoidCallback? onToggleMedia;
  final ValueChanged<int>? onFocusWindow;
  final void Function(int notificationId, String? appId)?
  onActivateNotification;

  bool isRunning(String appId) => isAppRunning(runningAppIds, appId);
}

const List<ExpressiveShape> _tileShapes = <ExpressiveShape>[
  ExpressiveShape.cookie12,
  ExpressiveShape.square,
  ExpressiveShape.circle,
  ExpressiveShape.cookie9,
  ExpressiveShape.sunny,
];

/// Interactive contents of the Converge Material You launcher:
/// - Translucent full-pill M3 [SearchBar] with embedded circular fullscreen
///   toggle
/// - Live 2x2 contextual suggestions grid (media, notifications, running apps,
///   recent apps, Appearance)
/// - `Pinned` 5-column expressive-shape app grid with `All apps >` toggle into
///   the filterable [ButtonGroupM3E] / A–Z directory
/// - `Recent` 2x2 horizontal cards
/// - Full keyboard navigation (arrows, Enter, Escape, Tab)
/// - Converge footer with real date/summary + Settings, Lock, and expandable
///   [SpringHeight] Power strip.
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
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _allAppsDirectory = false;
  LauncherFilterTab _tab = LauncherFilterTab.all;
  int _selectedIndex = 0;
  bool _keyboardNavActive = false;

  @override
  void dispose() {
    _queryController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Clears the active search query, exits the directory view, and resets
  /// keyboard selection when the launcher re-opens.
  void reset() {
    if (_queryController.text.isEmpty &&
        !_allAppsDirectory &&
        _tab == LauncherFilterTab.all &&
        _selectedIndex == 0 &&
        !_keyboardNavActive) {
      return;
    }
    setState(() {
      _queryController.clear();
      _allAppsDirectory = false;
      _tab = LauncherFilterTab.all;
      _selectedIndex = 0;
      _keyboardNavActive = false;
    });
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
    // Denial's own Settings only; never a lookalike such as GTK Settings.
    for (final app in widget.data.applications) {
      if (isDenialSettingsId(app.id)) return app;
    }
    return null;
  }

  void _launchAt(int index, List<LauncherApplication> list) {
    if (list.isEmpty) return;
    final clamped = index.clamp(0, list.length - 1);
    widget.data.onLaunch(list[clamped].id);
  }

  void _handleSuggestionTap(LauncherSuggestionItem item) {
    switch (item.kind) {
      case LauncherSuggestionKind.media:
        widget.data.onToggleMedia?.call();
        return;
      case LauncherSuggestionKind.notification:
        if (item.notificationId != null) {
          widget.data.onActivateNotification?.call(
            item.notificationId!,
            item.appId,
          );
          return;
        }
        if (item.appId != null) widget.data.onLaunch(item.appId!);
        return;
      case LauncherSuggestionKind.runningWindow:
        if (item.windowId != null && widget.data.onFocusWindow != null) {
          widget.data.onFocusWindow!(item.windowId!);
          return;
        }
        if (item.appId != null) widget.data.onLaunch(item.appId!);
        return;
      case LauncherSuggestionKind.recentApp:
      case LauncherSuggestionKind.settings:
        if (item.appId != null) widget.data.onLaunch(item.appId!);
        return;
    }
  }

  KeyEventResult _handleKey(
    KeyEvent event,
    List<LauncherApplication> activeList, {
    required int columns,
    required bool isGrid,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (_queryController.text.isNotEmpty) {
        setState(() {
          _queryController.clear();
          _selectedIndex = 0;
          _keyboardNavActive = false;
        });
        return KeyEventResult.handled;
      }
      if (_allAppsDirectory) {
        setState(() {
          _allAppsDirectory = false;
          _selectedIndex = 0;
          _keyboardNavActive = false;
        });
        return KeyEventResult.handled;
      }
      widget.onDismissed();
      return KeyEventResult.handled;
    }
    if (activeList.isEmpty) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _keyboardNavActive = true;
        _selectedIndex = moveGridSelection(
          current: _selectedIndex,
          count: activeList.length,
          columns: isGrid ? columns : 1,
          dx: 0,
          dy: 1,
        );
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _keyboardNavActive = true;
        _selectedIndex = moveGridSelection(
          current: _selectedIndex,
          count: activeList.length,
          columns: isGrid ? columns : 1,
          dx: 0,
          dy: -1,
        );
      });
      return KeyEventResult.handled;
    }
    if (isGrid && key == LogicalKeyboardKey.arrowRight) {
      setState(() {
        _keyboardNavActive = true;
        _selectedIndex = moveGridSelection(
          current: _selectedIndex,
          count: activeList.length,
          columns: columns,
          dx: 1,
          dy: 0,
        );
      });
      return KeyEventResult.handled;
    }
    if (isGrid && key == LogicalKeyboardKey.arrowLeft) {
      setState(() {
        _keyboardNavActive = true;
        _selectedIndex = moveGridSelection(
          current: _selectedIndex,
          count: activeList.length,
          columns: columns,
          dx: -1,
          dy: 0,
        );
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _launchAt(_selectedIndex, activeList);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = _ensureM3ETheme(Theme.of(context));
    final pinnedIds = ref.watch(
      materialYouPreferencesProvider.select((p) => p.pinnedApps),
    );
    final pinnedSet = pinnedIds.toSet();

    final query = _queryController.text;
    final searching = query.trim().isNotEmpty;
    final matches = searching
        ? searchApplications(widget.data.applications, query)
        : const <LauncherApplication>[];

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
      // Recent apps have their own section; repeating them here doubled them.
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

    final List<LauncherApplication> keyboardList;
    final bool isGridNav;
    if (searching) {
      keyboardList = matches;
      isGridNav = false;
    } else if (_allAppsDirectory || widget.fullScreen) {
      switch (_tab) {
        case LauncherFilterTab.all:
          keyboardList = sortedApps;
          isGridNav = true;
        case LauncherFilterTab.pinned:
          keyboardList = pinnedApps;
          isGridNav = true;
        case LauncherFilterTab.recent:
          keyboardList = recentApps;
          isGridNav = true;
        case LauncherFilterTab.az:
          keyboardList = sortedApps;
          isGridNav = false;
      }
    } else {
      keyboardList = pinnedShelf;
      isGridNav = true;
    }

    if (_selectedIndex >= keyboardList.length && keyboardList.isNotEmpty) {
      _selectedIndex = keyboardList.length - 1;
    } else if (keyboardList.isEmpty) {
      _selectedIndex = 0;
    }

    return Theme(
      data: theme,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = (constraints.maxWidth - 28).clamp(
            240.0,
            double.infinity,
          );
          final columns = launcherGridColumns(
            contentWidth,
            fullScreen: widget.fullScreen,
          );

          return Focus(
            onKeyEvent: (_, event) => _handleKey(
              event,
              keyboardList,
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
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: _buildSearchHeader(
                              context,
                              searching: searching,
                            ),
                          ),
                        )
                      : _buildSearchHeader(context, searching: searching),
                ),
                Expanded(
                  child: _withRail(
                    context,
                    settingsApp: settingsApp,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.fullScreen ? 24 : 14,
                      ),
                      child: searching
                          ? _buildSearchResults(context, matches, pinnedSet)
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
        },
      ),
    );
  }

  Widget _buildSearchHeader(BuildContext context, {required bool searching}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final onToggleFullScreen = widget.onToggleFullScreen;
    final hint = widget.data.strings.searchApplications.trim().isNotEmpty
        ? widget.data.strings.searchApplications
        : 'Search apps, people, settings';

    return SearchBar(
      focusNode: widget.searchFocusNode,
      controller: _queryController,
      hintText: hint,
      constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
      elevation: const WidgetStatePropertyAll<double>(0),
      backgroundColor: WidgetStatePropertyAll<Color>(
        scheme.surfaceContainerHigh.withValues(alpha: dark ? 0.56 : 0.80),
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
      onChanged: (_) => setState(() {
        _selectedIndex = 0;
        _keyboardNavActive = false;
      }),
      onSubmitted: (_) {
        final matches = searchApplications(
          widget.data.applications,
          _queryController.text,
        );
        _launchAt(_selectedIndex, matches);
      },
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
              onPressed: () => setState(() {
                _queryController.clear();
                _selectedIndex = 0;
                _keyboardNavActive = false;
              }),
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
      padding: const EdgeInsets.only(top: 6, bottom: 12),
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
                _selectedIndex = 0;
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
          _AppGrid(
            apps: pinnedShelf,
            columns: columns,
            fullScreen: false,
            data: widget.data,
            pinnedSet: pinnedSet,
            selectedIndex: _keyboardNavActive ? _selectedIndex : null,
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

  /// Full screen: a Material 3 Expressive navigation rail down the left picks
  /// the view, with Settings as its FAB. The popup keeps its button group.
  Widget _withRail(
    BuildContext context, {
    required LauncherApplication? settingsApp,
    required Widget child,
  }) {
    if (!widget.fullScreen) return child;
    const tabs = <(LauncherFilterTab, String, IconData, IconData)>[
      (LauncherFilterTab.all, 'All', Icons.apps_outlined, Icons.apps_rounded),
      (
        LauncherFilterTab.pinned,
        'Pinned',
        Icons.push_pin_outlined,
        Icons.push_pin_rounded,
      ),
      (
        LauncherFilterTab.recent,
        'Recent',
        Icons.history_rounded,
        Icons.history_rounded,
      ),
      (
        LauncherFilterTab.az,
        'A–Z',
        Icons.sort_by_alpha_rounded,
        Icons.sort_by_alpha_rounded,
      ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        NavigationRailM3E(
          type: NavigationRailM3EType.alwaysCollapse,
          background: Colors.transparent,
          selectedIndex: _tab.index,
          fab: settingsApp == null
              ? null
              : NavigationRailM3EFabSlot(
                  icon: const Icon(Icons.settings_rounded),
                  label: 'Settings',
                  tooltip: 'Settings',
                  kind: FabM3EKind.tertiary,
                  onPressed: () => widget.data.onLaunch(settingsApp.id),
                ),
          sections: <NavigationRailM3ESection>[
            NavigationRailM3ESection(
              destinations: <NavigationRailM3EDestination>[
                for (final t in tabs)
                  NavigationRailM3EDestination(
                    icon: Icon(t.$3),
                    selectedIcon: Icon(t.$4),
                    label: t.$2,
                  ),
              ],
            ),
          ],
          onDestinationSelected: (index) {
            final tab = tabs[index].$1;
            if (_tab == tab && !_allAppsDirectory) return;
            setState(() {
              _tab = tab;
              _allAppsDirectory = false;
              _selectedIndex = 0;
              _keyboardNavActive = false;
            });
          },
        ),
        Expanded(child: child),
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

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1020),
        child: ListView(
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
            _buildDirectoryTabBody(
              context,
              columns: columns,
              fullScreen: true,
              pinnedApps: pinnedApps,
              recentApps: recentApps,
              sortedApps: sortedApps,
              pinnedSet: pinnedSet,
              shrinkWrap: true,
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
        ),
      ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 4),
        _SectionHeaderRow(
          label: 'All apps',
          trailing: Squash(
            scaleX: 0.06,
            scaleY: 0.08,
            child: ButtonM3E(
              style: ButtonM3EStyle.tonal,
              size: ButtonM3ESize.xs,
              icon: const Icon(Icons.arrow_back_rounded, size: 15),
              onPressed: () => setState(() {
                _allAppsDirectory = false;
                _tab = LauncherFilterTab.all;
                _selectedIndex = 0;
              }),
              label: const Text('Back'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildFilterBar(context),
        const SizedBox(height: 8),
        Expanded(
          child: _buildDirectoryTabBody(
            context,
            columns: columns,
            fullScreen: widget.fullScreen,
            pinnedApps: pinnedApps,
            recentApps: recentApps,
            sortedApps: sortedApps,
            pinnedSet: pinnedSet,
            shrinkWrap: false,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterBar(BuildContext context) {
    final labels = <(LauncherFilterTab tab, String label, IconData icon)>[
      (LauncherFilterTab.all, 'All', Icons.apps_rounded),
      (LauncherFilterTab.pinned, 'Pinned', Icons.push_pin_outlined),
      (LauncherFilterTab.recent, 'Recent', Icons.history_rounded),
      (LauncherFilterTab.az, 'A–Z', Icons.sort_by_alpha_rounded),
    ];

    return Align(
      alignment: widget.fullScreen ? Alignment.center : Alignment.centerLeft,
      child: ButtonGroupM3E(
        type: ButtonGroupM3EType.connected,
        shape: ButtonGroupM3EShape.round,
        size: ButtonGroupM3ESize.xs,
        style: ButtonM3EStyle.tonal,
        density: ButtonGroupM3EDensity.compact,
        selection: true,
        selectedIndex: _tab.index,
        overflow: ButtonGroupM3EOverflow.scroll,
        actions: <ButtonGroupM3EAction>[
          for (final item in labels)
            ButtonGroupM3EAction(
              label: Text(item.$2),
              icon: Icon(item.$3, size: 15),
              selected: _tab == item.$1,
              onPressed: () {
                if (_tab == item.$1) return;
                setState(() {
                  _tab = item.$1;
                  _selectedIndex = 0;
                  _keyboardNavActive = false;
                });
              },
            ),
        ],
      ),
    );
  }

  Widget _buildDirectoryTabBody(
    BuildContext context, {
    required int columns,
    required bool fullScreen,
    required List<LauncherApplication> pinnedApps,
    required List<LauncherApplication> recentApps,
    required List<LauncherApplication> sortedApps,
    required Set<String> pinnedSet,
    required bool shrinkWrap,
  }) {
    if (widget.data.applications.isEmpty) {
      return _EmptyState(message: widget.data.strings.noApplicationsFound);
    }

    Widget wrapScroll(Widget child) => shrinkWrap
        ? child
        : SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.only(bottom: 12),
            child: child,
          );

    switch (_tab) {
      case LauncherFilterTab.all:
        return wrapScroll(
          _AppGrid(
            apps: sortedApps,
            columns: columns,
            fullScreen: fullScreen,
            data: widget.data,
            pinnedSet: pinnedSet,
            selectedIndex: _keyboardNavActive ? _selectedIndex : null,
            onTogglePin: _togglePin,
          ),
        );
      case LauncherFilterTab.pinned:
        if (pinnedApps.isEmpty) {
          return const _EmptyState(
            message: 'Right-click or long-press an app to pin it here',
          );
        }
        return wrapScroll(
          _AppGrid(
            apps: pinnedApps,
            columns: columns,
            fullScreen: fullScreen,
            data: widget.data,
            pinnedSet: pinnedSet,
            selectedIndex: _keyboardNavActive ? _selectedIndex : null,
            onTogglePin: _togglePin,
          ),
        );
      case LauncherFilterTab.recent:
        if (recentApps.isEmpty) {
          return const _EmptyState(
            message: 'Apps you launch appear here for quick access',
          );
        }
        return wrapScroll(
          _AppGrid(
            apps: recentApps,
            columns: columns,
            fullScreen: fullScreen,
            data: widget.data,
            pinnedSet: pinnedSet,
            selectedIndex: _keyboardNavActive ? _selectedIndex : null,
            onTogglePin: _togglePin,
          ),
        );
      case LauncherFilterTab.az:
        return _AlphabetDirectory(
          apps: sortedApps,
          scrollController: shrinkWrap ? null : _scrollController,
          shrinkWrap: shrinkWrap,
          data: widget.data,
          pinnedSet: pinnedSet,
          selectedIndex: _keyboardNavActive ? _selectedIndex : null,
          onTogglePin: _togglePin,
        );
    }
  }

  Widget _buildSearchResults(
    BuildContext context,
    List<LauncherApplication> matches,
    Set<String> pinnedSet,
  ) {
    if (matches.isEmpty) {
      return _EmptyState(message: widget.data.strings.noApplicationsFound);
    }

    final list = ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      itemCount: matches.length,
      separatorBuilder: (_, _) => const SizedBox(height: 2),
      itemBuilder: (context, index) {
        final app = matches[index];
        return _LauncherRowTile(
          app: app,
          data: widget.data,
          pinned: pinnedSet.contains(app.id),
          running: widget.data.isRunning(app.id),
          selected: index == _selectedIndex,
          onLaunch: () => widget.data.onLaunch(app.id),
          onTogglePin: () => _togglePin(app.id),
        );
      },
    );

    if (!widget.fullScreen) return list;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: list,
      ),
    );
  }

  void _togglePin(String appId) {
    final prefs = ref.read(materialYouPreferencesProvider);
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(
          prefs.copyWith(
            pinnedApps: togglePinnedAppIds(prefs.pinnedApps, appId),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: SizedBox(
        height: 30,
        child: Row(
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurface,
                fontVariations: const <FontVariation>[
                  FontVariation('wght', 650),
                ],
              ),
            ),
            const Spacer(),
            ?trailing,
          ],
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
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final rowItems = items.sublist(i, (i + columns).clamp(0, items.length));
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 6));
      rows.add(
        Row(
          children: <Widget>[
            for (var c = 0; c < columns; c++) ...<Widget>[
              if (c > 0) const SizedBox(width: 6),
              Expanded(
                child: c < rowItems.length
                    ? _SuggestionPillCard(
                        item: rowItems[c],
                        data: data,
                        onTap: () => onTapItem(rowItems[c]),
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

class _SuggestionPillCard extends StatelessWidget {
  const _SuggestionPillCard({
    required this.item,
    required this.data,
    required this.onTap,
  });

  final LauncherSuggestionItem item;
  final LauncherData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;

    return Squash(
      scaleX: 0.03,
      scaleY: 0.05,
      child: Material(
        color: scheme.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
        // A soft fill with no outline, as in the mockup.
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          mouseCursor: data.linkCursor,
          borderRadius: BorderRadius.circular(16),
          hoverColor: scheme.onSurface.withValues(alpha: 0.10),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: <Widget>[
                  _buildLeadingBadge(context),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurface,
                            fontVariations: const <FontVariation>[
                              FontVariation('wght', 640),
                            ],
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontVariations: const <FontVariation>[
                              FontVariation('wght', 460),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingBadge(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (item.kind) {
      case LauncherSuggestionKind.media:
        return ExpressiveShapeBox(
          shape: ExpressiveShape.circle,
          size: 32,
          color: scheme.primaryContainer,
          child: Center(
            child: Icon(
              item.playing
                  ? Icons.graphic_eq_rounded
                  : Icons.play_arrow_rounded,
              size: 17,
              color: scheme.onPrimaryContainer,
            ),
          ),
        );
      case LauncherSuggestionKind.notification:
        return ExpressiveShapeBox(
          shape: ExpressiveShape.cookie9,
          size: 32,
          color: scheme.tertiaryContainer,
          child: Center(
            child: Icon(
              Icons.notifications_active_rounded,
              size: 16,
              color: scheme.onTertiaryContainer,
            ),
          ),
        );
      case LauncherSuggestionKind.runningWindow:
      case LauncherSuggestionKind.recentApp:
        final appId = item.appId;
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: scheme.secondaryContainer.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(5),
          child: appId != null
              ? data.buildIcon(context, appId)
              : Icon(
                  Icons.apps_rounded,
                  size: 16,
                  color: scheme.onSecondaryContainer,
                ),
        );
      case LauncherSuggestionKind.settings:
        return ExpressiveShapeBox(
          shape: ExpressiveShape.cookie12,
          size: 32,
          color: scheme.secondaryContainer,
          child: Center(
            child: Icon(
              Icons.palette_outlined,
              size: 17,
              color: scheme.onSecondaryContainer,
            ),
          ),
        );
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _AppGrid extends StatelessWidget {
  const _AppGrid({
    required this.apps,
    required this.columns,
    required this.fullScreen,
    required this.data,
    required this.pinnedSet,
    required this.onTogglePin,
    this.selectedIndex,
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
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: fullScreen ? 8 : 2,
        crossAxisSpacing: fullScreen ? 8 : 2,
        childAspectRatio: 0.94,
        mainAxisExtent: fullScreen ? launcherFullScreenTileHeight : null,
      ),
      itemCount: apps.length,
      itemBuilder: (context, index) {
        final app = apps[index];
        return _LauncherGridTile(
          app: app,
          data: data,
          fullScreen: fullScreen,
          pinned: pinnedSet.contains(app.id),
          running: data.isRunning(app.id),
          selected: selectedIndex == index,
          onLaunch: () => data.onLaunch(app.id),
          onTogglePin: () => onTogglePin(app.id),
        );
      },
    );
  }
}

class _LauncherGridTile extends StatefulWidget {
  const _LauncherGridTile({
    required this.app,
    required this.data,
    required this.fullScreen,
    required this.pinned,
    required this.running,
    required this.selected,
    required this.onLaunch,
    required this.onTogglePin,
  });

  final LauncherApplication app;
  final LauncherData data;
  final bool fullScreen;
  final bool pinned;
  final bool running;
  final bool selected;
  final VoidCallback onLaunch;
  final VoidCallback onTogglePin;

  @override
  State<_LauncherGridTile> createState() => _LauncherGridTileState();
}

class _LauncherGridTileState extends State<_LauncherGridTile> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shapeIdx = launcherShapeIndexForId(widget.app.id);
    final shape = _tileShapes[shapeIdx];
    final badgeSize = widget.fullScreen ? 62.0 : 50.0;
    final badgeColor = _badgeTintForIndex(scheme, shapeIdx);

    return Semantics(
      label: widget.data.strings.launchApplication(widget.app.name),
      child: MenuAnchor(
        controller: _menuController,
        menuChildren: _tileMenuChildren(
          app: widget.app,
          pinned: widget.pinned,
          onLaunch: widget.onLaunch,
          onTogglePin: widget.onTogglePin,
        ),
        child: Squash(
          scaleX: 0.06,
          scaleY: 0.08,
          child: Material(
            color: widget.selected
                ? scheme.secondaryContainer.withValues(alpha: 0.45)
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: widget.selected
                  ? BorderSide(color: scheme.primary, width: 1.5)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              mouseCursor: widget.data.linkCursor,
              borderRadius: BorderRadius.circular(18),
              onTap: widget.onLaunch,
              onSecondaryTapDown: (d) =>
                  _menuController.open(position: d.localPosition),
              onLongPress: _menuController.open,
              hoverColor: scheme.onSurface.withValues(alpha: 0.09),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    ExpressiveShapeBox(
                      shape: shape,
                      size: badgeSize,
                      color: badgeColor,
                      child: Padding(
                        padding: EdgeInsets.all(widget.fullScreen ? 11 : 9),
                        child: Center(
                          child: widget.data.buildIcon(context, widget.app.id),
                        ),
                      ),
                    ),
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
                      height: 4,
                      child: widget.running
                          ? Center(
                              child: _RunningIndicatorPill(
                                color: scheme.primary,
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

Color _badgeTintForIndex(ColorScheme scheme, int index) {
  return switch (index % 5) {
    0 => scheme.primaryContainer.withValues(alpha: 0.56),
    1 => scheme.secondaryContainer.withValues(alpha: 0.62),
    2 => scheme.tertiaryContainer.withValues(alpha: 0.54),
    3 => scheme.surfaceContainerHighest.withValues(alpha: 0.68),
    _ => scheme.primaryContainer.withValues(alpha: 0.44),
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
                    ? _RecentAppCard(
                        app: slice[c],
                        data: data,
                        pinned: pinnedSet.contains(slice[c].id),
                        running: data.isRunning(slice[c].id),
                        onLaunch: () => data.onLaunch(slice[c].id),
                        onTogglePin: () => onTogglePin(slice[c].id),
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

class _RecentAppCard extends StatefulWidget {
  const _RecentAppCard({
    required this.app,
    required this.data,
    required this.pinned,
    required this.running,
    required this.onLaunch,
    required this.onTogglePin,
  });

  final LauncherApplication app;
  final LauncherData data;
  final bool pinned;
  final bool running;
  final VoidCallback onLaunch;
  final VoidCallback onTogglePin;

  @override
  State<_RecentAppCard> createState() => _RecentAppCardState();
}

class _RecentAppCardState extends State<_RecentAppCard> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = _badgeTintForIndex(
      scheme,
      launcherShapeIndexForId(widget.app.id),
    );
    final subtitle = widget.running
        ? 'Running now'
        : (widget.pinned ? 'Pinned · Recent' : 'Recently used');

    return MenuAnchor(
      controller: _menuController,
      menuChildren: _tileMenuChildren(
        app: widget.app,
        pinned: widget.pinned,
        onLaunch: widget.onLaunch,
        onTogglePin: widget.onTogglePin,
      ),
      child: Squash(
        scaleX: 0.03,
        scaleY: 0.05,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            mouseCursor: widget.data.linkCursor,
            borderRadius: BorderRadius.circular(16),
            hoverColor: scheme.onSurface.withValues(alpha: 0.09),
            onTap: widget.onLaunch,
            onSecondaryTapDown: (d) =>
                _menuController.open(position: d.localPosition),
            onLongPress: _menuController.open,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: Center(
                      child: widget.data.buildIcon(context, widget.app.id),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          widget.app.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.onSurface,
                            fontVariations: const <FontVariation>[
                              FontVariation('wght', 600),
                            ],
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontVariations: const <FontVariation>[
                              FontVariation('wght', 440),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlphabetDirectory extends StatelessWidget {
  const _AlphabetDirectory({
    required this.apps,
    required this.scrollController,
    required this.shrinkWrap,
    required this.data,
    required this.pinnedSet,
    required this.onTogglePin,
    this.selectedIndex,
  });

  final List<LauncherApplication> apps;
  final ScrollController? scrollController;
  final bool shrinkWrap;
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
    final runningFlatIndices = <String, int>{};
    var flat = 0;
    for (final k in keys) {
      for (final app in groups[k]!) {
        runningFlatIndices[app.id] = flat++;
      }
    }

    return ListView.builder(
      controller: scrollController,
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: keys.length,
      itemBuilder: (context, index) {
        final letter = keys[index];
        final items = groups[letter]!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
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
                _LauncherRowTile(
                  app: app,
                  data: data,
                  pinned: pinnedSet.contains(app.id),
                  running: data.isRunning(app.id),
                  selected: selectedIndex == runningFlatIndices[app.id],
                  onLaunch: () => data.onLaunch(app.id),
                  onTogglePin: () => onTogglePin(app.id),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LauncherRowTile extends StatefulWidget {
  const _LauncherRowTile({
    required this.app,
    required this.data,
    required this.pinned,
    required this.running,
    required this.selected,
    required this.onLaunch,
    required this.onTogglePin,
  });

  final LauncherApplication app;
  final LauncherData data;
  final bool pinned;
  final bool running;
  final bool selected;
  final VoidCallback onLaunch;
  final VoidCallback onTogglePin;

  @override
  State<_LauncherRowTile> createState() => _LauncherRowTileState();
}

class _LauncherRowTileState extends State<_LauncherRowTile> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shapeIdx = launcherShapeIndexForId(widget.app.id);

    return MenuAnchor(
      controller: _menuController,
      menuChildren: _tileMenuChildren(
        app: widget.app,
        pinned: widget.pinned,
        onLaunch: widget.onLaunch,
        onTogglePin: widget.onTogglePin,
      ),
      child: Squash(
        scaleX: 0.03,
        scaleY: 0.05,
        child: Material(
          color: widget.selected
              ? scheme.secondaryContainer.withValues(alpha: 0.72)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            mouseCursor: widget.data.linkCursor,
            borderRadius: BorderRadius.circular(14),
            onTap: widget.onLaunch,
            onSecondaryTapDown: (d) =>
                _menuController.open(position: d.localPosition),
            onLongPress: _menuController.open,
            hoverColor: scheme.onSurface.withValues(alpha: 0.09),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: <Widget>[
                  ExpressiveShapeBox(
                    shape: _tileShapes[shapeIdx],
                    size: 34,
                    color: _badgeTintForIndex(scheme, shapeIdx),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Center(
                        child: widget.data.buildIcon(context, widget.app.id),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: widget.selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
                        fontVariations: const <FontVariation>[
                          FontVariation('wght', 520),
                        ],
                      ),
                    ),
                  ),
                  if (widget.running) ...<Widget>[
                    const SizedBox(width: 8),
                    _RunningIndicatorPill(color: scheme.primary),
                  ],
                  const SizedBox(width: 4),
                  IconButtonM3E(
                    icon: Icon(
                      widget.pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      size: 16,
                    ),
                    tooltip: widget.pinned ? 'Unpin app' : 'Pin app',
                    semanticLabel: widget.pinned ? 'Unpin app' : 'Pin app',
                    variant: IconButtonM3EVariant.standard,
                    size: IconButtonM3ESize.xs,
                    shape: IconButtonM3EShapeVariant.round,
                    isSelected: widget.pinned,
                    onPressed: widget.onTogglePin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RunningIndicatorPill extends StatelessWidget {
  const _RunningIndicatorPill({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Running',
      child: Container(
        width: 10,
        height: 3.5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          boxShadow: <BoxShadow>[
            BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4),
          ],
        ),
      ),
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
