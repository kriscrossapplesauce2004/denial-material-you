import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../google/google_look.dart';
import '../../state/osk_fit.dart';
import '../symbols.dart';
import 'osk_emoji_data.dart';
import 'osk_tools.dart';

const int oskEmojiRecentLimit = 32;

/// The emoji typed last, newest first. Kept across restarts.
final oskEmojiRecentsProvider = NotifierProvider<OskEmojiRecents, List<String>>(
  OskEmojiRecents.new,
);

class OskEmojiRecents extends Notifier<List<String>> {
  OskStore get _store => ref.read(oskStoreProvider('emoji-recents.json'));

  @override
  List<String> build() {
    unawaited(_load());
    return const [];
  }

  Future<void> _load() async {
    final saved = await _store.read();
    if (!ref.mounted || saved is! List) return;
    state = {
      ...state,
      ...saved.whereType<String>().where((e) => e.length <= 32),
    }.take(oskEmojiRecentLimit).toList(growable: false);
  }

  void used(String emoji) {
    state = {emoji, ...state}.take(oskEmojiRecentLimit).toList(growable: false);
    _store.write(state);
  }
}

/// The skin tone last chosen for each emoji: the emoji in that tone.
final oskEmojiTonesProvider =
    NotifierProvider<OskEmojiTones, Map<String, String>>(OskEmojiTones.new);

class OskEmojiTones extends Notifier<Map<String, String>> {
  OskStore get _store => ref.read(oskStoreProvider('emoji-tones.json'));

  @override
  Map<String, String> build() {
    unawaited(_load());
    return const {};
  }

  Future<void> _load() async {
    final saved = await _store.read();
    if (!ref.mounted || saved is! Map) return;
    state = {
      for (final MapEntry(:key, :value) in saved.entries)
        if (key is String && value is String && value.length <= 32) key: value,
      ...state,
    };
  }

  void chose(String emoji, String toned) {
    state = {...state, emoji: toned};
    _store.write(state);
  }
}

final Set<String> _toned = oskEmojiToned.split(' ').toSet();

/// [emoji] and its five skin tones, or it alone.
List<String> oskEmojiVariants(String emoji) {
  if (!_toned.contains(emoji)) return [emoji];
  final runes = emoji.runes.toList();
  // The tone takes the place of the first sign's emoji selector.
  final rest = runes.skip(runes.length > 1 && runes[1] == 0xFE0F ? 2 : 1);
  return [
    emoji,
    for (var tone = 0x1F3FB; tone <= 0x1F3FF; tone++)
      String.fromCharCodes([runes.first, tone, ...rest]),
  ];
}

final List<(String, List<String>)> _words = [
  for (final line in oskEmojiWords.trim().split('\n'))
    if (line.split(' ') case [final emoji, ...final words]) (emoji, words),
];

/// The emoji whose words start with every word of [query], those named by
/// it exactly first.
List<String> findOskEmoji(String query, {int limit = 40}) {
  final parts = query.toLowerCase().split(' ')
    ..removeWhere((part) => part.isEmpty);
  if (parts.isEmpty) return const [];
  final found = <(int, String)>[];
  for (final (emoji, words) in _words) {
    if (!parts.every((part) => words.any((word) => word.startsWith(part)))) {
      continue;
    }
    final exact = parts.every(words.contains);
    final first = words.first.startsWith(parts.first);
    found.add((
      switch ((exact, first)) {
        // Little more than what was asked for: the cat before its moods.
        (true, true) => words.length <= parts.length + 1 ? 0 : 1,
        (true, false) => 2,
        (false, true) => 3,
        (false, false) => 4,
      },
      emoji,
    ));
  }
  return [
    for (var rank = 0; rank < 5; rank++)
      for (final (at, emoji) in found)
        if (at == rank) emoji,
  ].take(limit).toList(growable: false);
}

class _Section {
  const _Section(this.name, this.icon, this.emoji);

  final String name;
  final IconData icon;
  final List<String> emoji;
}

List<String> _split(String key) => oskEmoji[key]!.split(' ');

final List<_Section> _sections = [
  _Section('Smileys', Symbols.emojiEmotions, _split('smileys')),
  _Section('People', Symbols.emojiPeople, _split('people')),
  _Section('Nature', Symbols.emojiNature, _split('nature')),
  _Section('Food', Symbols.emojiFoodBeverage, _split('food')),
  _Section('Travel', Symbols.directionsCar, _split('travel')),
  _Section('Activities', Symbols.emojiEvents, _split('activities')),
  _Section('Objects', Symbols.emojiObjects, _split('objects')),
  _Section('Symbols', Symbols.emojiSymbols, _split('symbols')),
  _Section('Flags', Symbols.flag, _split('flags')),
];

/// Every emoji in one list, with a tab for each part of it.
class OskEmojiTray extends ConsumerStatefulWidget {
  const OskEmojiTray({required this.typing, super.key});

  final OskTyping typing;

  @override
  ConsumerState<OskEmojiTray> createState() => _OskEmojiTrayState();
}

class _OskEmojiTrayState extends ConsumerState<OskEmojiTray> {
  static const _cell = 48.0;
  static const _title = 32.0;

  final _scroll = ScrollController();
  final _tab = ValueNotifier<int>(0);

  /// What was recent when the tray opened: tapping one must not move the
  /// others from under the finger.
  late final List<_Section> _shown = [
    if (ref.read(oskEmojiRecentsProvider) case final recent
        when recent.isNotEmpty)
      _Section('Recent', Symbols.schedule, recent),
    ..._sections,
  ];
  List<double> _starts = const [];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final offset = _scroll.offset + 1;
      final index = _starts.lastIndexWhere((start) => start <= offset);
      if (index >= 0) _tab.value = index;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _tab.dispose();
    super.dispose();
  }

  void _open(int index) {
    final target = _starts[index].clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.jumpTo(target);
    _tab.value = index;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return OskTrayFrame(
      typing: widget.typing,
      trailing: OskTrayBackspace(typing: widget.typing),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: ValueListenableBuilder<int>(
              valueListenable: _tab,
              builder: (context, selected, _) => Row(
                children: [
                  OskToolButton(
                    icon: Symbols.search,
                    label: 'Search emoji',
                    onTap: widget.typing.search,
                  ),
                  for (final (index, section) in _shown.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: index == selected,
                        label: section.name,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _open(index),
                          child: Center(
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: index == selected
                                    ? scheme.secondaryContainer
                                    : null,
                              ),
                              child: Icon(
                                Symbols.when(
                                  section.icon,
                                  on: index == selected,
                                ),
                                size: 22,
                                color: index == selected
                                    ? scheme.onSecondaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = (constraints.maxWidth / _cell).floor().clamp(
                  1,
                  24,
                );
                var y = 0.0;
                _starts = [
                  for (final section in _shown)
                    () {
                      final start = y;
                      y +=
                          _title +
                          (section.emoji.length / columns).ceil() * _cell;
                      return start;
                    }(),
                ];
                return GestureDetector(
                  // Sideways to the next part, as the list goes on downward.
                  onHorizontalDragEnd: (details) {
                    final speed = details.primaryVelocity ?? 0;
                    if (speed.abs() < 200) return;
                    _open(
                      (_tab.value - speed.sign.toInt()).clamp(
                        0,
                        _shown.length - 1,
                      ),
                    );
                  },
                  child: CustomScrollView(
                    controller: _scroll,
                    slivers: [
                      for (final section in _shown) ...[
                        SliverToBoxAdapter(
                          child: Container(
                            height: _title,
                            alignment: AlignmentDirectional.centerStart,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              section.name,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                        SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                mainAxisExtent: _cell,
                              ),
                          itemCount: section.emoji.length,
                          itemBuilder: (context, index) => _EmojiCell(
                            emoji: section.emoji[index],
                            typing: widget.typing,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One emoji, in the skin tone last chosen for it. A hold offers the others,
/// and a finger that slides along them types the one it lifts from.
class _EmojiCell extends ConsumerStatefulWidget {
  const _EmojiCell({required this.emoji, required this.typing, super.key});

  final String emoji;
  final OskTyping typing;

  @override
  ConsumerState<_EmojiCell> createState() => _EmojiCellState();
}

class _EmojiCellState extends ConsumerState<_EmojiCell> {
  static const _tone = 48.0;

  final _portal = OverlayPortalController();
  final _chosen = ValueNotifier<int>(0);
  bool _pressed = false;
  late final List<String> _variants = oskEmojiVariants(widget.emoji);
  Offset _corner = Offset.zero;

  @override
  void dispose() {
    _chosen.dispose();
    super.dispose();
  }

  void _press(bool pressed) => setState(() => _pressed = pressed);

  void _type(String emoji) {
    widget.typing.type(emoji);
    ref.read(oskEmojiRecentsProvider.notifier).used(emoji);
  }

  void _follow(Offset position) =>
      _chosen.value = ((position.dx - _corner.dx - 6) / _tone).floor().clamp(
        0,
        _variants.length - 1,
      );

  void _offer(LongPressStartDetails details) {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final cell = context.findRenderObject()! as RenderBox;
    final at = cell.localToGlobal(
      Offset(cell.size.width / 2, 0),
      ancestor: overlay,
    );
    final width = _variants.length * _tone + 12;
    _corner = Offset(
      (at.dx - width / 2).clamp(8, math.max(8, overlay.size.width - width - 8)),
      at.dy - 66,
    );
    _follow(overlay.globalToLocal(details.globalPosition));
    _portal.show();
  }

  void _choose() {
    _portal.hide();
    final emoji = _variants[_chosen.value];
    ref.read(oskEmojiTonesProvider.notifier).chose(widget.emoji, emoji);
    _type(emoji);
  }

  @override
  Widget build(BuildContext context) {
    final emoji =
        ref.watch(
          oskEmojiTonesProvider.select((tones) => tones[widget.emoji]),
        ) ??
        widget.emoji;
    final toned = _variants.length > 1;
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) => Positioned(
        left: _corner.dx,
        top: _corner.dy,
        child: IgnorePointer(child: _tones(context)),
      ),
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: () => _type(emoji),
          onLongPressStart: toned ? _offer : null,
          onLongPressMoveUpdate: toned
              ? (details) => _follow(
                  (Overlay.of(context).context.findRenderObject()! as RenderBox)
                      .globalToLocal(details.globalPosition),
                )
              : null,
          onLongPressEnd: toned ? (_) => _choose() : null,
          onLongPressCancel: toned ? _portal.hide : null,
          child: AnimatedScale(
            scale: _pressed ? 1.25 : 1,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 100),
            child: Center(child: Text(emoji, style: _emojiStyle)),
          ),
        ),
      ),
    );
  }

  Widget _tones(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: scheme.surfaceBright,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: _chosen,
        builder: (context, chosen, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, emoji) in _variants.indexed)
              Container(
                width: _tone,
                height: _tone,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: index == chosen ? scheme.primaryContainer : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(emoji, style: _emojiStyle),
              ),
          ],
        ),
      ),
    );
  }
}

const _emojiStyle = TextStyle(
  // Ahead of the text fonts, which draw some of them in outline.
  fontFamily: 'Noto Color Emoji',
  fontSize: 29,
  height: 1.2,
  decoration: TextDecoration.none,
);

/// The strip while the keys spell an emoji's name: what they spelled, and
/// what it finds. The recent ones show until then.
class OskEmojiSearch extends ConsumerWidget {
  const OskEmojiSearch({required this.query, required this.typing, super.key});

  final ValueListenable<String> query;
  final OskTyping typing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = GoogleLook.of(context);
    return ValueListenableBuilder<String>(
      valueListenable: query,
      builder: (context, query, _) {
        final found = query.trim().isEmpty
            ? ref.read(oskEmojiRecentsProvider)
            : findOskEmoji(query);
        return Row(
          children: [
            OskToolButton(
              icon: Symbols.arrowBack,
              label: 'Emoji',
              onTap: () => typing.show(OskTray.emoji),
            ),
            Container(
              height: 40,
              constraints: const BoxConstraints(minWidth: 96, maxWidth: 170),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                query.isEmpty ? 'Search' : query,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: query.isEmpty
                      ? scheme.onSurfaceVariant
                      : scheme.onSurface,
                  fontSize: 16,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: found.isEmpty && query.trim().isNotEmpty
                  ? Text(
                      'No emoji found',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    )
                  : ListView.builder(
                      // A new search starts at its best answer.
                      key: ValueKey(query),
                      scrollDirection: Axis.horizontal,
                      itemExtent: 48,
                      itemCount: found.length,
                      itemBuilder: (context, index) => _EmojiCell(
                        key: ValueKey(found[index]),
                        emoji: found[index],
                        typing: typing,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
