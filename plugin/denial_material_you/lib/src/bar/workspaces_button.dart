import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'app_pills.dart' show ShelfAppDisc;
import 'bar_math.dart';
import 'shelf.dart' show ShelfSizesScope, ShelfUtilityButton;

/// The shelf's workspaces button: a dot for each workspace, the current one
/// stretched, the empty ones faint. A press opens [_WorkspacesPanel];
/// scrolling over it steps through the workspaces.
class WorkspacesButton extends ConsumerStatefulWidget {
  const WorkspacesButton({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<WorkspacesButton> createState() => _WorkspacesButtonState();
}

class _WorkspacesButtonState extends ConsumerState<WorkspacesButton> {
  static const _dot = 6.0;
  static const _activeDot = 16.0;
  static const _dotGap = 5.0;

  /// More workspaces than this show as "3 / 9" instead of dots.
  static const _maxDots = 6;

  final _menu = MenuController();
  var _scrolled = 0.0;
  var _lastStep = DateTime(0);

  void _scroll(PointerSignalEvent event, WorkspaceStatus status) {
    if (event is! PointerScrollEvent) return;
    _scrolled += event.scrollDelta.dy + event.scrollDelta.dx;
    final now = DateTime.now();
    if (_scrolled.abs() < 20 ||
        now.difference(_lastStep) < const Duration(milliseconds: 180)) {
      return;
    }
    final next = status.active + (_scrolled > 0 ? 1 : -1);
    _scrolled = 0;
    _lastStep = now;
    if (next < 1 || next > status.count) return;
    ShellServicesScope.of(context)
        .switchWorkspace(monitorId: widget.monitorId, workspaceId: next);
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final status = ref.watch(services.workspace(widget.monitorId));
    final dots = status.count <= _maxDots;
    final width = dots
        ? 28 + _activeDot + (status.count - 1) * (_dot + _dotGap)
        : 64.0;
    final panel = _WorkspacesPanel.widthFor(status.count);

    return Listener(
      onPointerSignal: (event) => _scroll(event, status),
      child: ShellMenuAnchor(
        controller: _menu,
        debugLabel: 'Workspaces',
        // Centred over the button.
        alignmentOffset: Offset((width - panel) / 2, -8),
        menuChildren: [
          _WorkspacesPanel(monitorId: widget.monitorId, close: _menu.close),
        ],
        builder: (context, menu, _) => ShelfUtilityButton(
          label: 'Workspaces',
          width: width,
          radius: ShelfMetrics.utilityHeight / 2,
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
          child: dots
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var id = 1; id <= status.count; id++) ...[
                      if (id > 1) const SizedBox(width: _dotGap),
                      SpringValue(
                        value: id == status.active ? _activeDot : _dot,
                        spring: LiquidSprings.layout,
                        builder: (context, w, _) => Container(
                          width: w.clamp(_dot, _activeDot),
                          height: _dot,
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: sys.onShelf.withValues(
                              alpha: id == status.active
                                  ? 1
                                  : status.occupied.contains(id)
                                  ? 0.62
                                  : 0.26,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                )
              : Text(
                  '${status.active} / ${status.count}',
                  style: TextStyle(
                    color: sys.onShelf,
                    fontSize: 14,
                    fontVariations: const [FontVariation('wght', 550)],
                  ),
                ),
        ),
      ),
    );
  }
}

/// A card for each workspace with its windows inside, live. Press a card to
/// go there, press a window to go to it, or drag a window to another card.
class _WorkspacesPanel extends ConsumerWidget {
  const _WorkspacesPanel({required this.monitorId, required this.close});

  final int monitorId;
  final VoidCallback close;

  static const _cardWidth = 168.0;
  static const _gap = 12.0;
  static const _padding = 14.0;

  static int _columns(int count) => count <= 5 ? count : (count / 2).ceil();

  static double widthFor(int count) =>
      _columns(count) * (_cardWidth + _gap) - _gap + 2 * _padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final status = ref.watch(services.workspace(monitorId));
    final screen = ref.watch(services.monitorBounds(monitorId));
    final windows = [
      for (final w in ref.watch(userAppWindowsProvider))
        if (w.monitorId == monitorId && !w.pinned) w,
    ];
    final aspect = screen == null || screen.isEmpty
        ? 16 / 9
        : (screen.width / screen.height).clamp(1.0, 2.4);

    return Padding(
      padding: const EdgeInsets.fromLTRB(_padding, 10, _padding, 6),
      child: SizedBox(
        width: widthFor(status.count) - 2 * _padding,
        child: Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (var id = 1; id <= status.count; id++)
              _WorkspaceCard(
                id: id,
                monitorId: monitorId,
                size: Size(_cardWidth, _cardWidth / aspect),
                active: id == status.active,
                windows: [
                  for (final w in windows)
                    if (w.workspaceId == id) w,
                ],
                close: close,
              ),
          ],
        ),
      ),
    );
  }
}

class _WorkspaceCard extends ConsumerStatefulWidget {
  const _WorkspaceCard({
    required this.id,
    required this.monitorId,
    required this.size,
    required this.active,
    required this.windows,
    required this.close,
  });

  final int id;
  final int monitorId;
  final Size size;
  final bool active;
  final List<DenialWindow> windows;
  final VoidCallback close;

  @override
  ConsumerState<_WorkspaceCard> createState() => _WorkspaceCardState();
}

class _WorkspaceCardState extends ConsumerState<_WorkspaceCard> {
  static const _radius = 16.0;

  /// Previews a card has room for; the last place then counts the rest.
  static const _maxShown = 4;

  void _move(DenialWindow window) => ref
      .read(denialBridgeProvider)
      .moveWindowToWorkspace(
        window,
        monitorId: widget.monitorId,
        workspaceId: widget.id,
        follow: false,
      );

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final strings = services.strings(context);
    final sys = MaterialYouScope.of(context).sys;
    final windows = widget.windows;
    final shown = windows.length > _maxShown
        ? windows.take(_maxShown - 1).toList()
        : windows;
    final rest = windows.length - shown.length;
    final cells = <Widget>[
      for (final window in shown)
        _WindowThumb(
          key: ValueKey(window.windowId),
          window: window,
          onPressed: () {
            widget.close();
            services.activateWindow(window.windowId);
          },
        ),
      if (rest > 0)
        Center(
          child: Text(
            '+$rest',
            style: TextStyle(
              color: sys.onPanel,
              fontSize: 14,
              fontVariations: const [FontVariation('wght', 550)],
            ),
          ),
        ),
    ];

    return DragTarget<DenialWindow>(
      onWillAcceptWithDetails: (d) => d.data.workspaceId != widget.id,
      onAcceptWithDetails: (d) => _move(d.data),
      builder: (context, dragged, _) {
        final lit = widget.active || dragged.isNotEmpty;
        return Semantics(
          button: true,
          selected: widget.active,
          label:
              '${strings.workspaceLabel(widget.id)}, '
              '${windows.isEmpty ? strings.workspaceEmpty : strings.workspaceOccupied}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.fromSize(
                size: widget.size,
                child: Material(
                  color: dragged.isNotEmpty
                      ? Color.lerp(sys.control, sys.controlOn, 0.28)
                      : sys.control,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(_radius),
                    side: lit
                        ? BorderSide(color: sys.controlOn, width: 2)
                        : BorderSide.none,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      widget.close();
                      if (widget.active) return;
                      services.switchWorkspace(
                        monitorId: widget.monitorId,
                        workspaceId: widget.id,
                      );
                    },
                    hoverColor: sys.onPanel.withValues(alpha: 0.08),
                    child: Padding(
                      padding: const EdgeInsets.all(9),
                      child: _grid(cells),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  strings.workspaceLabel(widget.id),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sys.onPanel.withValues(
                      alpha: widget.active ? 1 : 0.72,
                    ),
                    fontSize: 13,
                    fontVariations: [
                      FontVariation('wght', widget.active ? 600 : 450),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// One cell fills the card, two sit side by side, more make two rows.
  static Widget _grid(List<Widget> cells) {
    if (cells.isEmpty) return const SizedBox.expand();
    Widget line(List<Widget> cells) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, cell) in cells.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: cell),
        ],
      ],
    );
    if (cells.length <= 2) return line(cells);
    return Column(
      children: [
        Expanded(child: line(cells.sublist(0, 2))),
        const SizedBox(height: 6),
        Expanded(child: line(cells.sublist(2))),
      ],
    );
  }
}

/// A window in a workspace card: its live picture with the app's icon on the
/// corner. Minimised windows are dimmed.
class _WindowThumb extends StatefulWidget {
  const _WindowThumb({
    required this.window,
    required this.onPressed,
    super.key,
  });

  final DenialWindow window;
  final VoidCallback onPressed;

  @override
  State<_WindowThumb> createState() => _WindowThumbState();
}

class _WindowThumbState extends State<_WindowThumb> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final window = widget.window;
    final name = window.title.isEmpty ? window.appId : window.title;
    final thumb = Stack(
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: window.minimized ? 0.45 : 1,
            child: IgnorePointer(
              child: services.buildWindowPreview(context, window.windowId),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: ShelfSizesScope(
            sizes: const ShelfSizes.ofDisc(20),
            child: ShelfAppDisc(appId: window.appId),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        child: MouseRegion(
          cursor: services.linkCursor,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Draggable<DenialWindow>(
            data: window,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: FractionalTranslation(
              translation: const Offset(-0.5, -0.5),
              // Built in the overlay, outside the shelf's scopes.
              child: ShellServicesScope(
                services: services,
                child: ShelfSizesScope(
                  sizes: ShelfSizes.named('default'),
                  child: ShelfAppDisc(appId: window.appId),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: thumb),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onPressed,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _hovered ? sys.controlOn : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: thumb,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
