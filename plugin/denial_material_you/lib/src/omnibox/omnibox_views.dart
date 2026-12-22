/// Liquid Glass Omnibox UI views:
/// - Top Answer Card (calculator, units, live colour swatch + RGB + OKLCH +
///   nearest M3 token, timezone / unix)
/// - Ranked Results List with liquid spring selection pill (`k=520, zeta=0.74`),
///   `Ctrl+1..9` badges, `Ctrl+Enter` secondary action glass menu, and
///   `Draggable<String>` file rows
/// - 2-Column Split Clipboard & Snippet Vault (`cb ` / `Super+V`)
/// - 8-Column Emoji, Symbols, NerdFont & LaTeX Grid (`:` / `Super+.`) with
///   skin-tone selector and recents bar
///
/// Zero `Opacity` / `FadeTransition` on glass, `NoSplash.splashFactory`, and
/// strict geometric alignment.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../color/scheme.dart' show GlassTier;
import '../color/theme.dart';
import '../widgets/app_icon_disc.dart';
import '../widgets/glass.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'omnibox_models.dart';

/// Top Answer Card rendered directly beneath the Omnibox search bar whenever
/// the query parses as math, units, currency, colour, timezone, or unix time.
class OmniboxTopAnswerCard extends StatelessWidget {
  const OmniboxTopAnswerCard({
    required this.answer,
    required this.selected,
    required this.onCopy,
    super.key,
  });

  final OmniboxCalcAnswer answer;
  final bool selected;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sys = MaterialYouScope.of(context).sys;
    final swatch = answer.argbColor == null ? null : Color(answer.argbColor!);

    return Squash(
      scaleX: 0.02,
      scaleY: 0.04,
      child: Material(
        color: selected
            ? sys.launcherField
            : Color.alphaBlend(
                scheme.onSurface.withValues(alpha: 0.06),
                sys.launcher,
              ),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          hoverColor: scheme.onSurface.withValues(alpha: 0.06),
          onTap: onCopy,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? scheme.primary.withValues(alpha: 0.55)
                    : scheme.onSurface.withValues(alpha: 0.10),
                width: selected ? 1.25 : 0.75,
              ),
            ),
            child: Row(
              children: <Widget>[
                if (swatch != null) ...<Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: swatch,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.onSurface.withValues(alpha: 0.24),
                        width: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ] else ...<Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _categoryIcon(answer.category),
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        answer.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                          fontVariations: const <FontVariation>[
                            FontVariation('wght', 650),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        answer.subtitle ?? answer.category,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Enter',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) => switch (category) {
    'Calculator' => Icons.calculate_rounded,
    'Unit Conversion' || 'Temperature' => Icons.straighten_rounded,
    'Currency' => Icons.currency_exchange_rounded,
    'Time Zone' || 'Unix Time' => Icons.schedule_rounded,
    _ => Icons.auto_awesome_rounded,
  };
}

/// Liquid-spring result list (`k=520, zeta=0.74` selection pill) with
/// `Ctrl+1..9` shortcut badges, `Ctrl+Enter` secondary action menu, and
/// `Draggable<String>` support for file results.
class OmniboxResultList extends StatelessWidget {
  const OmniboxResultList({
    required this.results,
    required this.selectedIndex,
    required this.secondaryMenuOpen,
    required this.onSelect,
    required this.onActivate,
    required this.onSecondaryAction,
    required this.buildAppIcon,
    this.firstShortcut = 1,
    this.menuFor,
    this.scrollController,
    super.key,
  });

  final List<OmniboxResult> results;

  /// The digit that, with Ctrl, opens the first of [results].
  final int firstShortcut;

  /// What a right click on a result offers; empty for no menu.
  final List<Widget> Function(OmniboxResult result)? menuFor;
  /// Out of range for none.
  final int selectedIndex;
  final bool secondaryMenuOpen;
  final ValueChanged<int> onSelect;
  final ValueChanged<OmniboxResult> onActivate;
  final void Function(OmniboxResult result, OmniboxSecondaryAction action)
  onSecondaryAction;
  final Widget Function(BuildContext context, String appId) buildAppIcon;
  final ScrollController? scrollController;

  static const double rowHeight = 52;
  static const double headerHeight = 30;
  static const double _top = 4;

  static String _groupOf(OmniboxResult result) => switch (result.kind) {
    OmniboxResultKind.topAnswer => 'Answer',
    OmniboxResultKind.window => 'Open windows',
    OmniboxResultKind.application => 'Apps',
    OmniboxResultKind.shortcut => 'Shortcuts',
    OmniboxResultKind.plugin => 'More',
    OmniboxResultKind.command => 'Settings and actions',
    OmniboxResultKind.file => 'Files',
    OmniboxResultKind.clipboard => 'Clipboard',
    OmniboxResultKind.emoji => 'Emoji',
    OmniboxResultKind.assistant => 'Assistant',
    OmniboxResultKind.web => 'Web',
  };

  /// The heading over result [index], or null inside a group.
  static String? _headingAt(List<OmniboxResult> results, int index) {
    final group = _groupOf(results[index]);
    return index > 0 && _groupOf(results[index - 1]) == group ? null : group;
  }

  /// Where result [index] is in the list, its heading included.
  static ({double top, double bottom}) extentOf(
    List<OmniboxResult> results,
    int index,
  ) {
    var top = _top;
    for (var i = 0; i < index; i++) {
      top += rowHeight + (_headingAt(results, i) == null ? 0 : headerHeight);
    }
    return (
      top: top,
      bottom:
          top +
          rowHeight +
          (_headingAt(results, index) == null ? 0 : headerHeight),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;

    if (results.isEmpty) {
      return Center(
        child: Text(
          'No matching results',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final selectedResult = selectedIndex >= 0 && selectedIndex < results.length
        ? results[selectedIndex]
        : null;

    return Stack(
      children: <Widget>[
        ListView.builder(
          controller: scrollController,
          padding: const EdgeInsets.only(top: _top, bottom: 12),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final item = results[index];
            final isSelected = index == selectedIndex;
            final digit = index + firstShortcut;

            Widget row = _OmniboxResultRow(
              item: item,
              selected: isSelected,
              shortcutNumber: digit < 10 ? digit : null,
              buildAppIcon: buildAppIcon,
              onHover: () => onSelect(index),
              onTap: () => onActivate(item),
            );

            // Drag-out support for file & folder rows.
            if (item.file != null) {
              final file = item.file!;
              row = Draggable<String>(
                data: file.fileUri,
                feedback: Material(
                  color: Colors.transparent,
                  child: GlassBox(
                    solidFill: MaterialYouScope.of(context).sys.menu,
                    radius: 14,
                    tier: GlassTier.menu,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          file.isDirectory
                              ? Icons.folder_rounded
                              : Icons.insert_drive_file_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          file.name,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                child: row,
              );
            }

            row = SizedBox(height: rowHeight, child: row);
            final menu = menuFor?.call(item) ?? const <Widget>[];
            if (menu.isNotEmpty) {
              row = MenuAnchor(
                menuChildren: shellMenu('material_you_result_menu', menu),
                builder: (context, controller, child) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onSecondaryTapUp: (details) {
                    onSelect(index);
                    controller.open(position: details.localPosition);
                  },
                  onLongPressStart: (details) =>
                      controller.open(position: details.localPosition),
                  child: child,
                ),
                child: row,
              );
            }
            final heading = _headingAt(results, index);
            if (heading == null) return row;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: headerHeight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 5),
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: Text(
                        heading,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                row,
              ],
            );
          },
        ),
        if (secondaryMenuOpen &&
            selectedResult != null &&
            selectedResult.secondaryActions.isNotEmpty)
          Positioned(
            right: 8,
            bottom: 10,
            child: GlassBox(
              solidFill: MaterialYouScope.of(context).sys.menu,
              radius: 16,
              tier: GlassTier.menu,
              shadow: true,
              padding: const EdgeInsets.all(6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 210, maxWidth: 260),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                      child: Text(
                        'Actions · ${selectedResult.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    for (final action in selectedResult.secondaryActions)
                      Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          splashFactory: NoSplash.splashFactory,
                          hoverColor: scheme.onSurface.withValues(
                            alpha: dark ? 0.10 : 0.08,
                          ),
                          onTap: () =>
                              onSecondaryAction(selectedResult, action),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    action.label,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: action.destructive
                                          ? scheme.error
                                          : scheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (action.shortcutHint != null)
                                  Text(
                                    action.shortcutHint!,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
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
            ),
          ),
      ],
    );
  }
}

class _OmniboxResultRow extends StatelessWidget {
  const _OmniboxResultRow({
    required this.item,
    required this.selected,
    required this.shortcutNumber,
    required this.buildAppIcon,
    required this.onHover,
    required this.onTap,
  });

  final OmniboxResult item;
  final bool selected;
  final int? shortcutNumber;
  final Widget Function(BuildContext context, String appId) buildAppIcon;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sys = MaterialYouScope.of(context).sys;

    return SpringValue(
      value: selected ? 1.0 : 0.0,
      spring: LiquidSprings.slide,
      builder: (context, t, child) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: MouseRegion(
            onEnter: (_) => onHover(),
            child: Material(
              color: Color.lerp(
                sys.launcher,
                sys.launcherField,
                t.clamp(0.0, 1.0),
              ),
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                splashFactory: NoSplash.splashFactory,
                hoverColor: scheme.onSurface.withValues(alpha: 0.06),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: <Widget>[
                      _leading(context, scheme),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurface,
                                fontVariations: const <FontVariation>[
                                  FontVariation('wght', 540),
                                ],
                              ),
                            ),
                            if (item.subtitle.isNotEmpty)
                              Text(
                                item.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (item.badge != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.badge!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (shortcutNumber != null) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          'Ctrl+$shortcutNumber',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.72,
                            ),
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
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

  Widget _leading(BuildContext context, ColorScheme scheme) {
    if (item.kind == OmniboxResultKind.plugin) {
      return SizedBox.square(
        dimension: 32,
        child: FittedBox(child: buildAppIcon(context, item.id)),
      );
    }
    final appId = item.app?.id ?? item.window?.appId ?? '';
    if (appId.isNotEmpty) {
      return AppIconDisc(
        id: appId,
        size: 32,
        icon: buildAppIcon(context, appId),
      );
    }
    if (item.calcAnswer?.argbColor != null) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Color(item.calcAnswer!.argbColor!),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: scheme.onSurface.withValues(alpha: 0.25),
            width: 1,
          ),
        ),
      );
    }
    final icon = switch (item.kind) {
      OmniboxResultKind.topAnswer => Icons.calculate_rounded,
      OmniboxResultKind.window => Icons.web_asset_rounded,
      OmniboxResultKind.application ||
      OmniboxResultKind.shortcut => Icons.apps_rounded,
      OmniboxResultKind.plugin => Icons.extension_rounded,
      OmniboxResultKind.command => Icons.terminal_rounded,
      OmniboxResultKind.file =>
        item.file?.isDirectory == true
            ? Icons.folder_rounded
            : Icons.insert_drive_file_rounded,
      OmniboxResultKind.clipboard => Icons.content_paste_rounded,
      OmniboxResultKind.emoji => Icons.emoji_emotions_rounded,
      OmniboxResultKind.assistant => Icons.auto_awesome_rounded,
      OmniboxResultKind.web => Icons.travel_explore_rounded,
    };
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 17, color: scheme.primary),
    );
  }
}

/// Split 2-column Clipboard & Snippet Vault (`cb ` / `Super+V`).
class OmniboxClipboardVaultView extends StatelessWidget {
  const OmniboxClipboardVaultView({
    required this.results,
    required this.selectedIndex,
    required this.onSelect,
    required this.onPaste,
    required this.onTogglePin,
    required this.onDelete,
    required this.onWipe,
    this.onAsk,
    super.key,
  });

  final List<OmniboxResult> results;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<OmniboxClipItem> onPaste;
  final ValueChanged<OmniboxClipItem> onTogglePin;
  final ValueChanged<OmniboxClipItem> onDelete;
  final VoidCallback onWipe;

  /// Asks the assistant for something about an entry, while it is on.
  final void Function(OmniboxClipItem clip, String request)? onAsk;

  static const _requests = [
    ('Explain', 'Explain this.'),
    ('Summarize', 'Summarize this.'),
    (
      'Rewrite',
      'Rewrite this so it reads better, in the same language and tone. '
          'Answer with the new text only.',
    ),
    (
      'Translate',
      'Translate this to English, or to Spanish when it is English. '
          'Answer with the translation only.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;

    if (results.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.content_paste_off_rounded,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'Nothing copied yet',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final clamped = selectedIndex.clamp(0, results.length - 1);
    final activeClip = results[clamped].clip;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Left column: clip list
        Expanded(
          flex: 5,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: results.length,
            itemBuilder: (context, i) {
              final r = results[i];
              final clip = r.clip;
              final isSelected = i == clamped;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Material(
                  color: isSelected
                      ? scheme.primary.withValues(alpha: dark ? 0.16 : 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    splashFactory: NoSplash.splashFactory,
                    onTap: () {
                      onSelect(i);
                      if (clip != null) onPaste(clip);
                    },
                    onHover: (hovered) {
                      if (hovered) onSelect(i);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: <Widget>[
                          if (clip?.argbColor != null)
                            Container(
                              width: 18,
                              height: 18,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: Color(clip!.argbColor!),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(
                                _clipIcon(clip?.kind ?? OmniboxClipKind.text),
                                size: 16,
                                color: clip?.pinned == true
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  r.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurface,
                                    fontVariations: <FontVariation>[
                                      FontVariation(
                                        'wght',
                                        isSelected ? 600 : 480,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  r.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (clip?.pinned == true)
                            Icon(
                              Icons.push_pin_rounded,
                              size: 13,
                              color: scheme.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        // Right column: live glass-on-glass preview + actions
        Expanded(
          flex: 6,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.onSurface.withValues(alpha: 0.10),
                width: 0.75,
              ),
            ),
            child: activeClip == null
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(
                        child: SingleChildScrollView(
                          child: _buildClipPreview(context, activeClip),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _ClipActionChip(
                            label: 'Copy',
                            icon: Icons.content_copy_rounded,
                            primary: true,
                            onTap: () => onPaste(activeClip),
                          ),
                          _ClipActionChip(
                            label: activeClip.pinned ? 'Unpin' : 'Pin',
                            icon: activeClip.pinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            onTap: () => onTogglePin(activeClip),
                          ),
                          _ClipActionChip(
                            label: 'Delete',
                            icon: Icons.delete_outline_rounded,
                            onTap: () => onDelete(activeClip),
                          ),
                          _ClipActionChip(
                            label: 'Clear all',
                            icon: Icons.cleaning_services_rounded,
                            destructive: true,
                            onTap: onWipe,
                          ),
                          if (onAsk case final ask?
                              when activeClip.kind != OmniboxClipKind.image)
                            for (final (label, request) in _requests)
                              _ClipActionChip(
                                label: label,
                                icon: Icons.auto_awesome_rounded,
                                onTap: () => ask(activeClip, request),
                              ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildClipPreview(BuildContext context, OmniboxClipItem clip) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (clip.kind == OmniboxClipKind.image) {
      final hasFile =
          clip.imagePath != null && File(clip.imagePath!).existsSync();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (hasFile)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(clip.imagePath!),
                height: 150,
                fit: BoxFit.contain,
              ),
            )
          else
            Container(
              height: 110,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.image_outlined,
                size: 32,
                color: scheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 8),
          if (clip.imageWidth != null && clip.imageHeight != null)
            Text(
              '${clip.imageWidth} × ${clip.imageHeight} px',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          if (clip.ocrText != null &&
              clip.ocrText!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Recognized text',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              clip.ocrText!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
        ],
      );
    }

    return SelectableText(
      clip.content,
      style: theme.textTheme.bodySmall?.copyWith(
        color: scheme.onSurface,
        fontFamily: clip.kind == OmniboxClipKind.code ? 'monospace' : null,
        height: 1.4,
      ),
    );
  }

  IconData _clipIcon(OmniboxClipKind kind) => switch (kind) {
    OmniboxClipKind.text => Icons.notes_rounded,
    OmniboxClipKind.code => Icons.code_rounded,
    OmniboxClipKind.url => Icons.link_rounded,
    OmniboxClipKind.color => Icons.palette_outlined,
    OmniboxClipKind.image => Icons.image_outlined,
  };
}

class _ClipActionChip extends StatelessWidget {
  const _ClipActionChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = primary
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.09);
    final fg = primary
        ? scheme.onPrimary
        : (destructive ? scheme.error : scheme.onSurface);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 8-Column Emoji, Symbols, NerdFont & LaTeX Picker (`:` / `Super+.`) with
/// skin-tone memory selector and recents bar.
class OmniboxEmojiGridView extends StatelessWidget {
  const OmniboxEmojiGridView({
    required this.results,
    required this.selectedIndex,
    required this.skinToneIndex,
    required this.recentGlyphs,
    required this.onSelectSkinTone,
    required this.onPickGlyph,
    super.key,
  });

  final List<OmniboxResult> results;
  final int selectedIndex;
  final int skinToneIndex;
  final List<String> recentGlyphs;
  final ValueChanged<int> onSelectSkinTone;
  final ValueChanged<String> onPickGlyph;

  static const List<Color> _skinSwatches = <Color>[
    Color(0xFFFFD54F),
    Color(0xFFFADCBF),
    Color(0xFFE0BB95),
    Color(0xFFBF8F68),
    Color(0xFF9B643D),
    Color(0xFF594539),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final clamped = results.isEmpty
        ? 0
        : selectedIndex.clamp(0, results.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Skin-tone selector + recents bar
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: <Widget>[
              if (recentGlyphs.isNotEmpty) ...<Widget>[
                Text(
                  'Recent',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (final g in recentGlyphs.take(8))
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: InkWell(
                              splashFactory: NoSplash.splashFactory,
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => onPickGlyph(g),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: Text(
                                  g,
                                  style: const TextStyle(fontSize: 18),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              for (var i = 0; i < _skinSwatches.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: InkWell(
                    splashFactory: NoSplash.splashFactory,
                    customBorder: const CircleBorder(),
                    onTap: () => onSelectSkinTone(i),
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: _skinSwatches[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: skinToneIndex == i
                              ? scheme.primary
                              : scheme.onSurface.withValues(alpha: 0.22),
                          width: skinToneIndex == i ? 2.0 : 0.75,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Text(
                    'No matching glyphs',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final r = results[index];
                    final isSelected = index == clamped;
                    return Tooltip(
                      message: r.subtitle,
                      child: Material(
                        color: isSelected
                            ? scheme.primary.withValues(alpha: 0.22)
                            : scheme.onSurface.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          splashFactory: NoSplash.splashFactory,
                          onTap: () => onPickGlyph(r.title),
                          child: Center(
                            child: Text(
                              r.title,
                              style: const TextStyle(fontSize: 22),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
