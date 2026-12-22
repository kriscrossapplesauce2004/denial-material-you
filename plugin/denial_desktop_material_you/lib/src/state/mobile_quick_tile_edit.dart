import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mobile_quick_tile_layout.dart';

/// Persisted quick-tile layout from `settings.json`, or null before the user
/// customizes the tiles.
final mobileQuickTileSavedLayoutProvider = Provider<MobileQuickTileLayout?>(
  (ref) => ref.watch(
    shellSettingsProvider.select(
      (settings) => MobileQuickTileLayout.decode(
        settings.plugins.values[MobileQuickTileLayout.settingsOptionId],
      ),
    ),
  ),
);

@immutable
class MobileQuickTileEditState {
  const MobileQuickTileEditState({
    this.layout,
    this.history = const <MobileQuickTileLayout>[],
    this.availableIds = const <String>[],
    this.registeredIds = const <String>{},
    this.defaultSpans = const <String, QuickTileSpan>{},
  });

  /// The draft, or null while nothing is being edited.
  final MobileQuickTileLayout? layout;

  /// Drafts before each change of this session, for undo.
  final List<MobileQuickTileLayout> history;

  /// The tiles this device can show, in their default order.
  final List<String> availableIds;

  /// Every tile known to the shell; saving drops the places of any other.
  final Set<String> registeredIds;

  /// The size each tile has until the user changes it.
  final Map<String, QuickTileSpan> defaultSpans;

  bool get editing => layout != null;
  bool get canUndo => history.isNotEmpty;
  List<String> get visible => layout?.visible ?? const <String>[];
  List<String> get hidden => layout?.hidden ?? const <String>[];
  Map<String, QuickTileSpan> get sizes =>
      layout?.sizes ?? const <String, QuickTileSpan>{};
}

/// Active quick-tile editing session for the mobile shade.
final mobileQuickTileEditProvider =
    NotifierProvider<MobileQuickTileEditController, MobileQuickTileEditState>(
      MobileQuickTileEditController.new,
    );

class MobileQuickTileEditController extends Notifier<MobileQuickTileEditState> {
  static const int _maximumHistory = 50;

  /// Reorders of one drag undo together.
  String? _dragging;

  @override
  MobileQuickTileEditState build() => const MobileQuickTileEditState();

  void begin({
    required List<String> availableIds,
    required Set<String> registeredIds,
    Map<String, QuickTileSpan> defaultSpans = const <String, QuickTileSpan>{},
  }) {
    _dragging = null;
    state = MobileQuickTileEditState(
      layout: MobileQuickTileLayout.resolve(
        saved: ref.read(mobileQuickTileSavedLayoutProvider),
        availableIds: availableIds,
        defaultHiddenIds: MobileQuickTileIds.defaultHidden,
        defaultSpans: defaultSpans,
      ),
      availableIds: List<String>.unmodifiable(availableIds),
      registeredIds: Set<String>.unmodifiable(registeredIds),
      defaultSpans: Map<String, QuickTileSpan>.unmodifiable(defaultSpans),
    );
  }

  /// Tiles that came or went while editing join or leave the draft.
  MobileQuickTileLayout _draft() => MobileQuickTileLayout.resolve(
    saved: state.layout,
    availableIds: state.availableIds,
    defaultHiddenIds: MobileQuickTileIds.defaultHidden,
  );

  void _change(MobileQuickTileLayout next, {bool continues = false}) {
    final current = state.layout;
    if (current == null || current == next) return;
    state = MobileQuickTileEditState(
      layout: next,
      history: continues
          ? state.history
          : List<MobileQuickTileLayout>.unmodifiable([
              ...state.history.length < _maximumHistory
                  ? state.history
                  : state.history.skip(1),
              current,
            ]),
      availableIds: state.availableIds,
      registeredIds: state.registeredIds,
      defaultSpans: state.defaultSpans,
    );
  }

  /// Moves [id] to [toIndex] among the tiles in use, while a drag holds it.
  void drag(String id, int toIndex) {
    if (!state.editing) return;
    final draft = _draft();
    final from = draft.visible.indexOf(id);
    if (from < 0) return;
    final visible = List<String>.of(draft.visible)..removeAt(from);
    final to = toIndex.clamp(0, visible.length);
    if (to == from) return;
    visible.insert(to, id);
    _change(
      MobileQuickTileLayout(
        visible: List<String>.unmodifiable(visible),
        hidden: draft.hidden,
        sizes: draft.sizes,
      ),
      continues: _dragging == id,
    );
    _dragging = id;
  }

  void endDrag() => _dragging = null;

  void add(String id) {
    if (!state.editing) return;
    final draft = _draft();
    if (draft.visible.contains(id) || !state.availableIds.contains(id)) return;
    _dragging = null;
    _change(
      MobileQuickTileLayout(
        visible: List<String>.unmodifiable([...draft.visible, id]),
        hidden: List<String>.unmodifiable(
          draft.hidden.where((other) => other != id),
        ),
        sizes: draft.sizes,
      ),
    );
  }

  void remove(String id) {
    if (!state.editing) return;
    final draft = _draft();
    if (!draft.visible.contains(id)) return;
    final continues = _dragging == id;
    _dragging = null;
    _change(
      MobileQuickTileLayout(
        visible: List<String>.unmodifiable(
          draft.visible.where((other) => other != id),
        ),
        hidden: List<String>.unmodifiable([id, ...draft.hidden]),
        sizes: draft.sizes,
      ),
      continues: continues,
    );
  }

  void resize(String id, QuickTileSpan span) {
    if (!state.editing || !MobileQuickTileLayout.userSizes.contains(span)) {
      return;
    }
    final draft = _draft();
    _dragging = null;
    _change(
      MobileQuickTileLayout(
        visible: draft.visible,
        hidden: draft.hidden,
        sizes: Map<String, QuickTileSpan>.unmodifiable({
          ...draft.sizes,
          id: span,
        }),
      ),
    );
  }

  void undo() {
    if (!state.canUndo) return;
    _dragging = null;
    state = MobileQuickTileEditState(
      layout: state.history.last,
      history: List<MobileQuickTileLayout>.unmodifiable(
        state.history.take(state.history.length - 1),
      ),
      availableIds: state.availableIds,
      registeredIds: state.registeredIds,
      defaultSpans: state.defaultSpans,
    );
  }

  /// Back to the tiles and sizes a new device starts with; undo brings the
  /// draft back.
  void reset() {
    if (!state.editing) return;
    _dragging = null;
    _change(
      MobileQuickTileLayout.resolve(
        saved: null,
        defaultSpans: state.defaultSpans,
        availableIds: state.availableIds,
        defaultHiddenIds: MobileQuickTileIds.defaultHidden,
      ),
    );
  }

  /// Leaves edit mode and keeps the draft in `settings.json`, unless nothing
  /// changed.
  void finish() {
    if (!state.editing) return;
    if (state.canUndo) {
      final draft = _draft();
      final merged = MobileQuickTileLayout.mergeForSave(
        saved: ref.read(mobileQuickTileSavedLayoutProvider),
        draftVisible: draft.visible,
        draftHidden: draft.hidden,
        draftSizes: draft.sizes,
        registeredIds: state.registeredIds,
      );
      ref
          .read(shellSettingsProvider.notifier)
          .setPluginOption(
            MobileQuickTileLayout.settingsOptionId,
            merged.encode(),
          );
    }
    _dragging = null;
    state = const MobileQuickTileEditState();
  }
}
