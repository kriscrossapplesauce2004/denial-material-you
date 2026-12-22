import 'package:flutter/material.dart';

import '../color/theme.dart';
import '../widgets/liquid_slider.dart';
import '../widgets/symbols.dart';
import 'qs_hero.dart' show qsSliderColors;
import 'qs_math.dart';

/// Opens Denial's settings from a page of the panel.
class QsPageScope extends InheritedWidget {
  const QsPageScope({
    required this.openSettings,
    required super.child,
    super.key,
  });

  final VoidCallback openSettings;

  static VoidCallback? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<QsPageScope>()?.openSettings;

  @override
  bool updateShouldNotify(QsPageScope oldWidget) =>
      openSettings != oldWidget.openSettings;
}

/// A page of the Quick Settings panel: back, its name in the middle and
/// Settings at the end, then what there is to set, lying on the panel.
class QsPage extends StatelessWidget {
  const QsPage({
    required this.title,
    required this.onBack,
    required this.children,
    this.error,
    super.key,
  });

  final String title;
  final VoidCallback onBack;
  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    final settings = QsPageScope.maybeOf(context);
    return ListTileTheme(
      data: _rowTheme(sys),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    color: sys.onPanel,
                    onPressed: onBack,
                    icon: const Icon(Symbols.arrowBack, size: 22),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontSize: 18,
                          color: sys.onPanel,
                        ),
                      ),
                    ),
                  ),
                  if (settings != null)
                    IconButton(
                      tooltip: 'Settings',
                      color: sys.onPanel,
                      onPressed: settings,
                      icon: const Icon(Symbols.settings, size: 22),
                    )
                  else
                    const SizedBox(width: 40),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 720),
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: children,
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Text(
                  error!,
                  style: text.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Rows have no fill of their own but the chosen one, or what is connected
/// reads as switched off.
ListTileThemeData _rowTheme(SystemRoles sys) => ListTileThemeData(
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  tileColor: Colors.transparent,
  selectedTileColor: sys.control,
  textColor: sys.onPanel,
  iconColor: sys.onPanel,
  selectedColor: sys.onPanel,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
  horizontalTitleGap: 16,
  minTileHeight: 52,
);

class QsPageNote extends StatelessWidget {
  const QsPageNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: MaterialYouScope.of(context).sys.onPanel.withValues(alpha: 0.8),
      ),
    ),
  );
}

/// The page's own switch, in words, above everything it governs.
class QsPageSwitch extends StatelessWidget {
  const QsPageSwitch({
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
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 16),
      ),
      subtitle: note == null ? null : Text(note!),
      trailing: Switch(value: value, onChanged: onChanged),
      onTap: onChanged == null ? null : () => onChanged!(!value),
    ),
  );
}

/// The name over a group of settings, and what can be done with the group.
class QsPageSection extends StatelessWidget {
  const QsPageSection(this.title, {this.action, super.key});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 40),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: MaterialYouScope.of(context).sys.onPanelVariant,
                ),
              ),
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}

/// One setting: a switch with [value], one of several to pick from with
/// [selected].
class QsPageRow extends StatelessWidget {
  const QsPageRow({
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
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      selected: selected ?? false,
      leading: Icon(Symbols.when(icon, on: selected ?? false), size: 22),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                color: MaterialYouScope.of(context).sys.onPanel
                    .withValues(alpha: 0.75),
              ),
            ),
      trailing: value != null
          ? Switch(
              value: value!,
              onChanged: onTap == null ? null : (_) => onTap!(),
            )
          : selected ?? false
          ? const Icon(Symbols.check)
          : null,
      onTap: onTap,
    ),
  );
}

/// A few short values side by side, the one in use marked.
class QsPagePick<T> extends StatelessWidget {
  const QsPagePick({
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
    final sys = MaterialYouScope.of(context).sys;
    final style = Theme.of(context).textTheme.labelLarge;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          for (final (choice, label) in choices)
            Expanded(
              child: Semantics(
                button: true,
                selected: choice == value,
                child: Material(
                  color: choice == value ? sys.controlOn : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    hoverColor: sys.onPanel.withValues(alpha: 0.08),
                    splashFactory: NoSplash.splashFactory,
                    onTap: onChanged == null ? null : () => onChanged!(choice),
                    child: Center(
                      child: Text(
                        label,
                        maxLines: 1,
                        style: style?.copyWith(
                          color: choice == value
                              ? sys.onControlOn
                              : sys.onPanel.withValues(
                                  alpha: onChanged == null ? 0.4 : 1,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the page is about, large: a value and what it means.
class QsPageHero extends StatelessWidget {
  const QsPageHero({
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
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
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
                  style: text.headlineMedium?.copyWith(
                    fontSize: 38,
                    fontVariations: const [FontVariation('wght', 500)],
                    height: 1.1,
                    color: sys.onPanel,
                  ),
                ),
                Text(
                  note,
                  style: text.bodyMedium?.copyWith(
                    color: sys.onPanel.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Measurements in two columns.
class QsPageFacts extends StatelessWidget {
  const QsPageFacts(this.facts, {super.key});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          runSpacing: 10,
          children: [
            for (final (name, value) in facts)
              SizedBox(
                width: constraints.maxWidth / 2,
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: text.bodySmall?.copyWith(
                          color: sys.onPanel.withValues(alpha: 0.75),
                        ),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(color: sys.onPanel),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Rising bars for a [strength] of 0 to 100.
class QsPageSignal extends StatelessWidget {
  const QsPageSignal({required this.strength, super.key});

  final int strength;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final lit = (strength / 20).ceil();
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 10,
              height: 14.0 + i * 9,
              margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
              decoration: BoxDecoration(
                color: i < lit
                    ? sys.controlOn
                    : sys.onPanel.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
        ],
      ),
    );
  }
}

/// How full the battery is, along the width of the page.
class QsPageLevel extends StatelessWidget {
  const QsPageLevel({required this.level, super.key});

  /// 0 to 1.
  final double level;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
        child: SizedBox(
          height: 14,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              for (final (part, color) in [
                (level, sys.controlOn),
                (1 - level, sys.onPanel.withValues(alpha: 0.18)),
              ])
                if (part > 0)
                  Expanded(
                    flex: (part * 1000).round().clamp(30, 1000),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A level of a page, with a button beside it when it can be muted.
class QsPageSlider extends StatelessWidget {
  const QsPageSlider({
    required this.label,
    required this.icon,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
    this.trailing,
    super.key,
  });

  final String label;
  final IconData icon;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: SizedBox(
      height: QsLayoutMetrics.sliderHeight,
      child: Row(
        spacing: QsLayoutMetrics.gap,
        children: [
          Expanded(
            child: LiquidSlider(
              value: value,
              icon: icon,
              label: label,
              splitTrack: true,
              axis: Axis.horizontal,
              radius: QsLayoutMetrics.sliderRadius,
              colors: qsSliderColors(context),
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}
