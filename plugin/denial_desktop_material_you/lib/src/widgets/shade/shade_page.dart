import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;

import 'package:denial_flutter_sdk/localization.dart';

import '../../state/phone_desk.dart';
import '../google/google_look.dart';
import '../google/google_motion.dart';
import 'quick_settings_tiles.dart';
import 'shade_live_scope.dart';
import 'shade_reference_geometry.dart';

/// A page lies straight on the shade, so the screen behind it must not dim.
const Color shadePageBarrier = Color(0x00000000);

/// Marks the quick settings panel, whose place its pages take. As one comes
/// in the panel makes way for it, and comes back as it leaves. While covered
/// the panel stays laid out but does not show.
class ShadePanelAnchor extends StatefulWidget {
  const ShadePanelAnchor({required this.child, super.key});

  final Widget child;

  static final List<_ShadePanelAnchorState> _anchors = [];

  /// How far each open page has come in.
  static final ValueNotifier<List<Animation<double>>> _pages = ValueNotifier(
    const [],
  );

  /// Where the panel is on the screen, in logical pixels. Null while the
  /// shade is closed, which keeps the panel built.
  static Rect? get rect {
    for (final anchor in _anchors.reversed) {
      if (!anchor._live) continue;
      final box = anchor.context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        return MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
      }
    }
    return null;
  }

  @override
  State<ShadePanelAnchor> createState() => _ShadePanelAnchorState();
}

class _ShadePanelAnchorState extends State<ShadePanelAnchor> {
  /// A closed shade keeps its pages as they were, their own scopes still
  /// live, so every scope up the tree has a say.
  bool get _live {
    var live = true;
    context.visitAncestorElements((element) {
      if (element.widget case ShadeLiveScope(live: false)) live = false;
      return live;
    });
    return live;
  }

  @override
  void initState() {
    super.initState();
    ShadePanelAnchor._anchors.add(this);
  }

  @override
  void dispose() {
    ShadePanelAnchor._anchors.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: ShadePanelAnchor._pages,
    child: widget.child,
    builder: (context, pages, child) => AnimatedBuilder(
      animation: Listenable.merge(pages),
      child: child,
      builder: (context, child) {
        final covered = pages.fold(
          0.0,
          (most, page) => math.max(most, page.value),
        );
        final ltr = Directionality.of(context) == TextDirection.ltr;
        // The panel is gone by the time the page can be read.
        return Visibility.maintain(
          visible: covered < 0.4,
          child: Opacity(
            opacity: (1 - covered * 2.5).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset((ltr ? -40 : 40) * covered, 0),
              child: child,
            ),
          ),
        );
      },
    ),
  );
}

/// Lays a page out where the quick settings panel is, or in the middle of
/// the screen when there is no panel.
class ShadePagePlace extends StatefulWidget {
  const ShadePagePlace({required this.builder, super.key});

  /// Given the panel's place in reference units.
  final Widget Function(BuildContext context, Rect? panel) builder;

  @override
  State<ShadePagePlace> createState() => _ShadePagePlaceState();
}

class _ShadePagePlaceState extends State<ShadePagePlace> {
  /// Taken once: a page must not jump when the panel under it relays out.
  /// Beside a desk the phone may be anywhere in the scene; the page counts
  /// from the phone's own corner.
  late final Rect? _panel = ShadePanelAnchor.rect?.shift(
    -(ProviderScope.containerOf(
          context,
          listen: false,
        ).read(phoneDeskProvider)?.phoneRect.topLeft ??
        Offset.zero),
  );

  /// The popup host fades a page in and out; the panel goes by the same.
  late final Animation<double> _shown =
      context.findAncestorWidgetOfExactType<FadeTransition>()?.opacity ??
      kAlwaysCompleteAnimation;

  @override
  void initState() {
    super.initState();
    final shown = _shown;
    _change((pages) => [...pages, shown]);
  }

  @override
  void dispose() {
    final shown = _shown;
    _change((pages) => [...pages]..remove(shown));
    super.dispose();
  }

  /// Outside the build this runs in, which the panel may be part of.
  static void _change(
    List<Animation<double>> Function(List<Animation<double>> pages) change,
  ) => WidgetsBinding.instance.addPostFrameCallback(
    (_) =>
        ShadePanelAnchor._pages.value = change(ShadePanelAnchor._pages.value),
  );

  @override
  Widget build(BuildContext context) {
    final scale = ShadeReferenceGeometry.scaleOf(context);
    final panel = _panel;
    if (panel == null) return widget.builder(context, null);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return AnimatedBuilder(
      animation: _shown,
      child: widget.builder(
        context,
        Rect.fromLTRB(
          panel.left / scale,
          panel.top / scale,
          panel.right / scale,
          panel.bottom / scale,
        ),
      ),
      builder: (context, child) => Transform.translate(
        offset: Offset((ltr ? 40 : -40) * (1 - _shown.value), 0),
        child: child,
      ),
    );
  }
}

TextStyle _text(Color color, double size, {FontWeight? weight}) => TextStyle(
  color: color,
  fontSize: size,
  height: 1.25,
  fontWeight: weight,
  fontVariations: GoogleLook.rounded,
  decoration: TextDecoration.none,
);

/// Back, the page's name in the middle, and its page in Settings.
class ShadePageHeader extends StatelessWidget {
  const ShadePageHeader({
    required this.title,
    required this.onBack,
    this.onSettings,
    super.key,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        QuickSettingsIconButton(
          label: context.l10n.lockEditorDone,
          icon: Icons.arrow_back_rounded,
          onPressed: onBack,
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _text(
                GoogleLook.of(context).onSurface,
                20,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ),
        if (onSettings case final open?)
          QuickSettingsIconButton(
            label: context.l10n.quickSettingsMoreSettings,
            icon: Icons.settings_rounded,
            onPressed: open,
          )
        else
          const SizedBox(width: 48),
      ],
    ),
  );
}

/// Material's switch, with a check on its thumb while on.
class GoogleSwitch extends StatelessWidget {
  const GoogleSwitch({required this.value, required this.enabled, super.key});

  final bool value;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: GoogleSpring(
        value: value ? 1 : 0,
        builder: (context, t, _) {
          final k = t.clamp(0.0, 1.0);
          final thumb = 16 + 8 * k;
          return Container(
            width: 52,
            height: 32,
            decoration: BoxDecoration(
              color: Color.lerp(
                scheme.primary.withValues(alpha: 0),
                scheme.primary,
                k,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Color.lerp(scheme.outline, scheme.primary, k)!,
                width: 2,
              ),
            ),
            child: Align(
              alignment: Alignment(
                (t * 2 - 1) *
                    (Directionality.of(context) == TextDirection.ltr ? 1 : -1) *
                    (0.72 + 0.14 * k),
                0,
              ),
              child: Container(
                width: thumb,
                height: thumb,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.lerp(scheme.outline, scheme.onPrimary, k),
                ),
                child: Opacity(
                  opacity: k,
                  child: Icon(
                    Icons.check_rounded,
                    size: 16 * k,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A line of a page that does something when pressed. It lies on the page
/// itself; only a press or focus shades it.
class _Pressable extends StatefulWidget {
  const _Pressable({
    required this.child,
    required this.onTap,
    this.label,
    this.value,
    this.toggled,
    this.selected,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final String? value;
  final bool? toggled;
  final bool? selected;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;
  bool _focused = false;

  void _press(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final tap = widget.onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: widget.label,
      value: widget.value,
      toggled: widget.toggled,
      selected: widget.selected,
      excludeSemantics: true,
      onTap: tap,
      child: FocusableActionDetector(
        enabled: tap != null,
        mouseCursor: tap == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              tap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: tap == null ? null : (_) => _press(true),
          onTapUp: tap == null ? null : (_) => _press(false),
          onTapCancel: tap == null ? null : () => _press(false),
          onTap: tap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(
                alpha: _pressed
                    ? 0.10
                    : _focused
                    ? 0.08
                    : 0,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// The page's own switch, in words, above everything it governs.
class ShadePageSwitch extends StatelessWidget {
  const ShadePageSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
    this.note,
    super.key,
  });

  final String title;
  final String? note;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return _Pressable(
      label: title,
      value: note,
      toggled: value,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: _text(scheme.onSurface, 18, weight: FontWeight.w500),
                  ),
                  if (note case final note?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        note,
                        style: _text(scheme.onSurfaceVariant, 14),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            GoogleSwitch(value: value, enabled: onChanged != null),
          ],
        ),
      ),
    );
  }
}

/// The name over a group of settings.
class ShadePageSection extends StatelessWidget {
  const ShadePageSection(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 18, 12, 4),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: _text(
          GoogleLook.of(context).primary,
          14,
          weight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// One setting or choice. With [value] it is a switch, with [selected] one
/// of several to pick from, with neither it only tells something.
class ShadePageRow extends StatelessWidget {
  const ShadePageRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.selected,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool? value;
  final bool? selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final scale = ShadeReferenceGeometry.inverseScaleOf(context);
    final marked = selected ?? false;
    final row = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 10, 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Icon(
              icon,
              size: 24 * scale,
              color: marked ? scheme.primary : scheme.onSurface,
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(
                      marked ? scheme.primary : scheme.onSurface,
                      16,
                      weight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _text(scheme.onSurfaceVariant, 13),
                    ),
                ],
              ),
            ),
            if (value case final value?) ...[
              const SizedBox(width: 16),
              GoogleSwitch(value: value, enabled: onTap != null),
            ] else if (selected != null)
              SizedBox(
                width: 40,
                child: marked
                    ? Icon(
                        Icons.check_rounded,
                        size: 24 * scale,
                        color: scheme.primary,
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
    if (onTap == null && value == null && selected == null) {
      return MergeSemantics(child: row);
    }
    return _Pressable(
      label: title,
      value: subtitle,
      toggled: value,
      selected: selected,
      onTap: onTap,
      child: row,
    );
  }
}

/// A few short values side by side, the one in use marked.
class ShadePagePick<T> extends StatelessWidget {
  const ShadePagePick({
    required this.choices,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final List<(T, String)> choices;

  /// Marks none when it is not one of [choices].
  final T? value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: SizedBox(
        height: 48,
        child: Row(
          spacing: 3,
          children: [
            for (final (choice, label) in choices)
              Expanded(
                child: _Pressable(
                  label: label,
                  selected: choice == value,
                  onTap: onChanged == null ? null : () => onChanged!(choice),
                  child: GoogleSurface(
                    height: 48,
                    color: choice == value
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                    radius: choice == value ? 24 : 14,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: _text(
                            choice == value
                                ? scheme.onPrimary
                                : scheme.onSurface.withValues(
                                    alpha: onChanged == null ? 0.4 : 1,
                                  ),
                            15,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the page is about, large: a number and what it means.
class ShadePageHero extends StatelessWidget {
  const ShadePageHero({
    required this.value,
    required this.note,
    this.trailing,
    super.key,
  });

  final String value;
  final String note;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _text(
                    scheme.onSurface,
                    44,
                    weight: FontWeight.w500,
                  ).copyWith(height: 1.1),
                ),
                const SizedBox(height: 2),
                Text(note, style: _text(scheme.onSurfaceVariant, 15)),
              ],
            ),
          ),
          if (trailing case final trailing?) ...[
            const SizedBox(width: 16),
            trailing,
          ],
        ],
      ),
    );
  }
}

/// Measurements in two columns.
class ShadePageFacts extends StatelessWidget {
  const ShadePageFacts(this.facts, {super.key});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    Widget cell((String, String)? fact) => Expanded(
      child: fact == null
          ? const SizedBox.shrink()
          : MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fact.$1, style: _text(scheme.onSurfaceVariant, 13)),
                  Text(
                    fact.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(scheme.onSurface, 18, weight: FontWeight.w500),
                  ),
                ],
              ),
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (var i = 0; i < facts.length; i += 2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  cell(facts[i]),
                  const SizedBox(width: 12),
                  cell(i + 1 < facts.length ? facts[i + 1] : null),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Rising bars, [strength] of them lit.
class ShadePageSignal extends StatelessWidget {
  const ShadePageSignal({required this.strength, super.key});

  /// 0 to 100.
  final int strength;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final lit = (strength / 20).ceil();
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 11,
              height: 16.0 + i * 10,
              margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
              decoration: BoxDecoration(
                color: i < lit
                    ? scheme.primary
                    : scheme.onSurface.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(5.5),
              ),
            ),
        ],
      ),
    );
  }
}

/// How full the battery is, along the width of the page.
class ShadePageLevel extends StatelessWidget {
  const ShadePageLevel({required this.level, this.mark, super.key});

  /// 0 to 1.
  final double level;

  /// Where charging stops, 0 to 1.
  final double? mark;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: SizedBox(
          height: 16,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final fill = math.max(16.0, width * level.clamp(0.0, 1.0));
              return Stack(
                children: [
                  PositionedDirectional(
                    start: math.min(width, fill + 4),
                    end: 0,
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.onSurface.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: 0,
                    width: fill,
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  if (mark case final mark? when mark < 1)
                    PositionedDirectional(
                      start: width * mark - 2,
                      width: 4,
                      top: 4,
                      bottom: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: mark < level
                              ? scheme.onPrimary
                              : scheme.primary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
