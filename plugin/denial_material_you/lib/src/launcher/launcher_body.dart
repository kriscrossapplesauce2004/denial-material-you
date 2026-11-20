import 'dart:math' as math;

import 'package:denial_flutter_sdk/launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences.dart';
import 'power_row.dart';

import '../widgets/motion.dart';

/// Search results: every word must match; names that start with the query
/// come first, then the rest in catalog order.
List<LauncherApplication> searchApplications(
  List<LauncherApplication> apps,
  String query,
) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return apps;
  final head = <LauncherApplication>[];
  final rest = <LauncherApplication>[];
  for (final app in apps) {
    final hay = '${app.name.toLowerCase()} ${app.searchableText}';
    if (!words.every(hay.contains)) continue;
    (app.name.toLowerCase().startsWith(words.first) ? head : rest).add(app);
  }
  return [...head, ...rest];
}

/// What both launcher layouts need from the host.
@immutable
class LauncherData {
  const LauncherData({
    required this.applications,
    required this.recentIds,
    required this.buildIcon,
    required this.onLaunch,
    required this.strings,
    required this.linkCursor,
    required this.textCursor,
  });

  factory LauncherData.of(LauncherContext c) => LauncherData(
    applications: c.applications,
    recentIds: c.recentApplicationIds,
    buildIcon: c.buildIcon,
    onLaunch: c.onLaunch,
    strings: c.strings,
    linkCursor: c.linkCursor,
    textCursor: c.textCursor,
  );

  final List<LauncherApplication> applications;
  final List<String> recentIds;
  final Widget Function(BuildContext, String) buildIcon;
  final ValueChanged<String> onLaunch;
  final LauncherStrings strings;
  final MouseCursor linkCursor;
  final MouseCursor textCursor;
}

/// Inset of every tile inside its grid cell. Section titles start on the
/// same edge, so labels, tiles and the search box share one left line.
const _tileInset = 4.0;

/// Search, pinned and recent apps, the full grid and the power row. The panel
/// and the full-screen launcher are this same body at two sizes.
class LauncherBody extends ConsumerStatefulWidget {
  const LauncherBody({
    required this.data,
    required this.fullScreen,
    required this.searchFocusNode,
    required this.onClose,
    required this.onToggleFullScreen,
    super.key,
  });

  final LauncherData data;
  final bool fullScreen;
  final FocusNode searchFocusNode;
  final VoidCallback onClose;
  final VoidCallback onToggleFullScreen;

  @override
  ConsumerState<LauncherBody> createState() => LauncherBodyState();
}

class LauncherBodyState extends ConsumerState<LauncherBody> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  final _selectedKey = GlobalKey();
  var _selected = 0;
  var _columns = 1;

  /// Arrow keys were used with an empty search, so the grid shows a
  /// selection too. While searching the first hit is always selected.
  var _browsing = false;
  var _lastQuery = '';

  @override
  void initState() {
    super.initState();
    _query.addListener(() {
      if (!mounted || _query.text == _lastQuery) return;
      _lastQuery = _query.text;
      setState(() {
        _selected = 0;
        _browsing = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  /// Back to a clean launcher, for the next time it opens.
  void reset() {
    _query.clear();
    setState(() {
      _selected = 0;
      _browsing = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _searching => _query.text.trim().isNotEmpty;

  List<LauncherApplication> get _results =>
      searchApplications(widget.data.applications, _query.text);

  bool get _showSelection => _searching || _browsing;

  void _move(int delta) {
    final count = _results.length;
    if (count == 0) return;
    setState(() {
      if (!_showSelection) {
        _browsing = true;
        _selected = 0;
      } else {
        final next = _selected + delta;
        // Up from the top row stays put rather than wrapping.
        if (next >= 0 && next < count) _selected = next;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: delta > 0
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        if (_query.text.isNotEmpty) {
          _query.clear();
        } else if (_browsing) {
          setState(() => _browsing = false);
        } else {
          widget.onClose();
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        final results = _results;
        if (results.isNotEmpty && _showSelection) {
          widget.data.onLaunch(
            results[_selected.clamp(0, results.length - 1)].id,
          );
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        _move(_columns);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        if (!_showSelection) return KeyEventResult.handled;
        if (_selected < _columns && !_searching) {
          setState(() => _browsing = false);
        } else {
          _move(-_columns);
        }
        return KeyEventResult.handled;
      // With text, left and right move the caret only until a hit is
      // selected by the arrows; with an empty search they browse the grid.
      case LogicalKeyboardKey.arrowRight when !_searching || _browsing:
        _move(1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft when !_searching || _browsing:
        _move(-1);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _togglePin(String id) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final pinned = [...prefs.pinnedApps];
    if (!pinned.remove(id)) pinned.add(id);
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(prefs.copyWith(pinnedApps: pinned));
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final full = widget.fullScreen;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final results = _results;
    final searching = _searching;
    final pinnedIds = ref.watch(
      materialYouPreferencesProvider.select((p) => p.pinnedApps),
    );
    final byId = {for (final a in data.applications) a.id: a};
    final pinned = [for (final id in pinnedIds) ?byId[id]];
    final pinnedSet = {for (final a in pinned) a.id};
    final recents = [
      for (final id in data.recentIds)
        if (!pinnedSet.contains(id)) ?byId[id],
    ];
    final tile = full ? 128.0 : 104.0;
    final extent = full ? 124.0 : 108.0;

    final search = SearchBar(
      controller: _query,
      focusNode: widget.searchFocusNode,
      hintText: data.strings.searchApplications,
      autoFocus: true,
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerHighest),
      constraints: BoxConstraints.tightFor(height: full ? 56 : 52),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16),
      ),
      leading: const Icon(Icons.search_rounded),
      trailing: [
        if (searching)
          IconButton(
            tooltip: data.strings.clearSearch,
            onPressed: () {
              _query.clear();
              widget.searchFocusNode.requestFocus();
            },
            icon: const Icon(Icons.close_rounded),
          ),
        IconButton(
          tooltip: full ? 'Smaller' : 'Full screen',
          onPressed: widget.onToggleFullScreen,
          icon: Icon(
            full ? Icons.close_fullscreen_rounded : Icons.open_in_full_rounded,
          ),
        ),
      ],
    );

    Widget sectionTitle(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(_tileInset, 0, _tileInset, 4),
      child: SizedBox(
        height: 24,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );

    Widget tileFor(LauncherApplication app, {bool selected = false}) =>
        _AppTile(
          key: selected ? _selectedKey : null,
          app: app,
          data: data,
          full: full,
          selected: selected,
          pinned: pinnedSet.contains(app.id),
          onTogglePin: () => _togglePin(app.id),
        );

    List<Widget> row(String label, List<LauncherApplication> apps) => [
      SliverToBoxAdapter(child: sectionTitle(label)),
      SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _columns,
          mainAxisExtent: extent,
        ),
        itemCount: apps.length,
        itemBuilder: (context, i) => tileFor(apps[i]),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
    ];

    final grid = LayoutBuilder(
      builder: (context, constraints) {
        _columns = math.max(1, (constraints.maxWidth / tile).floor());
        if (results.isEmpty) {
          return Center(
            child: Text(
              data.applications.isEmpty
                  ? data.strings.loadingApplications
                  : data.strings.noApplicationsFound,
              style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          );
        }
        final showRows = !searching;
        return CustomScrollView(
          controller: _scroll,
          scrollCacheExtent: ScrollCacheExtent.pixels(extent * 3),
          slivers: [
            if (showRows && pinned.isNotEmpty)
              ...row('Pinned', pinned.take(_columns * 2).toList()),
            if (showRows && recents.isNotEmpty)
              ...row(
                data.strings.suggestionsTitle,
                recents.take(_columns).toList(),
              ),
            if (showRows && (pinned.isNotEmpty || recents.isNotEmpty))
              SliverToBoxAdapter(child: sectionTitle('All apps')),
            SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _columns,
                mainAxisExtent: extent,
              ),
              itemCount: results.length,
              itemBuilder: (context, i) => tileFor(
                results[i],
                selected: _showSelection && i == _selected,
              ),
            ),
          ],
        );
      },
    );

    final power = Padding(
      padding: const EdgeInsets.symmetric(horizontal: _tileInset),
      child: PowerRow(onActed: widget.onClose),
    );

    return Focus(
      onKeyEvent: _key,
      skipTraversal: true,
      child: full
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    32 - _tileInset,
                    48,
                    32 - _tileInset,
                    24,
                  ),
                  child: Column(
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: search,
                      ),
                      const SizedBox(height: 32),
                      Expanded(child: grid),
                      const SizedBox(height: 12),
                      power,
                    ],
                  ),
                ),
              ),
            )
          : Padding(
              // Tiles sit [_tileInset] inside their cells, so the body is
              // that much wider and the search box that much narrower: tile
              // edges, section titles and the search box share one line.
              padding: const EdgeInsets.fromLTRB(
                16 - _tileInset,
                16,
                16 - _tileInset,
                8,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _tileInset),
                    child: search,
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: grid),
                  const Divider(
                    height: 17,
                    indent: _tileInset,
                    endIndent: _tileInset,
                  ),
                  power,
                ],
              ),
            ),
    );
  }
}

class _AppTile extends StatefulWidget {
  const _AppTile({
    required this.app,
    required this.data,
    required this.full,
    required this.pinned,
    required this.onTogglePin,
    this.selected = false,
    super.key,
  });

  final LauncherApplication app;
  final LauncherData data;
  final bool full;
  final bool selected;
  final bool pinned;
  final VoidCallback onTogglePin;

  @override
  State<_AppTile> createState() => _AppTileState();
}

class _AppTileState extends State<_AppTile> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final data = widget.data;
    final selected = widget.selected;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final icon = widget.full ? 56.0 : 48.0;
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.open_in_new_rounded),
          onPressed: () => data.onLaunch(app.id),
          child: const Text('Open'),
        ),
        MenuItemButton(
          leadingIcon: Icon(
            widget.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          ),
          onPressed: widget.onTogglePin,
          child: Text(widget.pinned ? 'Unpin' : 'Pin'),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(_tileInset),
        child: Semantics(
          button: true,
          selected: selected,
          label: data.strings.launchApplication(app.name),
          excludeSemantics: true,
          child: Squash(
            child: Material(
              color: selected ? scheme.secondaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                mouseCursor: data.linkCursor,
                onTap: () => data.onLaunch(app.id),
                onSecondaryTapUp: (details) => _menu.open(
                  position:
                      details.localPosition +
                      const Offset(_tileInset, _tileInset),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Icons keep whatever shape their app ships.
                      SizedBox.square(
                        dimension: icon,
                        child: data.buildIcon(context, app.id),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        app.name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium?.copyWith(
                          color: selected
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
