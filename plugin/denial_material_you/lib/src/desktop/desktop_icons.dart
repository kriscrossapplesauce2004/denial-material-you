import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/drops.dart';
import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/state.dart' show denialBridgeProvider;
import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, HardwareKeyboard, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_catalog.dart';
import '../apps/app_menu.dart';
import '../apps/file_types.dart';
import '../color/theme.dart';
import '../widgets/app_icon_disc.dart';
import '../widgets/expressive_shape.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'desktop_items.dart';

typedef _Action = ({String label, IconData icon, VoidCallback run});

/// Apps, files and folders on the desktop.
///
/// Shaking the pointer over one brings up what can be done with it, worked
/// out here from the file's type: nothing leaves the computer.
class DesktopIcons extends ConsumerStatefulWidget {
  const DesktopIcons({
    required this.services,
    required this.monitorId,
    required this.taken,
    required this.onAddWidgets,
    this.enabled = true,
    super.key,
  });

  final ShellServices services;
  final int monitorId;

  /// Where the widgets and the clock are.
  final List<Rect> taken;
  final VoidCallback onAddWidgets;

  /// False while widgets are being edited.
  final bool enabled;

  @override
  ConsumerState<DesktopIcons> createState() => _DesktopIconsState();
}

class _DesktopIconsState extends ConsumerState<DesktopIcons> {
  static const _doubleClick = Duration(milliseconds: 400);

  final _menu = MenuController();
  final _wiggle = WiggleDetector();
  final _selected = <String>{};

  DesktopGrid _grid = DesktopGrid(Size.zero);
  Map<String, DesktopCell> _cells = const {};
  Map<String, DesktopItem> _items = const {};
  Map<String, LaunchableApplication> _apps = const {};

  String? _lastTap;
  Duration _lastTapAt = Duration.zero;
  Duration _pressedAt = Duration.zero;

  /// What the menu is about; empty for the desktop itself.
  List<DesktopItem> _menuFor = const [];
  DesktopCell? _menuCell;

  /// Read once per opening: the build runs far more often.
  String _menuAbout = '';
  List<String> _templates = const [];

  // A drag of the selection.
  String? _dragged;
  Offset _travel = Offset.zero;
  Offset _pointer = Offset.zero;
  DesktopCell? _over;

  // The rubber band.
  Offset? _bandFrom;
  Offset? _bandTo;

  // The wiggle bar.
  ({Rect at, List<DesktopItem> items})? _bar;
  Timer? _barLeaves;
  var _onBar = false;

  String? _renaming;
  String? _open;

  /// The open folder is shrinking back into its icon.
  var _shutting = false;
  Timer? _shut;
  final _folderSheet = GlobalKey();

  DesktopItemsController get _controller =>
      ref.read(desktopItemsProvider.notifier);

  @override
  void dispose() {
    _barLeaves?.cancel();
    _shut?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(DesktopIcons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _selected.clear();
      _bar = null;
      _open = null;
      _shutting = false;
      _shut?.cancel();
      _renaming = null;
      _dragged = null;
      _bandFrom = _bandTo = null;
    }
  }

  DesktopItem? _itemAt(Offset point) {
    for (final MapEntry(:key, :value) in _cells.entries) {
      if (_grid.rectOf(value).contains(point)) return _items[key];
    }
    return null;
  }

  /// [item], or everything selected when it is part of that.
  List<DesktopItem> _with(DesktopItem item) => _selected.contains(item.id)
      ? [for (final id in _selected) ?_items[id]]
      : [item];

  String _labelOf(DesktopItem item) => switch (item) {
    DesktopFile() => item.label,
    DesktopAppIcon() => _apps[item.appId]?.name ?? 'App',
    DesktopAppFolder() => item.name,
  };

  void _activate(DesktopItem item) {
    setState(() {
      _selected.clear();
      _bar = null;
    });
    switch (item) {
      case DesktopFile():
        _controller.open(item);
      case DesktopAppIcon():
        _launch(item.appId);
      case DesktopAppFolder():
        _shut?.cancel();
        setState(() {
          _shutting = false;
          _open = item.id;
        });
    }
  }

  void _launch(String appId) => unawaited(
    widget.services.launchApplication(appId, monitorId: widget.monitorId),
  );

  void _tap(DesktopItem item, PointerDeviceKind? kind) {
    // A finger opens at once, as on a phone; a mouse picks first.
    if (kind == PointerDeviceKind.touch) return _activate(item);
    if (_lastTap == item.id && _pressedAt - _lastTapAt < _doubleClick) {
      _lastTap = null;
      return _activate(item);
    }
    _lastTap = item.id;
    _lastTapAt = _pressedAt;
    final adding =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isShiftPressed;
    setState(() {
      _bar = null;
      if (!adding) {
        _selected
          ..clear()
          ..add(item.id);
      } else if (!_selected.remove(item.id)) {
        _selected.add(item.id);
      }
    });
  }

  void _openMenu(Offset at) {
    final item = _itemAt(at);
    setState(() {
      _bar = null;
      _menuCell = _grid.cellAt(at);
      if (item == null) {
        _selected.clear();
        _menuFor = const [];
      } else {
        if (!_selected.contains(item.id)) {
          _selected
            ..clear()
            ..add(item.id);
        }
        _menuFor = _with(item);
      }
      switch (_menuFor) {
        case []:
          _templates = _controller.templates;
        case [final DesktopFile file]:
          _menuAbout = fileSummary(file.path, directory: file.directory);
      }
    });
    // The menu takes its entries from this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _menu.open(position: at);
    });
  }

  // Dragging.

  void _dragStart(DesktopItem item, Offset at) {
    setState(() {
      _bar = null;
      if (!_selected.contains(item.id)) {
        _selected
          ..clear()
          ..add(item.id);
      }
      _dragged = item.id;
      _travel = Offset.zero;
      _pointer = at;
    });
  }

  void _dragUpdate(Offset at) {
    if (_dragged == null) return;
    setState(() {
      _travel += at - _pointer;
      _pointer = at;
      _over = _grid.cellAt(at);
    });
  }

  void _dragEnd() {
    final id = _dragged;
    final over = _over;
    final items = [for (final id in _selected) ?_items[id]];
    setState(() {
      _dragged = null;
      _over = null;
      _travel = Offset.zero;
    });
    final from = id == null ? null : _cells[id];
    if (over == null || from == null || over == from) return;
    final target = _targetAt(over);
    final files = items.whereType<DesktopFile>().toList();
    if (target is DesktopFile && target.directory && files.isNotEmpty) {
      unawaited(_controller.moveInto(target, files));
      return;
    }
    if (items.singleOrNull case DesktopAppIcon(:final appId)
        when target is DesktopAppIcon || target is DesktopAppFolder) {
      _controller.combine(appId, target!, over);
      return;
    }
    final used = {
      for (final MapEntry(:key, :value) in _cells.entries)
        if (!_selected.contains(key)) value,
    };
    final next = <String, DesktopCell>{};
    for (final item in items) {
      final cell = _cells[item.id];
      if (cell == null) continue;
      final wanted = (
        column: math.max(0, cell.column + over.column - from.column),
        row: math.max(0, cell.row + over.row - from.row),
      );
      final free = _grid.nearestFree(wanted, used, widget.taken);
      if (free == null) continue;
      used.add(free);
      // An arrival put somewhere is one to keep.
      if (item is DesktopFile && item.landed != null) {
        unawaited(_controller.keep(item, cell: free));
      } else {
        next[item.id] = free;
      }
    }
    if (next.isNotEmpty) _controller.place(next);
  }

  /// What a drag would drop into, other than what is being dragged.
  DesktopItem? _targetAt(DesktopCell? cell) {
    if (cell == null) return null;
    for (final MapEntry(:key, :value) in _cells.entries) {
      if (value == cell && !_selected.contains(key)) return _items[key];
    }
    return null;
  }

  bool _takes(DesktopItem? target) {
    final items = [for (final id in _selected) ?_items[id]];
    return switch (target) {
      DesktopFile(directory: true) => items.any((i) => i is DesktopFile),
      DesktopAppIcon() ||
      DesktopAppFolder() => items.singleOrNull is DesktopAppIcon,
      _ => false,
    };
  }

  // The wiggle bar.

  void _hover(PointerHoverEvent event) {
    if ((_open != null && !_shutting) || _renaming != null || _menu.isOpen) return;
    if (_onBar || !_wiggle.add(event.localPosition.dx, event.timeStamp)) {
      return;
    }
    final item = _itemAt(event.localPosition);
    setState(
      () => _bar = (
        // Beside what it is about, never over it.
        at: item == null
            ? Rect.fromCircle(center: event.localPosition, radius: 16)
            : _grid.rectOf(_cells[item.id]!),
        items: item == null ? const [] : _with(item),
      ),
    );
    _armBar();
  }

  void _armBar() {
    _barLeaves?.cancel();
    _barLeaves = Timer(const Duration(milliseconds: 2600), () {
      if (mounted && !_onBar) setState(() => _bar = null);
    });
  }

  // What can be done.

  List<_Action> _actionsFor(List<DesktopItem> items, Offset at) {
    final files = items.whereType<DesktopFile>().toList();
    if (items.isEmpty) {
      return [
        (
          label: 'Tidy up',
          icon: Icons.auto_awesome_mosaic_rounded,
          run: _controller.tidy,
        ),
        (
          label: 'New folder',
          icon: Icons.create_new_folder_rounded,
          run: () => _newFolder(_grid.cellAt(at)),
        ),
        (
          label: 'Wallpaper',
          icon: Icons.wallpaper_rounded,
          run: _pickWallpaper,
        ),
      ];
    }
    if (items.length > 1) {
      return [
        if (files.length > 1) ...[
          (
            label: 'Put in a folder',
            icon: Icons.create_new_folder_rounded,
            run: () => _gather(files),
          ),
          (
            label: 'Zip ${files.length} files',
            icon: Icons.folder_zip_rounded,
            run: () => unawaited(_controller.compress(files)),
          ),
          (
            label: 'Copy',
            icon: Icons.content_copy_rounded,
            run: () => unawaited(_controller.copy(files)),
          ),
        ],
      ];
    }
    final item = items.single;
    return [
      (
        label: 'Open',
        icon: Icons.open_in_new_rounded,
        run: () => _activate(item),
      ),
      if (item is DesktopFile) ...[
        if (item.landed != null)
          (
            label: 'Keep here',
            icon: Icons.push_pin_rounded,
            run: () => unawaited(_controller.keep(item, cell: _cells[item.id])),
          ),
        if (!item.directory && DesktopFileKind.canBeWallpaper(item.name))
          (
            label: 'Use as wallpaper',
            icon: Icons.wallpaper_rounded,
            run: () => _useAsWallpaper(item),
          ),
        if (!item.directory && DesktopFileKind.canExtract(item.name))
          (
            label: 'Extract',
            icon: Icons.unarchive_rounded,
            run: () => unawaited(_controller.extract(item)),
          )
        else if (item.directory)
          (
            label: 'Zip',
            icon: Icons.folder_zip_rounded,
            run: () => unawaited(_controller.compress([item])),
          ),
        (
          label: 'Copy',
          icon: Icons.content_copy_rounded,
          run: () => unawaited(_controller.copy([item])),
        ),
      ],
    ];
  }

  void _useAsWallpaper(DesktopFile file) {
    final cell = _cells[file.id];
    final box = context.findRenderObject();
    var origin = const Offset(0.5, 0.5);
    if (cell != null && box is RenderBox) {
      final at = box.localToGlobal(_grid.rectOf(cell).center);
      final screen = MediaQuery.sizeOf(context);
      origin = Offset(
        (at.dx / screen.width).clamp(0.0, 1.0),
        (at.dy / screen.height).clamp(0.0, 1.0),
      );
    }
    _controller.useAsWallpaper(file, origin);
  }

  void _pickWallpaper() =>
      unawaited(ref.read(denialBridgeProvider).openWallpaperSelector());

  Future<void> _newFolder(DesktopCell? cell) async {
    final name = await _controller.newFolder(cell: cell);
    if (name != null && mounted) setState(() => _renaming = 'file:$name');
  }

  Future<void> _gather(List<DesktopFile> files) async {
    final name = await _controller.gather(files, cell: _cells[files.first.id]);
    if (name != null && mounted) setState(() => _renaming = 'file:$name');
  }

  Future<void> _newFile(DesktopCell? cell, [String? template]) async {
    final name = await _controller.newFile(template: template, cell: cell);
    if (name != null && mounted) setState(() => _renaming = 'file:$name');
  }

  /// Puts the icons in order from the top right. New arrivals stay below.
  Future<void> _sort(DesktopSort by) async {
    final items = await _controller.sorted(by);
    if (mounted) _controller.place(_grid.place(items, const {}, widget.taken));
  }

  void _copyPath(List<DesktopFile> files) => unawaited(
    Clipboard.setData(
      ClipboardData(text: [for (final file in files) file.path].join('\n')),
    ),
  );

  List<Widget> _menuEntries(BuildContext context) {
    final items = _menuFor;
    if (items.isEmpty) return _desktopEntries();
    final single = items.singleOrNull;
    final files = items.whereType<DesktopFile>().toList();
    return switch (single) {
      DesktopAppIcon(:final appId) => [
        AppMenuItems(
          id: appId,
          name: _labelOf(single),
          onOpen: () => _activate(single),
          onRemove: () => _controller.removeApp(appId),
        ),
      ],
      DesktopAppFolder() => [
        MenuEntry('Open', Icons.folder_open_rounded, () => _activate(single)),
        MenuEntry(
          'Rename',
          Icons.drive_file_rename_outline_rounded,
          () => setState(() => _renaming = single.id),
        ),
        const Divider(),
        MenuEntry(
          'Remove',
          Icons.remove_circle_outline_rounded,
          () => _controller.removeFolder(single),
        ),
      ],
      DesktopFile() => _fileEntries(single),
      null => _manyEntries(items, files),
    };
  }

  List<Widget> _desktopEntries() {
    final arrangement = ref.read(desktopItemsProvider).arrangement;
    final folder = _controller.folder;
    final cell = _menuCell;
    return [
      if (folder != null) ...[
        MenuEntry(
          'New folder',
          Icons.create_new_folder_outlined,
          () => _newFolder(cell),
        ),
        SubmenuButton(
          leadingIcon: const Icon(Icons.note_add_outlined, size: 18),
          menuChildren: [
            MenuEntry(
              'Text file',
              Icons.description_outlined,
              () => _newFile(cell),
            ),
            for (final path in _templates)
              MenuEntry(
                path.substring(path.lastIndexOf('/') + 1),
                Icons.insert_drive_file_outlined,
                () => _newFile(cell, path),
              ),
          ],
          child: const Text('New file'),
        ),
        MenuEntry(
          'Paste',
          Icons.content_paste_rounded,
          () => unawaited(_controller.paste(cell: cell)),
        ),
        const Divider(),
      ],
      SubmenuButton(
        leadingIcon: const Icon(Icons.sort_rounded, size: 18),
        menuChildren: [
          for (final (by, label, icon) in const [
            (DesktopSort.name, 'Name', Icons.sort_by_alpha_rounded),
            (DesktopSort.type, 'Type', Icons.category_outlined),
            (DesktopSort.newest, 'Newest first', Icons.schedule_rounded),
            (DesktopSort.size, 'Largest first', Icons.straighten_rounded),
          ])
            MenuEntry(label, icon, () => unawaited(_sort(by))),
        ],
        child: const Text('Sort by'),
      ),
      MenuEntry(
        'Tidy up icons',
        Icons.auto_awesome_mosaic_outlined,
        _controller.tidy,
      ),
      if (_items.isNotEmpty)
        MenuEntry(
          'Select all',
          Icons.select_all_rounded,
          () => setState(
            () => _selected
              ..clear()
              ..addAll(_cells.keys),
          ),
        ),
      const Divider(),
      MenuEntry('Browse widgets', Icons.widgets_outlined, widget.onAddWidgets),
      MenuEntry('Wallpaper', Icons.wallpaper_rounded, _pickWallpaper),
      MenuEntry(
        'Display settings',
        Icons.monitor_rounded,
        () => openSettingsPage(ref.read, 'display'),
      ),
      if (folder != null) ...[
        const Divider(),
        MenuEntry(
          'Open in Files',
          Icons.folder_open_rounded,
          _controller.openFolder,
        ),
        _TerminalItem(folder: folder),
      ],
      const Divider(),
      MenuEntry(
        'New downloads',
        arrangement.arrivals
            ? Icons.check_box_rounded
            : Icons.check_box_outline_blank_rounded,
        () => _controller.showArrivals(!arrangement.arrivals),
      ),
      MenuEntry(
        'Desktop icons',
        arrangement.shown
            ? Icons.check_box_rounded
            : Icons.check_box_outline_blank_rounded,
        () => _controller.show(!arrangement.shown),
      ),
    ];
  }

  List<Widget> _fileEntries(DesktopFile file) {
    final here = file.landed == null;
    return [
      MenuHeading(_menuAbout),
      MenuEntry('Open', Icons.open_in_new_rounded, () => _activate(file)),
      if (!file.directory) OpenWithItem(path: file.path),
      if (file.directory) _TerminalItem(folder: file.path),
      // What fits this kind of file; the wiggle bar offers the same.
      for (final action in _actionsFor([file], Offset.zero))
        if (action.label != 'Open' && action.label != 'Copy')
          MenuEntry(action.label, action.icon, action.run),
      const Divider(),
      MenuEntry(
        'Copy',
        Icons.content_copy_rounded,
        () => unawaited(_controller.copy([file])),
      ),
      MenuEntry(
        'Copy path',
        Icons.alternate_email_rounded,
        () => _copyPath([file]),
      ),
      if (here) ...[
        MenuEntry(
          'Duplicate',
          Icons.file_copy_outlined,
          () => unawaited(_controller.duplicate([file])),
        ),
        MenuEntry(
          'Rename',
          Icons.drive_file_rename_outline_rounded,
          () => setState(() => _renaming = file.id),
        ),
      ],
      MenuEntry(
        'Show in folder',
        Icons.folder_open_rounded,
        () => unawaited(showInFolder(ref.read, file.path)),
      ),
      const Divider(),
      if (!here)
        MenuEntry(
          'Remove',
          Icons.visibility_off_outlined,
          () => _controller.dismiss(file),
        ),
      MenuEntry(
        'Move to Trash',
        Icons.delete_outline_rounded,
        () => unawaited(_controller.trash([file])),
        destructive: true,
      ),
    ];
  }

  List<Widget> _manyEntries(List<DesktopItem> items, List<DesktopFile> files) {
    final others = [
      for (final item in items)
        if (item is! DesktopFile) item,
    ];
    return [
      MenuHeading('${items.length} selected'),
      MenuEntry('Open all', Icons.open_in_new_rounded, () {
        for (final item in items) {
          if (item is! DesktopAppFolder) _activate(item);
        }
      }),
      if (files.isNotEmpty) ...[
        for (final action in _actionsFor(items, Offset.zero))
          MenuEntry(action.label, action.icon, action.run),
        MenuEntry(
          files.length == 1 ? 'Copy path' : 'Copy paths',
          Icons.alternate_email_rounded,
          () => _copyPath(files),
        ),
      ],
      const Divider(),
      if (others.isNotEmpty)
        MenuEntry('Remove', Icons.remove_circle_outline_rounded, () {
          for (final item in others) {
            switch (item) {
              case DesktopAppIcon():
                _controller.removeApp(item.appId);
              case DesktopAppFolder():
                _controller.removeFolder(item);
              case DesktopFile():
                break;
            }
          }
        }),
      if (files.isNotEmpty)
        MenuEntry(
          files.length == 1
              ? 'Move to Trash'
              : 'Move ${files.length} files to Trash',
          Icons.delete_outline_rounded,
          () => unawaited(_controller.trash(files)),
          destructive: true,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(desktopItemsProvider);
    _apps = {
      for (final app in ref.watch(widget.services.applications)) app.id: app,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        final items = [
          for (final item in state.items)
            // An app that was removed comes back with its place if it returns.
            if (item is! DesktopAppIcon || _apps.containsKey(item.appId)) item,
        ];
        _grid = DesktopGrid(area);
        _items = {for (final item in items) item.id: item};
        _cells = _grid.place(items, state.arrangement.cells, widget.taken);
        _selected.removeWhere((id) => !_items.containsKey(id));
        final hidden = items.length - _cells.length;
        final target = _targetAt(_over);
        final opened = switch (_items[_open]) {
          final DesktopAppFolder folder => folder,
          _ => null,
        };
        final bar = _bar;
        final actions = bar == null
            ? const <_Action>[]
            : _actionsFor(bar.items, bar.at.center);
        return IgnorePointer(
          ignoring: !widget.enabled,
          child: AnimatedOpacity(
            opacity: widget.enabled ? 1 : 0.35,
            duration: const Duration(milliseconds: 150),
            child: ShellMenuAnchor(
              debugLabel: 'Desktop menu',
              controller: _menu,
              menuChildren: _menuEntries(context),
              builder: (context, _, _) => ApplicationDropTarget(
                mimeTypes: const ['text/uri-list'],
                onDrop: (drop) => unawaited(_controller.copyHere(drop.uris)),
                builder: (context, dropping) => Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (event) => _pressedAt = event.timeStamp,
                  onPointerHover: _hover,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(child: _background(dropping)),
                      if (_dragged != null && _over != null)
                        _landingSpot(context, target),
                      for (final MapEntry(key: id, value: cell)
                          in _cells.entries)
                        if (!(_dragged != null && _selected.contains(id)))
                          _placed(_items[id]!, cell, target),
                      // Whatever is held is over the rest.
                      if (_dragged != null)
                        for (final id in _selected)
                          if (_cells[id] case final cell?)
                            _placed(_items[id]!, cell, null),
                      if (_bandFrom != null && _bandTo != null) _band(context),
                      if (hidden > 0)
                        Positioned(
                          left: 0,
                          bottom: 0,
                          child: _Pill(
                            text: '$hidden more',
                            onTap: _controller.openFolder,
                          ),
                        ),
                      if (state.notice case final notice?)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Center(child: _Pill(text: notice)),
                        ),
                      if (bar != null && actions.isNotEmpty)
                        _wiggleBar(area, bar.at, actions),
                      if (opened != null) _folder(opened, area),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _background(bool dropping) {
    final scheme = MaterialYouScope.of(context).scheme;
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        // A finger on the wallpaper is the desktop's own.
        PanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
              () => PanGestureRecognizer(
                supportedDevices: const {PointerDeviceKind.mouse},
              ),
              (pan) => pan
                ..onStart = (details) {
                  setState(() {
                    _selected.clear();
                    _bar = null;
                    _bandFrom = _bandTo = details.localPosition;
                  });
                }
                ..onUpdate = (details) {
                  setState(() {
                    _bandTo = details.localPosition;
                    final band = Rect.fromPoints(_bandFrom!, _bandTo!);
                    _selected
                      ..clear()
                      ..addAll([
                        for (final MapEntry(:key, :value) in _cells.entries)
                          if (_grid.rectOf(value).deflate(16).overlaps(band))
                            key,
                      ]);
                  });
                }
                ..onEnd = ((_) => setState(() => _bandFrom = _bandTo = null))
                ..onCancel = () => setState(() => _bandFrom = _bandTo = null),
            ),
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (tap) => tap
                ..onTap = (() => setState(() {
                  _selected.clear();
                  _bar = null;
                  _lastTap = null;
                }))
                ..onSecondaryTapUp = (d) => _openMenu(d.localPosition),
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                supportedDevices: const {PointerDeviceKind.touch},
              ),
              (press) =>
                  press.onLongPressStart = (d) => _openMenu(d.localPosition),
            ),
      },
      child: dropping
          ? DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                color: scheme.primary.withValues(alpha: 0.12),
                border: Border.all(color: scheme.primary, width: 2),
              ),
            )
          : null,
    );
  }

  Widget _landingSpot(BuildContext context, DesktopItem? target) {
    if (_takes(target)) return const SizedBox.shrink();
    final scheme = MaterialYouScope.of(context).scheme;
    return Positioned.fromRect(
      rect: _grid.rectOf(_over!).deflate(6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: scheme.primary, width: 2),
        ),
      ),
    );
  }

  Widget _band(BuildContext context) {
    final scheme = MaterialYouScope.of(context).scheme;
    return Positioned.fromRect(
      rect: Rect.fromPoints(_bandFrom!, _bandTo!),
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _placed(DesktopItem item, DesktopCell cell, DesktopItem? target) {
    final held = _dragged != null && _selected.contains(item.id);
    final rect = _grid.rectOf(cell);
    final renaming = _renaming == item.id;
    return AnimatedPositioned(
      key: ValueKey(item.id),
      duration: held || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      left: rect.left + (held ? _travel.dx : 0),
      top: rect.top + (held ? _travel.dy : 0),
      width: rect.width,
      height: rect.height,
      child: IgnorePointer(
        // The gesture stays with it; the pointer looks for what is under it.
        ignoring: held && item.id != _dragged,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: renaming
              ? const {}
              : {
                  TapGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer
                      >(
                        TapGestureRecognizer.new,
                        (tap) => tap
                          ..onTapUp = ((d) => _tap(item, d.kind))
                          ..onSecondaryTapUp = (d) =>
                              _openMenu(_local(d.globalPosition)),
                      ),
                  PanGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        PanGestureRecognizer
                      >(
                        () => PanGestureRecognizer(
                          supportedDevices: const {
                            PointerDeviceKind.mouse,
                            PointerDeviceKind.trackpad,
                            PointerDeviceKind.stylus,
                          },
                        ),
                        (pan) => pan
                          ..onStart = ((d) =>
                              _dragStart(item, _local(d.globalPosition)))
                          ..onUpdate = ((d) =>
                              _dragUpdate(_local(d.globalPosition)))
                          ..onEnd = ((_) => _dragEnd())
                          ..onCancel = _dragCancel,
                      ),
                  // A finger holds first: let go in place it is the menu,
                  // moved it is a drag. The same as Android's home screen.
                  LongPressGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        LongPressGestureRecognizer
                      >(
                        () => LongPressGestureRecognizer(
                          supportedDevices: const {PointerDeviceKind.touch},
                        ),
                        (press) => press
                          ..onLongPressStart = ((d) =>
                              _dragStart(item, _local(d.globalPosition)))
                          ..onLongPressMoveUpdate = ((d) =>
                              _dragUpdate(_local(d.globalPosition)))
                          ..onLongPressEnd = ((d) {
                            final moved = _travel.distance > 12;
                            if (!moved) _over = null;
                            _dragEnd();
                            if (!moved) _openMenu(_local(d.globalPosition));
                          })
                          ..onLongPressCancel = _dragCancel,
                      ),
                },
          child: Semantics(
            button: true,
            selected: _selected.contains(item.id),
            label: _labelOf(item),
            onTap: () => _activate(item),
            child: DesktopIconTile(
              label: _labelOf(item),
              icon: _iconOf(item),
              selected: _selected.contains(item.id),
              held: held,
              inviting:
                  target != null && target.id == item.id && _takes(target),
              landed: item is DesktopFile && item.landed != null,
              left: item is DesktopFile && item.landed != null
                  ? stayLeft(
                      item.landed!,
                      DateTime.now(),
                      DesktopItemsController.stay,
                    )
                  : 1,
              editor: renaming
                  ? _NameEditor(
                      name: item is DesktopFile ? item.name : _labelOf(item),
                      whole: item is! DesktopFile || item.directory,
                      onDone: (name) async {
                        if (name == null ||
                            name.trim().isEmpty ||
                            await _controller.rename(item, name)) {
                          if (mounted) setState(() => _renaming = null);
                        }
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  void _dragCancel() {
    if (_dragged == null) return;
    setState(() {
      _dragged = null;
      _over = null;
      _travel = Offset.zero;
    });
  }

  Offset _local(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);

  Widget _appIcon(String appId, double size) {
    final app = _apps[appId];
    return AppIconDisc(
      id: app?.appId ?? appId,
      size: size,
      icon: widget.services.buildApplicationIcon(context, app?.appId ?? appId),
    );
  }

  Widget _iconOf(DesktopItem item) => switch (item) {
    DesktopAppIcon() => _appIcon(item.appId, DesktopIconTile.iconSize),
    DesktopAppFolder() => _FolderFace(
      icons: [for (final app in item.apps.take(4)) _appIcon(app, 20)],
    ),
    DesktopFile() => DesktopFileIcon(
      file: item,
      shortcut: item.kind == DesktopFileKind.shortcut
          ? widget.services.buildApplicationIcon(
              context,
              item.name.replaceFirst(RegExp(r'\.desktop$'), ''),
            )
          : null,
    ),
  };

  Widget _wiggleBar(Size area, Rect at, List<_Action> actions) {
    final above = at.top > 64;
    return CustomSingleChildLayout(
      key: ValueKey(at),
      delegate: _BarLayout(at, above: above),
      child: MouseRegion(
        onEnter: (_) => _onBar = true,
        onExit: (_) {
          _onBar = false;
          _wiggle.reset();
          _armBar();
        },
        child: DesktopActionBar(
          actions: actions,
          above: above,
          onDone: () => setState(() {
            _bar = null;
            _onBar = false;
          }),
        ),
      ),
    );
  }

  void _closeFolder() {
    if (_open == null || _shutting) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _open = null);
      return;
    }
    setState(() => _shutting = true);
    _shut = Timer(const Duration(milliseconds: 260), () {
      setState(() {
        _shutting = false;
        _open = null;
      });
    });
  }

  Widget _folder(DesktopAppFolder folder, Size area) {
    final sys = MaterialYouScope.of(context).sys;
    final cell = _cells[folder.id];
    final from = cell == null
        ? area.center(Offset.zero)
        : _grid.rectOf(cell).center;
    const width = 344.0;
    final rows = (folder.apps.length / 3).ceil();
    // Off the screen's edges, like the panels.
    const edge = 8.0;
    final height = math.min(area.height - 2 * edge, 76 + rows * 112.0);
    final left = math.max(
      edge,
      math.min(from.dx - width / 2, area.width - width - edge),
    );
    final top = math.max(
      edge,
      math.min(from.dy - height / 2, area.height - height - edge),
    );
    final sheet = Positioned(
                left: left,
                top: top,
                width: width,
                height: height,
                child: SpringValue(
                  key: _folderSheet,
                  from: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
                  value: _shutting ? 0 : 1,
                  spring: _shutting
                      ? LiquidSprings.growOut
                      : LiquidSprings.layout,
                  builder: (context, t, child) => Opacity(
                    // Solid well before it is done growing.
                    opacity: (t * 3).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.3 + 0.7 * t,
                      origin: from - Offset(left + width / 2, top + height / 2),
                      child: child,
                    ),
                  ),
                  // Taps between the apps don't close it.
                  child: GestureDetector(
                    onTap: () {},
                    child: Material(
                      color: sys.panel,
                      borderRadius: BorderRadius.circular(36),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 20, bottom: 12),
                            child: _GroupTitle(
                              name: folder.name,
                              onRename: (name) =>
                                  unawaited(_controller.rename(folder, name)),
                            ),
                          ),
                          Expanded(
                            child: GridView.count(
                              crossAxisCount: 3,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              childAspectRatio: 104 / 108,
                              children: [
                                for (final app in folder.apps)
                                  _folderApp(app, sys.onPanel),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
    // On its way out it lets the pointer through.
    if (_shutting) {
      return Positioned.fill(
        child: IgnorePointer(child: Stack(children: [sheet])),
      );
    }
    return Positioned.fill(
      child: ShellInputRegion(
        debugLabel: 'Desktop folder',
        pointerPolicy: ShellPointerPolicy.fullScene,
        keyboardPolicy: ShellKeyboardPolicy.capture,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _closeFolder,
          child: Stack(children: [sheet]),
        ),
      ),
    );
  }

  Widget _folderApp(String appId, Color ink) {
    final name = _apps[appId]?.name ?? 'App';
    return ShellMenuAnchor(
      debugLabel: 'Desktop folder app',
      menuChildren: [
        AppMenuItems(
          id: appId,
          name: name,
          onOpen: () {
            _closeFolder();
            _launch(appId);
          },
          onRemove: () => _controller.removeApp(appId),
        ),
        MenuEntry(
          'Take out of folder',
          Icons.output_rounded,
          () => _controller.takeOut(appId),
        ),
      ],
      builder: (context, menu, _) => InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          _closeFolder();
          _launch(appId);
        },
        onLongPress: menu.open,
        onSecondaryTap: menu.open,
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              _appIcon(appId, 56),
              const SizedBox(height: 8),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Over the pointer, or under it near the top, and inside the desktop.
class _BarLayout extends SingleChildLayoutDelegate {
  const _BarLayout(this.at, {required this.above});

  final Rect at;
  final bool above;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    (at.center.dx - child.width / 2).clamp(
      0.0,
      math.max(0.0, size.width - child.width),
    ),
    (above ? at.top - child.height - 2 : at.bottom + 2).clamp(
      0.0,
      math.max(0.0, size.height - child.height),
    ),
  );

  @override
  bool shouldRelayout(_BarLayout old) => old.at != at || old.above != above;
}

/// What a wiggle brings up: one pill per action, each springing out after the
/// one before.
class DesktopActionBar extends StatelessWidget {
  const DesktopActionBar({
    required this.actions,
    required this.onDone,
    this.above = true,
    super.key,
  });

  final List<({String label, IconData icon, VoidCallback run})> actions;
  final VoidCallback onDone;
  final bool above;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: Duration(milliseconds: still ? 0 : 260 + 50 * actions.length),
      builder: (context, time, _) => Material(
        color: sys.panel.withValues(alpha: (time * 4).clamp(0.0, 1.0)),
        elevation: 6 * time,
        shape: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              for (final (index, action) in actions.indexed)
                Transform.scale(
                  scale: Curves.easeOutBack.transform(
                    ((time * (260 + 50 * actions.length) - 50 * index) / 260)
                        .clamp(0.0, 1.0),
                  ),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: index == 0
                          ? sys.onControlOn
                          : sys.onPanel,
                      backgroundColor: index == 0 ? sys.controlOn : sys.control,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () {
                      onDone();
                      action.run();
                    },
                    icon: Icon(action.icon, size: 18),
                    label: Text(action.label, maxLines: 1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One icon with its name.
class DesktopIconTile extends StatefulWidget {
  const DesktopIconTile({
    required this.label,
    required this.icon,
    this.selected = false,
    this.held = false,
    this.inviting = false,
    this.landed = false,
    this.left = 1,
    this.editor,
    super.key,
  });

  static const double iconSize = 56;

  final String label;
  final Widget icon;
  final bool selected;
  final bool held;

  /// What is being dragged would go into this one.
  final bool inviting;

  /// It came in lately and leaves again; [left] of its stay remains.
  final bool landed;
  final double left;
  final Widget? editor;

  @override
  State<DesktopIconTile> createState() => _DesktopIconTileState();
}

class _DesktopIconTileState extends State<DesktopIconTile> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = MaterialYouScope.of(context).scheme;
    final still = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.fromLTRB(4, 9, 4, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: widget.selected && !widget.held
              ? scheme.primary.withValues(alpha: 0.38)
              : _hovered
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0),
        ),
        child: Column(
          children: [
            SpringValue(
              from: widget.landed && !still ? 0 : null,
              value: widget.inviting
                  ? 1.18
                  : widget.held
                  ? 1.1
                  : 1,
              spring: LiquidSprings.bouncy,
              builder: (context, scale, child) =>
                  Transform.scale(scale: math.max(0, scale), child: child),
              child: SizedBox.square(
                dimension: DesktopIconTile.iconSize,
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    widget.icon,
                    if (widget.landed)
                      Positioned(
                        right: -6,
                        top: -6,
                        width: 22,
                        height: 22,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: CustomPaint(
                            painter: _StayPainter(
                              widget.left,
                              scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            widget.editor ??
                Text(
                  // Long names may also break before these.
                  widget.label.replaceAllMapped(
                    RegExp(r'(?<=\w)[._-]'),
                    (match) => '\u200b${match[0]}',
                  ),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    shadows: [
                      Shadow(color: Color(0xCC000000), blurRadius: 2),
                      Shadow(color: Color(0x99000000), blurRadius: 5),
                      Shadow(
                        color: Color(0x66000000),
                        blurRadius: 10,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// A group's name; a click on it changes it.
class _GroupTitle extends StatefulWidget {
  const _GroupTitle({required this.name, required this.onRename});

  final String name;
  final ValueChanged<String> onRename;

  @override
  State<_GroupTitle> createState() => _GroupTitleState();
}

class _GroupTitleState extends State<_GroupTitle> {
  var _editing = false;

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return SizedBox(
        width: 220,
        child: _NameEditor(
          name: widget.name,
          whole: true,
          onDone: (name) {
            setState(() => _editing = false);
            if (name != null) widget.onRename(name);
          },
        ),
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _editing = true),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          widget.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: MaterialYouScope.of(context).sys.onPanel),
        ),
      ),
    );
  }
}

/// A pie of the time an arrival has left.
class _StayPainter extends CustomPainter {
  const _StayPainter(this.left, this.color);

  final double left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas
      ..drawCircle(
        center,
        radius - 4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius - 6.5),
        -math.pi / 2,
        -2 * math.pi * left,
        true,
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_StayPainter old) =>
      old.left != left || old.color != color;
}

class _NameEditor extends StatefulWidget {
  const _NameEditor({
    required this.name,
    required this.whole,
    required this.onDone,
  });

  final String name;

  /// Select all of it, not only what is before the file's type.
  final bool whole;

  /// The new name, or null to leave it.
  final ValueChanged<String?> onDone;

  @override
  State<_NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends State<_NameEditor> {
  late final _text = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.name,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: switch (widget.name.lastIndexOf('.')) {
          final dot when dot > 0 && !widget.whole => dot,
          _ => widget.name.length,
        },
      ),
    ),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return ShellInputRegion(
      debugLabel: 'Desktop icon name',
      pointerPolicy: ShellPointerPolicy.fullScene,
      keyboardPolicy: ShellKeyboardPolicy.capture,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              widget.onDone(null),
        },
        child: Material(
          color: sys.panel,
          borderRadius: BorderRadius.circular(10),
          child: TextField(
            controller: _text,
            autofocus: true,
            textAlign: TextAlign.center,
            style: TextStyle(color: sys.onPanel, fontSize: 13),
            cursorColor: sys.controlOn,
            contextMenuBuilder: shellTextMenu,
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            ),
            onSubmitted: widget.onDone,
            onTapOutside: (_) => widget.onDone(_text.text),
          ),
        ),
      ),
    );
  }
}

/// A file's picture, or its type in Google's own colours.
class DesktopFileIcon extends StatelessWidget {
  const DesktopFileIcon({required this.file, this.shortcut, super.key});

  final DesktopFile file;

  /// The app's icon, for a `.desktop` file.
  final Widget? shortcut;

  @override
  Widget build(BuildContext context) {
    final look = MaterialYouScope.of(context);
    final scheme = look.scheme;
    if (shortcut case final icon?) {
      return AppIconDisc(
        id: file.path,
        size: DesktopIconTile.iconSize,
        icon: icon,
      );
    }
    if (file.kind == DesktopFileKind.folder) {
      return ExpressiveShapeBox(
        shape: ExpressiveShape.circle,
        color: scheme.primaryContainer,
        size: DesktopIconTile.iconSize,
        child: Icon(
          Icons.folder_rounded,
          size: 32,
          color: scheme.onPrimaryContainer,
        ),
      );
    }
    final (icon, color) = switch (file.kind) {
      DesktopFileKind.image => (Icons.image_rounded, const Color(0xFFD93025)),
      DesktopFileKind.video => (Icons.movie_rounded, const Color(0xFFD93025)),
      DesktopFileKind.audio => (
        Icons.music_note_rounded,
        const Color(0xFFE8710A),
      ),
      DesktopFileKind.pdf => (
        Icons.picture_as_pdf_rounded,
        const Color(0xFFD93025),
      ),
      DesktopFileKind.document => (
        Icons.article_rounded,
        const Color(0xFF1A73E8),
      ),
      DesktopFileKind.sheet => (
        Icons.table_chart_rounded,
        const Color(0xFF188038),
      ),
      DesktopFileKind.slides => (
        Icons.slideshow_rounded,
        const Color(0xFFE37400),
      ),
      DesktopFileKind.archive => (
        Icons.folder_zip_rounded,
        const Color(0xFF5F6368),
      ),
      DesktopFileKind.code => (Icons.code_rounded, const Color(0xFF9334E6)),
      _ => (Icons.insert_drive_file_rounded, const Color(0xFF5F6368)),
    };
    final plain = DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(child: Icon(icon, size: 30, color: color)),
    );
    if (file.kind != DesktopFileKind.image) return plain;
    final pixels =
        (DesktopIconTile.iconSize *
                1.5 *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image(
        image: ResizeImage(
          FileImage(File(file.path)),
          width: pixels,
          height: pixels,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => plain,
        frameBuilder: (_, child, frame, now) =>
            now || frame != null ? child : plain,
      ),
    );
  }
}

/// An Android folder: its first four apps on a tinted disc.
class _FolderFace extends StatelessWidget {
  const _FolderFace({required this.icons});

  final List<Widget> icons;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return DecoratedBox(
      decoration: BoxDecoration(color: sys.panel, shape: BoxShape.circle),
      child: Center(
        child: SizedBox.square(
          dimension: 42,
          child: Wrap(spacing: 2, runSpacing: 2, children: icons),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Material(
      color: sys.panel,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(
            text,
            style: TextStyle(
              color: sys.onPanel,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a terminal in [folder]; nothing without one installed.
class _TerminalItem extends ConsumerWidget {
  const _TerminalItem({required this.folder});

  final String folder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ProviderScope.containerOf(context).read;
    final terminal = terminalIn(ref.watch(desktopAppsProvider));
    if (terminal == null) return const SizedBox.shrink();
    return MenuEntry(
      'Open in ${terminal.name}',
      Icons.terminal_rounded,
      () => openTerminalIn(read, terminal, folder),
    );
  }
}
