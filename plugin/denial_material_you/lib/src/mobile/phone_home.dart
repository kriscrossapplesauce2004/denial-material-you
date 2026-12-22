import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'mobile_contracts.dart';

const _kRobotoFlex = 'RobotoFlex';
const _kSdkPackage = 'denial_flutter_sdk';

/// Fused Denial + Pixel Phone Home surface (`ROADMAP.md` §8.2):
/// - Top-left unboxed At-a-Glance (Day+Date, next `.ics` event, weather)
/// - Thumb-low multi-page grid with spring glass folders & `ShellHomeWidget`
///   spans (`2×1`, `2×2`, `4×2`)
/// - Native vs `54 px` Monochrome M3 circular medallion toggle (`themedIcons`)
/// - Stretching page-indicator dots on `LiquidSprings.stretch`
/// - `4–5` icon dock + `52 px` Liquid Glass Omnibox Search Pill
/// - Long-press page-card editor & double-tap lock
/// - Rising Liquid Glass App Drawer (`28 28 0 0` top corners, `SearchBar`,
///   pinned row, haptic A–Z thumb scrubber)
class PhoneHomeScreen extends StatefulWidget {
  const PhoneHomeScreen({
    required this.viewport,
    required this.glance,
    required this.homeApps,
    required this.dockApps,
    required this.allApps,
    this.widgets = const <MobileHomeWidgetSpec>[],
    this.folders = const <MobileAppFolder>[],
    this.pageCount = 2,
    this.themedIcons = false,
    this.onLaunchApp,
    this.onOpenOmnibox,
    this.onLockRequested,
    this.onToggleThemedIcons,
    super.key,
  });

  final MobileViewportGeometry viewport;
  final MobileGlanceData glance;
  final List<MobileAppItem> homeApps;
  final List<MobileAppItem> dockApps;
  final List<MobileAppItem> allApps;
  final List<MobileHomeWidgetSpec> widgets;
  final List<MobileAppFolder> folders;
  final int pageCount;
  final bool themedIcons;
  final ValueChanged<MobileAppItem>? onLaunchApp;
  final VoidCallback? onOpenOmnibox;
  final VoidCallback? onLockRequested;
  final VoidCallback? onToggleThemedIcons;

  @override
  State<PhoneHomeScreen> createState() => _PhoneHomeScreenState();
}

class _PhoneHomeScreenState extends State<PhoneHomeScreen> {
  int _currentPage = 0;
  bool _drawerOpen = false;
  bool _pageEditorOpen = false;
  MobileAppFolder? _openFolder;

  void _openDrawer() {
    HapticFeedback.lightImpact();
    setState(() {
      _drawerOpen = true;
      _pageEditorOpen = false;
      _openFolder = null;
    });
  }

  void _closeDrawer() {
    setState(() => _drawerOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final layout = computeHomeGridLayout(
      viewport: widget.viewport,
      widgets: [
        for (final w in widget.widgets)
          HomeWidgetSlotRequest(id: w.id, span: w.span),
      ],
      iconCount: widget.homeApps.length + widget.folders.length,
    );

    final widgetById = {for (final w in widget.widgets) w.id: w};

    return SizedBox(
      width: widget.viewport.width,
      height: widget.viewport.height,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onDoubleTap: () {
          if (!_drawerOpen && !_pageEditorOpen && _openFolder == null) {
            HapticFeedback.mediumImpact();
            widget.onLockRequested?.call();
          }
        },
        onLongPress: () {
          if (!_drawerOpen && _openFolder == null) {
            HapticFeedback.mediumImpact();
            setState(() => _pageEditorOpen = !_pageEditorOpen);
          }
        },
        onVerticalDragEnd: (details) {
          final vy = details.primaryVelocity ?? 0;
          if (vy < -320 && !_drawerOpen) {
            _openDrawer();
          } else if (vy > 320 && _drawerOpen) {
            _closeDrawer();
          }
        },
        onHorizontalDragEnd: (details) {
          if (_drawerOpen || widget.pageCount <= 1) return;
          final vx = details.primaryVelocity ?? 0;
          if (vx < -240 && _currentPage < widget.pageCount - 1) {
            setState(() => _currentPage++);
          } else if (vx > 240 && _currentPage > 0) {
            setState(() => _currentPage--);
          }
        },
        child: Stack(
          children: [
            SpringValue(
              value: _pageEditorOpen ? 0.86 : 1.0,
              spring: LiquidSprings.layout,
              builder: (context, editorScale, child) => Transform.scale(
                scale: editorScale,
                alignment: Alignment.center,
                child: child,
              ),
              child: Stack(
                children: [
                  // 1. Top-left unboxed At-a-Glance
                  Positioned(
                    left: layout.glanceRect.left,
                    top: layout.glanceRect.top,
                    width: layout.glanceRect.width,
                    height: layout.glanceRect.height,
                    child: _AtAGlanceHeader(glance: widget.glance),
                  ),

                  // 2. ShellHomeWidget placements (2x1, 2x2, 4x2)
                  for (final placed in layout.widgetPlacements)
                    if (widgetById[placed.id] case final spec?)
                      Positioned(
                        left: placed.rect.left,
                        top: placed.rect.top,
                        width: placed.rect.width,
                        height: placed.rect.height,
                        child: GlassBox(
                          tier: GlassTier.panel,
                          radius: 24,
                          padding: const EdgeInsets.all(14),
                          child: spec.build(
                            context,
                            Size(placed.rect.width, placed.rect.height),
                          ),
                        ),
                      ),

                  // 3. Thumb-low folders + uniform app icon grid (zero shape stagger)
                  for (var i = 0; i < layout.iconSlots.length; i++)
                    Positioned(
                      left: layout.iconSlots[i].left,
                      top: layout.iconSlots[i].top,
                      width: layout.iconSlots[i].width,
                      height: layout.iconSlots[i].height,
                      child: i < widget.folders.length
                          ? _HomeFolderIcon(
                              folder: widget.folders[i],
                              themedIcons: widget.themedIcons,
                              onTap: () => setState(
                                () => _openFolder = widget.folders[i],
                              ),
                            )
                          : _HomeAppTile(
                              app: widget.homeApps[i - widget.folders.length],
                              themedIcons: widget.themedIcons,
                              onTap: () => widget.onLaunchApp?.call(
                                widget.homeApps[i - widget.folders.length],
                              ),
                            ),
                    ),

                  // 4. Stretching page-indicator dots
                  Positioned(
                    left: layout.pageIndicatorRect.left,
                    top: layout.pageIndicatorRect.top,
                    width: layout.pageIndicatorRect.width,
                    height: layout.pageIndicatorRect.height,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var p = 0; p < widget.pageCount; p++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: SpringValue(
                              value: p == _currentPage ? 1.0 : 0.0,
                              spring: LiquidSprings.stretch,
                              builder: (context, t, _) {
                                final w =
                                    MobileHomeMetrics.pageIndicatorDotWidth(t);
                                return Container(
                                  width: w,
                                  height: MobileHomeMetrics.dotHeight,
                                  decoration: BoxDecoration(
                                    color: p == _currentPage
                                        ? scheme.primary
                                        : scheme.onSurface.withValues(
                                            alpha: 0.35,
                                          ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 5. Persistent 4-5 icon dock
                  Positioned(
                    left: layout.dockRect.left,
                    top: layout.dockRect.top,
                    width: layout.dockRect.width,
                    height: layout.dockRect.height,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final app in widget.dockApps.take(5))
                          _HomeAppTile(
                            app: app,
                            themedIcons: widget.themedIcons,
                            showLabel: false,
                            onTap: () => widget.onLaunchApp?.call(app),
                          ),
                      ],
                    ),
                  ),

                  // 6. 52 px Liquid Glass Omnibox Search Pill
                  Positioned(
                    left: layout.searchPillRect.left,
                    top: layout.searchPillRect.top,
                    width: layout.searchPillRect.width,
                    height: layout.searchPillRect.height,
                    child: Squash(
                      scaleX: 0.02,
                      scaleY: 0.04,
                      child: GestureDetector(
                        onTap: widget.onOpenOmnibox,
                        child: GlassBox(
                          tier: GlassTier.pill,
                          radius: 26,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Row(
                            children: [
                              Icon(
                                Symbols.search,
                                size: 20,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Search apps, files, clipboard…',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: _kRobotoFlex,
                                    package: _kSdkPackage,
                                    fontSize: 14,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Icon(
                                Symbols.apps,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 7. Page-card editor footer controls
            if (_pageEditorOpen)
              Positioned(
                left: 20,
                right: 20,
                bottom: widget.viewport.safeBottom + 16,
                child: GlassBox(
                  tier: GlassTier.panel,
                  radius: 24,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GlassSurfaceCard(
                        radius: 999,
                        selected: widget.themedIcons,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onTap: widget.onToggleThemedIcons,
                        child: Text(
                          widget.themedIcons ? 'Themed Icons' : 'Native Icons',
                          style: TextStyle(
                            fontFamily: _kRobotoFlex,
                            package: _kSdkPackage,
                            fontSize: 12,
                            color: widget.themedIcons
                                ? scheme.onSecondaryContainer
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                      GlassSurfaceCard(
                        radius: 999,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        onTap: () => setState(() => _pageEditorOpen = false),
                        child: Text(
                          'Done',
                          style: TextStyle(
                            fontFamily: _kRobotoFlex,
                            package: _kSdkPackage,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // 8. Spring-opening glass folder overlay
            if (_openFolder case final folder?)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _openFolder = null),
                  child: Center(
                    child: SpringValue(
                      from: 0.72,
                      value: 1.0,
                      spring: LiquidSprings.growIn,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: GestureDetector(
                        onTap: () {},
                        child: SizedBox(
                          width: 288,
                          child: GlassBox(
                            tier: GlassTier.panel,
                            radius: 28,
                            shadow: true,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  folder.name,
                                  style: TextStyle(
                                    fontFamily: _kRobotoFlex,
                                    package: _kSdkPackage,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: [
                                    for (final app in folder.apps)
                                      _HomeAppTile(
                                        app: app,
                                        themedIcons: widget.themedIcons,
                                        onTap: () {
                                          setState(() => _openFolder = null);
                                          widget.onLaunchApp?.call(app);
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // 9. Rising Liquid Glass App Drawer (28 28 0 0 top corners)
            SpringValue(
              value: _drawerOpen ? 0.0 : widget.viewport.height,
              spring: LiquidSprings.slide,
              builder: (context, dy, child) {
                if (!_drawerOpen && dy >= widget.viewport.height - 1) {
                  return const SizedBox.shrink();
                }
                return Positioned(
                  left: 0,
                  right: 0,
                  top: dy + widget.viewport.safeTop,
                  height: widget.viewport.height - widget.viewport.safeTop,
                  child: child!,
                );
              },
              child: LiquidGlassAppDrawer(
                apps: widget.allApps,
                themedIcons: widget.themedIcons,
                onLaunchApp: (app) {
                  _closeDrawer();
                  widget.onLaunchApp?.call(app);
                },
                onClose: _closeDrawer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AtAGlanceHeader extends StatelessWidget {
  const _AtAGlanceHeader({required this.glance});

  final MobileGlanceData glance;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const shadow = [
      Shadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 1)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          glance.dayDateLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: _kRobotoFlex,
            package: _kSdkPackage,
            fontSize: 22,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
            shadows: shadow,
          ),
        ),
        if (glance.nextEventTitle != null || glance.weatherSummary != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                if (glance.nextEventTitle != null)
                  glance.nextEventTiming != null
                      ? '${glance.nextEventTitle} · ${glance.nextEventTiming}'
                      : glance.nextEventTitle!,
                if (glance.weatherSummary != null) glance.weatherSummary!,
              ].join('   '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: _kRobotoFlex,
                package: _kSdkPackage,
                fontSize: 13,
                color: scheme.onSurface.withValues(alpha: 0.88),
                shadows: shadow,
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeAppTile extends StatelessWidget {
  const _HomeAppTile({
    required this.app,
    required this.themedIcons,
    this.showLabel = true,
    this.onTap,
  });

  final MobileAppItem app;
  final bool themedIcons;
  final bool showLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final iconWidget = themedIcons
        ? Container(
            width: MobileHomeMetrics.themedMedallionDiameter,
            height: MobileHomeMetrics.themedMedallionDiameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.secondaryContainer.withValues(alpha: 0.82),
              border: Border.all(
                color: tokens.glassRimHairline.withValues(alpha: 0.7),
                width: 0.75,
              ),
            ),
            child: Icon(app.icon, size: 26, color: scheme.primary),
          )
        : Container(
            width: MobileHomeMetrics.themedMedallionDiameter,
            height: MobileHomeMetrics.themedMedallionDiameter,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: tokens.glassTileFill,
              border: Border.all(
                color: tokens.glassRimHairline.withValues(alpha: 0.55),
                width: 0.75,
              ),
            ),
            child: Icon(app.icon, size: 28, color: scheme.onSurface),
          );

    return Squash(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            iconWidget,
            if (app.running)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Container(
                  width: 8,
                  height: 3,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            if (showLabel)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  app.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: 11,
                    color: scheme.onSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeFolderIcon extends StatelessWidget {
  const _HomeFolderIcon({
    required this.folder,
    required this.themedIcons,
    this.onTap,
  });

  final MobileAppFolder folder;
  final bool themedIcons;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    return Squash(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: MobileHomeMetrics.themedMedallionDiameter,
              height: MobileHomeMetrics.themedMedallionDiameter,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: themedIcons ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: themedIcons ? null : BorderRadius.circular(16),
                color: tokens.glassCardFill,
                border: Border.all(color: tokens.glassRimHairline, width: 0.75),
              ),
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final app in folder.apps.take(4))
                    Icon(
                      app.icon,
                      size: 14,
                      color: themedIcons ? scheme.primary : scheme.onSurface,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              folder.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: _kRobotoFlex,
                package: _kSdkPackage,
                fontSize: 11,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rising Liquid Glass App Drawer (`28 28 0 0` top corners, refractive top
/// bevel, `SearchBar`, pinned row, and haptic A–Z thumb scrubber).
class LiquidGlassAppDrawer extends StatefulWidget {
  const LiquidGlassAppDrawer({
    required this.apps,
    required this.themedIcons,
    this.onLaunchApp,
    this.onClose,
    super.key,
  });

  final List<MobileAppItem> apps;
  final bool themedIcons;
  final ValueChanged<MobileAppItem>? onLaunchApp;
  final VoidCallback? onClose;

  @override
  State<LiquidGlassAppDrawer> createState() => _LiquidGlassAppDrawerState();
}

class _LiquidGlassAppDrawerState extends State<LiquidGlassAppDrawer> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _query = '';
  String? _activeLetter;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrubTo(double localY, double trackHeight, List<MobileAppItem> sorted) {
    final letter = MobileHomeMetrics.scrubberLetterForY(localY, trackHeight);
    if (letter != _activeLetter) {
      HapticFeedback.selectionClick();
      setState(() => _activeLetter = letter);
      final idx = sorted.indexWhere(
        (a) => a.label.toUpperCase().startsWith(letter),
      );
      if (idx >= 0 && _scrollController.hasClients) {
        final targetOffset = (idx / 4).floor() * 88.0;
        _scrollController.jumpTo(
          targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final pinned = widget.apps.where((a) => a.pinned).take(5).toList();
    final filtered =
        widget.apps
            .where(
              (a) =>
                  _query.isEmpty ||
                  a.label.toLowerCase().contains(_query.toLowerCase()),
            )
            .toList()
          ..sort(
            (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
          );

    return GlassBox(
      tier: GlassTier.panel,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(MobileHomeMetrics.drawerTopCornerRadius),
      ),
      shadow: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
      child: Column(
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: Container(
              width: 42,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: tokens.glassRimHighlight,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SearchBar(
              contextMenuBuilder: shellTextMenu,
              controller: _searchController,
              hintText: 'Search apps…',
              leading: Icon(Symbols.search, color: scheme.primary),
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(tokens.glassTileFill),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (pinned.isNotEmpty && _query.isEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 82,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final app in pinned)
                    _HomeAppTile(
                      app: app,
                      themedIcons: widget.themedIcons,
                      onTap: () => widget.onLaunchApp?.call(app),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: GridView.builder(
                    controller: _scrollController,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.84,
                        ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) => _HomeAppTile(
                      app: filtered[index],
                      themedIcons: widget.themedIcons,
                      onTap: () => widget.onLaunchApp?.call(filtered[index]),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (d) => _scrubTo(
                      d.localPosition.dy,
                      constraints.maxHeight,
                      filtered,
                    ),
                    onVerticalDragUpdate: (d) => _scrubTo(
                      d.localPosition.dy,
                      constraints.maxHeight,
                      filtered,
                    ),
                    onVerticalDragEnd: (_) =>
                        setState(() => _activeLetter = null),
                    child: SizedBox(
                      width: 24,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < 26; i += 2)
                            Text(
                              String.fromCharCode(65 + i),
                              style: TextStyle(
                                fontFamily: _kRobotoFlex,
                                package: _kSdkPackage,
                                fontSize: 10,
                                fontWeight:
                                    _activeLetter == String.fromCharCode(65 + i)
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color:
                                    _activeLetter == String.fromCharCode(65 + i)
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
