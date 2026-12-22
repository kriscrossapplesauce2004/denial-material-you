import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart'
    show LongPressGestureRecognizer, TapGestureRecognizer, VelocityTracker;
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/input.dart' show KeyboardOnTap;
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/motion.dart' show Motion;
import 'package:denial_flutter_sdk/rendering.dart' show CompositedTranslation;
import 'package:denial_flutter_sdk/tokens.dart';

import '../../state/reference_shell_metrics.dart';
import '../../widgets/google/google_look.dart';
import '../../widgets/google/google_motion.dart';
import '../drawer_search.dart';
import '../home_grid_geometry.dart';
import '../quick_answer.dart';
import 'home_app_tile.dart';
import 'home_grid_page.dart' show HomeSlidingTile;
import 'home_press.dart';
import 'home_tiles.dart';
import 'launcher_icon.dart';

/// Every app, by name: those on home, folders opened, and those taken off
/// it, in a full-screen sheet that rises from the bottom as
/// [openness] goes from 0 to 1. The apps used last lead the list, and the
/// search above it stays put while the list scrolls. Pulled down from the
/// top of its list, or by its search, the sheet follows the finger until it
/// lifts, and [onDrag] and [onDragEnd] report it. A hold on an app hands it
/// to [onHold].
class HomeAppDrawer extends StatefulWidget {
  const HomeAppDrawer({
    super.key,
    required this.openness,
    required this.slots,
    required this.offHome,
    required this.columns,
    required this.onLaunch,
    required this.onHold,
    required this.onDrag,
    required this.onDragEnd,
    this.recents = const [],
    this.hiddenItems,
    this.onLaunchAction,
    this.onOpenSettings,
  });

  final Animation<double> openness;
  final List<HomeGridItem?> slots;

  /// The apps taken off home.
  final List<HomeGridItem> offHome;
  final int columns;

  /// The apps opened last, the latest first, as [applicationRecentsProvider]
  /// names them.
  final List<String> recents;

  /// The items window transitions draw in the drawer's place.
  final ValueListenable<Set<String>>? hiddenItems;

  /// Opens an app from its icon, in global coordinates.
  final void Function(HomeGridItem app, Rect iconRect) onLaunch;

  /// Runs one of an app's own shortcuts from its icon in the results.
  final void Function(HomeGridItem app, DesktopAppAction action, Rect iconRect)?
  onLaunchAction;

  /// Opens a page of Settings from its icon in the results.
  final void Function(String page, Rect iconRect)? onOpenSettings;

  /// The finger held [app], whose tile is at [tileRect], at [global]; from
  /// now on it carries the app, and the drawer no longer follows it.
  final void Function(HomeGridItem app, Rect tileRect, Offset global) onHold;

  /// Downward travel, in logical pixels.
  final ValueChanged<double> onDrag;

  /// The release's downward velocity, in logical pixels per second.
  final ValueChanged<double> onDragEnd;

  /// The search field between the status bar and the list.
  static const double searchHeight = 56;
  static const double _searchTop = 8;
  static const double _searchBottom = 12;

  /// Where the list starts, below the status bar and the search. The phone
  /// reports no safe area for its status bar, so the bar's height is added.
  static double listTopFor(EdgeInsets padding) =>
      padding.top +
      ReferenceShellMetrics.statusBarHeight +
      _searchTop +
      searchHeight +
      _searchBottom;

  @override
  State<HomeAppDrawer> createState() => _HomeAppDrawerState();
}

class _HomeAppDrawerState extends State<HomeAppDrawer> {
  static const double _margin = 20;

  final _scroll = ScrollController();
  final _translation = ValueNotifier(Offset.zero);
  double _height = 0;
  double _listTop = 0;
  late bool _offstage;

  /// The finger that moves the list, or the sheet once it pulls.
  int? _pointer;

  /// The finger holds the sheet, and the list stays still, until it lifts:
  /// it moved down with the list at its top, came down on the search, or
  /// caught the sheet on its way.
  bool _pulling = false;
  bool _onHeader = false;
  late VelocityTracker _velocity;

  late final _physics = _SheetPullPhysics(pulling: () => _pulling);

  /// The rising sheet's own contents come up out of its ground.
  late Animation<double> _contents;

  List<HomeGridItem?>? _sortedSlots;
  List<HomeGridItem>? _sortedOffHome;
  Locale? _sortedLocale;
  List<HomeGridItem> _apps = const [];
  List<DrawerSearchEntry> _entries = const [];

  /// The last apps used, as they were when the drawer opened: opening one
  /// must not reorder the row under its own icon.
  List<HomeGridItem> _recents = const [];

  /// The tile the app now opening left from. Its twin in the other list
  /// keeps its icon.
  Key? _launched;

  final _query = TextEditingController();
  String _searched = '';
  DrawerResults _results = const DrawerResults();
  final _searchFocus = FocusNode(debugLabel: 'home-drawer-search');
  final _topHit = GlobalKey(debugLabel: 'home-drawer-top-hit');

  bool get _searching => _searched.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _offstage = widget.openness.value == 0;
    widget.openness.addListener(_syncOpenness);
    _contents = _contentsOf(widget.openness);
    _query.addListener(_queryChanged);
    _syncTranslation();
  }

  static Animation<double> _contentsOf(Animation<double> openness) =>
      openness.drive(CurveTween(curve: const Interval(0.04, 0.4)));

  void _queryChanged() {
    final query = _query.text.trim();
    if (query == _searched) {
      // The clear button follows even a query of spaces.
      setState(() {});
      return;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _searched = query;
      _results = searchDrawer(query, _entries);
    });
  }

  @override
  void didUpdateWidget(covariant HomeAppDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.openness != widget.openness) {
      oldWidget.openness.removeListener(_syncOpenness);
      widget.openness.addListener(_syncOpenness);
      _contents = _contentsOf(widget.openness);
      _offstage = widget.openness.value == 0;
      _syncTranslation();
    }
  }

  void _syncTranslation() {
    _translation.value = Offset(0, (1 - widget.openness.value) * _height);
  }

  void _syncOpenness() {
    _syncTranslation();
    final offstage = widget.openness.value == 0;
    if (offstage != _offstage && mounted) {
      // The next time it opens it starts over, with the keyboard down.
      if (offstage) {
        _searchFocus.unfocus();
        if (_query.text.isNotEmpty) _query.clear();
        if (_scroll.hasClients) _scroll.jumpTo(0);
        _launched = null;
      } else {
        _takeRecents();
      }
      setState(() => _offstage = offstage);
    }
  }

  void _takeRecents() {
    final byId = {
      for (final app in _apps)
        if (app.localApp case final local?)
          localApplicationRecentId(local.id): app
        else if (app.app case final desktop?)
          desktopApplicationRecentId(desktop.id): app,
    };
    // A short list needs no shortcut to itself.
    _recents = _apps.length <= widget.columns * 3
        ? const []
        : [for (final id in widget.recents) ?byId[id]]
              .take(widget.columns)
              .toList();
  }

  void _syncApps(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    if (identical(_sortedSlots, widget.slots) &&
        identical(_sortedOffHome, widget.offHome) &&
        _sortedLocale == locale) {
      return;
    }
    _sortedSlots = widget.slots;
    _sortedOffHome = widget.offHome;
    _sortedLocale = locale;
    _entries = [
      for (final app in [
        ...HomeGridLayout.appsIn(widget.slots),
        ...widget.offHome,
      ])
        DrawerSearchEntry(
          app,
          HomeAppTile.nameOf(context, app),
          also: [
            ...?app.app?.keywords,
            ...?app.app?.categories,
            ...?app.localApp?.categoriesFor(context),
          ],
        ),
    ]..sort((a, b) => a.name.compareTo(b.name));
    _apps = [for (final entry in _entries) entry.app];
    final installed = {for (final app in _apps) app.id};
    _recents = [
      for (final app in _recents)
        if (installed.contains(app.id)) app,
    ];
    if (_searching) _results = searchDrawer(_searched, _entries);
  }

  /// Enter opens the marked result, as a tap on it would.
  void _submit() {
    final answer = _results.answer;
    final tile = _topHit.currentContext;
    final rect = tile == null ? null : _globalRectOf(tile);
    final app = _results.apps.firstOrNull;
    if (app != null && rect != null) {
      _launch(app, ValueKey(app.id), HomeTileMetrics.iconRectIn(rect));
    } else if (answer != null) {
      Clipboard.setData(ClipboardData(text: answer.answer));
    } else if (_results.settings.firstOrNull case final page?) {
      widget.onOpenSettings?.call(
        page.id,
        Rect.fromCircle(
          center: MediaQuery.sizeOf(context).center(Offset.zero),
          radius: 28,
        ),
      );
    }
  }

  void _launch(HomeGridItem app, Key tile, Rect iconRect) {
    setState(() => _launched = tile);
    _searchFocus.unfocus();
    widget.onLaunch(app, iconRect);
  }

  void _endSearch() {
    _query.clear();
    _searchFocus.unfocus();
  }

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    widget.openness.removeListener(_syncOpenness);
    _translation.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _onHeader = event.localPosition.dy < _listTop;
    _velocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _velocity.addPosition(event.timeStamp, event.position);
    if (!_pulling &&
        // Caught on its way open or closed, the sheet follows either way.
        (widget.openness.value < 1 && event.delta.dy != 0 ||
            event.delta.dy > 0 &&
                (_onHeader ||
                    _scroll.hasClients &&
                        _scroll.position.pixels <=
                            _scroll.position.minScrollExtent))) {
      _pulling = true;
    }
    if (_pulling) widget.onDrag(event.delta.dy);
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    if (!_pulling) return;
    _pulling = false;
    widget.onDragEnd(
      event is PointerUpEvent ? _velocity.getVelocity().pixelsPerSecond.dy : 0,
    );
  }

  void _hold(HomeGridItem app, Rect tileRect, Offset global) {
    // The finger carries the app now, neither the list nor the sheet.
    _pointer = null;
    _pulling = false;
    _searchFocus.unfocus();
    widget.onHold(app, tileRect, global);
  }

  @override
  Widget build(BuildContext context) {
    final look = GoogleLook.of(context);
    final dark = look.brightness == Brightness.dark;
    final padding = MediaQuery.viewPaddingOf(context);
    _syncApps(context);
    _listTop = HomeAppDrawer.listTopFor(padding);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        if (_height != height) {
          _height = height;
          _syncTranslation();
        }
        // Closed, it paints nothing, yet a finger that pulled it down holds
        // it. The offset snaps to physical pixels, so what moves is the same
        // picture throughout.
        return Offstage(
          offstage: _offstage,
          child: CompositedTranslation(
            translation: _translation,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
            child: Semantics(
              container: true,
              label: context.l10n.homeDrawerSemantics,
              child: Listener(
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
                child: CustomPaint(
                  painter: _SheetPainter(
                    openness: widget.openness,
                    color: look.surfaceContainer,
                  ),
                  child: FadeTransition(
                    opacity: _contents,
                    child: HomePanelScope(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned.fill(
                            top: _listTop,
                            child: RepaintBoundary(
                              child: _list(context, look, padding.bottom),
                            ),
                          ),
                          // Icons leave under this edge instead of being cut.
                          Positioned(
                            left: 0,
                            right: 0,
                            top: _listTop,
                            height: 16,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      look.surfaceContainer,
                                      look.surfaceContainer.withValues(
                                        alpha: 0,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: _margin,
                            right: _margin,
                            top:
                                _listTop -
                                HomeAppDrawer._searchBottom -
                                HomeAppDrawer.searchHeight,
                            height: HomeAppDrawer.searchHeight,
                            child: _DrawerSearch(
                              controller: _query,
                              focusNode: _searchFocus,
                              look: look,
                              color: dark
                                  ? look.surfaceContainerHighest
                                  : look.surfaceBright,
                              onSubmitted: _submit,
                              onEnd: _endSearch,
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
      },
    );
  }

  Widget _list(BuildContext context, ColorScheme look, double bottom) {
    // Typing, the keyboard covers the end of the list: leave room to bring
    // it above.
    final end =
        bottom +
        72 +
        (_searching && _searchFocus.hasFocus
            ? ReferenceShellMetrics.edgePanelMaxHeight
            : 0);
    return CustomScrollView(
      controller: _scroll,
      physics: _physics,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: _searching
          ? _resultSlivers(context, look, end)
          : [
              if (_recents.isNotEmpty) ...[
                _grid(_recents, prefix: 'recent:', top: 12),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
                    child: SizedBox(
                      height: 1,
                      child: ColoredBox(color: look.outlineVariant),
                    ),
                  ),
                ),
              ],
              _grid(_apps, top: _recents.isEmpty ? 12 : 20, bottom: end),
            ],
    );
  }

  Widget _grid(
    List<HomeGridItem> apps, {
    String prefix = '',
    double top = 0,
    double bottom = 0,
    bool marked = false,
  }) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(_margin, top, _margin, bottom),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: widget.columns,
          mainAxisExtent: HomeGridLayout.minTileHeight,
          mainAxisSpacing: 18,
          crossAxisSpacing: HomeGridLayout.gridGap,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final app = apps[index];
            final key = ValueKey('$prefix${app.id}');
            final top = marked && index == 0;
            return KeyedSubtree(
              key: key,
              child: _DrawerTile(
                key: top ? _topHit : null,
                app: app,
                marked: top,
                hiddenItems: _launched == key ? widget.hiddenItems : null,
                onLaunch: (app, rect) => _launch(app, key, rect),
                onHold: _hold,
              ),
            );
          },
          childCount: apps.length,
          addRepaintBoundaries: false,
        ),
      ),
    );
  }

  List<Widget> _resultSlivers(
    BuildContext context,
    ColorScheme look,
    double end,
  ) {
    final results = _results;
    if (results.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _NoResults(query: _searched, look: look),
        ),
      ];
    }
    final rows = [
      for (final (:app, :action) in results.shortcuts)
        _ResultRow(
          key: ValueKey('shortcut:${app.id}:${action.id}'),
          look: look,
          leading: LauncherIcon.of(app),
          title: action.name,
          subtitle: HomeAppTile.nameOf(context, app),
          onTap: (rect) => widget.onLaunchAction?.call(app, action, rect),
        ),
      for (final page in results.settings)
        _ResultRow(
          key: ValueKey('settings:${page.id}'),
          look: look,
          leading: DecoratedBox(
            decoration: BoxDecoration(
              color: look.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(page.icon, size: 22, color: look.onSecondaryContainer),
          ),
          title: page.title,
          subtitle: context.l10n.settingsApplicationTitle,
          onTap: (rect) => widget.onOpenSettings?.call(page.id, rect),
        ),
    ];
    return [
      if (results.answer case final answer?)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(_margin, 12, _margin, 0),
          sliver: SliverToBoxAdapter(
            child: _AnswerCard(
              key: ValueKey(answer.answer),
              answer: answer,
              look: look,
            ),
          ),
        ),
      if (results.apps.isNotEmpty)
        _grid(
          results.apps,
          top: 12,
          bottom: rows.isEmpty ? end : 0,
          marked: true,
        ),
      if (rows.isNotEmpty)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(_margin, 16, _margin, end),
          sliver: SliverToBoxAdapter(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                children: [
                  for (final (index, row) in rows.indexed) ...[
                    if (index > 0) const SizedBox(height: 2),
                    row,
                  ],
                ],
              ),
            ),
          ),
        ),
    ];
  }
}

Rect? _globalRectOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

/// The sheet's ground. Its corners straighten as it reaches the screen's.
class _SheetPainter extends CustomPainter {
  _SheetPainter({required this.openness, required this.color})
    : super(repaint: openness);

  static const double _radius = 32;

  final Animation<double> openness;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = _radius * ((1 - openness.value) / 0.12).clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Offset.zero & size,
        topLeft: Radius.circular(radius),
        topRight: Radius.circular(radius),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.color != color || old.openness != openness;
}

/// The list's scrolling, held still while the finger pulls the sheet. A
/// list shorter than the screen still takes the drag.
class _SheetPullPhysics extends ClampingScrollPhysics {
  const _SheetPullPhysics({required this.pulling, super.parent});

  final bool Function() pulling;

  @override
  _SheetPullPhysics applyTo(ScrollPhysics? ancestor) =>
      _SheetPullPhysics(pulling: pulling, parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      pulling() ? 0 : super.applyPhysicsToUserOffset(position, offset);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => pulling() ? null : super.createBallisticSimulation(position, velocity);
}

class _DrawerTile extends StatefulWidget {
  const _DrawerTile({
    super.key,
    required this.app,
    required this.onLaunch,
    required this.onHold,
    this.marked = false,
    this.hiddenItems,
  });

  final HomeGridItem app;

  /// Enter opens this one.
  final bool marked;
  final ValueListenable<Set<String>>? hiddenItems;
  final void Function(HomeGridItem app, Rect iconRect) onLaunch;
  final void Function(HomeGridItem app, Rect tileRect, Offset global) onHold;

  @override
  State<_DrawerTile> createState() => _DrawerTileState();
}

class _DrawerTileState extends State<_DrawerTile> {
  final _pressed = ValueNotifier(false);

  @override
  void dispose() {
    _pressed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hidden = widget.hiddenItems;
    Widget card(bool iconHidden) => HomeGridItemCard(
      item: widget.app,
      allowMerge: false,
      iconHidden: iconHidden,
    );
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (tap) => tap
                ..onTapDown = ((_) => _pressed.value = true)
                ..onTapCancel = (() => _pressed.value = false)
                ..onTap = () {
                  _pressed.value = false;
                  final rect = _globalRectOf(context);
                  if (rect != null) {
                    widget.onLaunch(
                      widget.app,
                      HomeTileMetrics.iconRectIn(rect),
                    );
                  }
                },
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: HomeSlidingTile.holdDuration,
              ),
              (hold) => hold.onLongPressStart = (details) {
                final rect = _globalRectOf(context);
                if (rect != null) {
                  widget.onHold(widget.app, rect, details.globalPosition);
                }
              },
            ),
      },
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (widget.marked)
            Positioned(
              left: 0,
              right: 0,
              top: -8,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: GoogleLook.of(context).surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          HomePress(
            pressed: _pressed,
            tileHeight: HomeGridLayout.minTileHeight,
            child: hidden == null
                ? card(false)
                : ValueListenableBuilder<Set<String>>(
                    valueListenable: hidden,
                    builder: (context, hidden, _) =>
                        card(hidden.contains(widget.app.id)),
                  ),
          ),
        ],
      ),
    );
  }
}

/// A shortcut of an app or a page of Settings among the results.
class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.look,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final ColorScheme look;
  final Widget leading;
  final String title;
  final String subtitle;

  /// Gets the leading icon's place, in global coordinates.
  final ValueChanged<Rect> onTap;

  static const double _icon = 40;

  @override
  Widget build(BuildContext context) {
    final dark = look.brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Material(
        color: dark ? look.surfaceContainerHigh : look.surfaceBright,
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            final rect = _globalRectOf(context);
            if (rect == null) return;
            onTap(
              Rect.fromCircle(
                center: Offset(rect.left + 16 + _icon / 2, rect.center.dy),
                radius: _icon / 2,
              ),
            );
          },
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  SizedBox.square(dimension: _icon, child: leading),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ShellText.base.copyWith(
                            color: look.onSurface,
                            fontFamily: GoogleLook.fontOf(context),
                            fontSize: 16,
                            height: 1.25,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ShellText.base.copyWith(
                            color: look.onSurfaceVariant,
                            fontFamily: GoogleLook.fontOf(context),
                            fontSize: 13,
                            height: 1.35,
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

/// What a typed sum comes to. A tap copies it.
class _AnswerCard extends StatefulWidget {
  const _AnswerCard({super.key, required this.answer, required this.look});

  final QuickAnswer answer;
  final ColorScheme look;

  @override
  State<_AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends State<_AnswerCard> {
  bool _copied = false;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.answer.answer));
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final answer = widget.answer;
    return Semantics(
      button: true,
      label: '${answer.question} = ${answer.answer}',
      hint: 'Copy',
      excludeSemantics: true,
      child: Material(
        color: look.primaryContainer,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _copy,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        answer.question,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ShellText.base.copyWith(
                          color: look.onPrimaryContainer,
                          fontFamily: GoogleLook.fontOf(context),
                          fontSize: 14,
                          height: 1.3,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          answer.answer,
                          maxLines: 1,
                          style: ShellText.base.copyWith(
                            color: look.onPrimaryContainer,
                            fontFamily: GoogleLook.fontOf(context),
                            fontSize: 32,
                            height: 1.25,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                AnimatedSwitcher(
                  duration: Motion.scaled(const Duration(milliseconds: 150)),
                  child: Icon(
                    _copied ? Icons.check_rounded : Icons.content_copy_rounded,
                    key: ValueKey(_copied),
                    size: 24,
                    color: look.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query, required this.look});

  final String query;
  final ColorScheme look;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(48, 96, 48, 0),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: look.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'Nothing matches “$query”',
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: ShellText.base.copyWith(
              color: look.onSurfaceVariant,
              fontSize: 16,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// The search field at the top of the drawer.
class _DrawerSearch extends StatelessWidget {
  const _DrawerSearch({
    required this.controller,
    required this.focusNode,
    required this.look,
    required this.color,
    required this.onSubmitted,
    required this.onEnd,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ColorScheme look;
  final Color color;
  final VoidCallback onSubmitted;

  /// Leaves the search for the whole list.
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([focusNode, controller]),
    builder: (context, _) => _field(context),
  );

  Widget _field(BuildContext context) {
    final l10n = context.l10n;
    final hasQuery = controller.text.isNotEmpty;
    final active = hasQuery || focusNode.hasFocus;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onEnd},
      child: Semantics(
        textField: true,
        label: l10n.desktopSearchApplications,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: focusNode.requestFocus,
          child: GoogleSurface(
            color: color,
            radius: HomeAppDrawer.searchHeight / 2,
            outline: active ? look.primary : null,
            child: Row(
              children: [
                _FieldButton(
                  icon: active
                      ? Icons.arrow_back_rounded
                      : Icons.search_rounded,
                  color: look.onSurfaceVariant,
                  label: active
                      ? MaterialLocalizations.of(context).backButtonTooltip
                      : null,
                  onTap: active ? onEnd : null,
                ),
                Expanded(
                  child: Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [
                      if (!hasQuery)
                        IgnorePointer(
                          child: Text(
                            l10n.desktopSearchApplications,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ShellText.base.copyWith(
                              color: look.onSurfaceVariant,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      KeyboardOnTap(
                        focusNode: focusNode,
                        child: EditableText(
                          controller: controller,
                          focusNode: focusNode,
                          maxLines: 1,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.search,
                          onEditingComplete: () {},
                          onSubmitted: (_) => onSubmitted(),
                          style: ShellText.base.copyWith(
                            color: look.onSurface,
                            fontFamily: GoogleLook.fontOf(context),
                            fontSize: 16,
                          ),
                          cursorColor: look.primary,
                          backgroundCursorColor: look.onSurfaceVariant,
                          selectionColor: look.primary.withValues(alpha: 0.4),
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasQuery)
                  _FieldButton(
                    icon: Icons.close_rounded,
                    color: look.onSurfaceVariant,
                    label: l10n.desktopClearApplicationSearch,
                    onTap: controller.clear,
                  )
                else
                  const SizedBox(width: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldButton extends StatelessWidget {
  const _FieldButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.label,
  });

  final IconData icon;
  final Color color;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final glyph = SizedBox(
      width: 56,
      height: HomeAppDrawer.searchHeight,
      child: AnimatedSwitcher(
        duration: Motion.scaled(const Duration(milliseconds: 150)),
        child: Icon(icon, key: ValueKey(icon), size: 24, color: color),
      ),
    );
    if (onTap == null) return IgnorePointer(child: glyph);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: glyph,
      ),
    );
  }
}
