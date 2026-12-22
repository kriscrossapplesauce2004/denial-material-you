import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/tokens.dart';

import '../../widgets/google/google_look.dart';
import '../home_grid_geometry.dart';
import '../home_notifications.dart';
import 'home_item_icon.dart';
import 'home_notification_dot.dart';

import 'package:denial_flutter_sdk/motion.dart';

/// Marks what lies on a solid panel, such as an open folder.
class HomePanelScope extends InheritedWidget {
  const HomePanelScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomePanelScope>() != null;

  @override
  bool updateShouldNotify(HomePanelScope oldWidget) => false;
}

/// An app or folder as home shows it: its icon over its name.
class HomeAppTile extends ConsumerWidget {
  const HomeAppTile({
    super.key,
    required this.item,
    required this.labelSize,
    this.merging = false,
    this.iconHidden = false,
    this.allowMerge = true,
  });

  final HomeGridItem item;

  /// The text size of its name.
  final double labelSize;

  /// A dragged app rests on this one: a folder plate grows behind it.
  final bool merging;

  /// A window transition draws the icon in its place; the name stays.
  final bool iconHidden;

  /// Whether this tile can receive a dragged app to form a folder.
  final bool allowMerge;

  static String nameOf(BuildContext context, HomeGridItem item) =>
      item.folderName ??
      item.localApp?.titleFor(context) ??
      item.app?.name ??
      '';

  /// Keeps white labels legible over any wallpaper.
  static const List<Shadow> labelShadows = [
    Shadow(color: ShellMediaColors.shadow, blurRadius: 8, offset: Offset(0, 1)),
  ];

  static const TextStyle labelStyle = TextStyle(
    color: ShellMediaColors.lightForeground,
    height: 1.06,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    shadows: labelShadows,
  );

  /// White over the wallpaper; the panel's own ink on a solid panel.
  static TextStyle labelStyleOf(BuildContext context) =>
      HomePanelScope.of(context)
      ? labelStyle.copyWith(
          color: GoogleLook.of(context).onSurface,
          shadows: const [],
        )
      : labelStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = nameOf(context, item);
    final unread = ref.watch(
      homeNotificationsProvider.select((all) => all.any(item)),
    );
    final spoken = item.isFolder
        ? context.l10n.homeFolderApps(name, item.folderApps.length)
        : name;
    return Semantics(
      button: true,
      label: unread ? '$spoken, ${context.l10n.notificationsTitle}' : spoken,
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox.square(
            dimension: HomeTileMetrics.iconBox,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (allowMerge && item.isApp) _MergePlate(visible: merging),
                if (!iconHidden)
                  SizedBox.square(
                    dimension: HomeTileMetrics.icon,
                    child: allowMerge && item.isFolder
                        ? AnimatedScale(
                            // A folder about to take an app swells to receive it.
                            scale: merging ? 1.1 : 1,
                            duration: Motion.scaled(
                              const Duration(milliseconds: 160),
                            ),
                            curve: Curves.easeOutCubic,
                            child: HomeItemIcon(item: item),
                          )
                        : HomeItemIcon(item: item),
                  ),
                if (!iconHidden)
                  SizedBox.square(
                    dimension: HomeTileMetrics.icon,
                    child: HomeNotificationDot(item: item),
                  ),
              ],
            ),
          ),
          const SizedBox(height: HomeTileMetrics.labelGap),
          // Larger names reach into the gap below; the grid stays.
          SizedBox(
            height: HomeTileMetrics.label,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: Padding(
                // Long names keep clear of their neighbors and the edge.
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _TileName(
                  name,
                  style: labelStyleOf(context).copyWith(fontSize: labelSize),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The folder plate that grows behind an app a dragged app rests on.
class _MergePlate extends StatelessWidget {
  const _MergePlate({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: Motion.scaled(const Duration(milliseconds: 140)),
      child: AnimatedScale(
        scale: visible ? 1 : 0.86,
        duration: Motion.scaled(const Duration(milliseconds: 200)),
        curve: Curves.easeOutBack,
        child: const SizedBox.square(
          dimension: HomeTileMetrics.icon * 1.18,
          child: HomeFolderPlate(),
        ),
      ),
    );
  }
}

/// An app's name on up to two lines. One word never breaks in the middle: it
/// shrinks a little to fit, and is cut only past that.
class _TileName extends StatelessWidget {
  const _TileName(this.name, {required this.style});

  static const double _least = 0.8;

  final String name;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final oneWord = !name.trim().contains(RegExp(r'[\s-]'));
    final text = Text(
      name,
      maxLines: oneWord ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
    if (!oneWord) return text;
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth / _least),
          child: text,
        ),
      ),
    );
  }
}
