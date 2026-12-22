import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/applications.dart';

import '../../widgets/google/google_look.dart';
import '../home_preferences.dart';
import 'launcher_icon.dart';

/// The icon of an app or folder on home, filling its parent's square.
class HomeItemIcon extends StatelessWidget {
  const HomeItemIcon({super.key, required this.item, this.rasterize = false});

  final HomeGridItem item;
  final bool rasterize;

  @override
  Widget build(BuildContext context) {
    return item.isFolder
        ? HomeFolderIcon(apps: item.folderApps)
        : LauncherIcon.of(item, rasterize: rasterize);
  }
}

/// A folder's plate, showing its first apps: four in a circle, where a
/// third row would be specks, else nine.
class HomeFolderIcon extends ConsumerWidget {
  const HomeFolderIcon({super.key, required this.apps});

  final List<HomeGridItem> apps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final circle = ref.watch(homeIconShapeProvider) == HomeIconShape.circle;
    final side = circle ? 2 : 3;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        final padding = size * (circle ? 0.185 : 0.13);
        final gap = size * 0.05;
        final mini = (size - padding * 2 - gap * (side - 1)) / side;
        return HomeFolderPlate(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Stack(
              children: [
                for (final (index, app) in apps.take(side * side).indexed)
                  Positioned(
                    left: (index % side) * (mini + gap),
                    top: (index ~/ side) * (mini + gap),
                    width: mini,
                    height: mini,
                    child: LauncherIcon.of(app),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The solid plate behind a folder's apps, in the icons' shape. A merge target
/// grows one behind its icon before it becomes a folder.
class HomeFolderPlate extends ConsumerWidget {
  const HomeFolderPlate({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radius = ref.watch(homeIconShapeProvider).radiusFraction;
    return LayoutBuilder(
      builder: (context, constraints) => DecoratedBox(
        decoration: BoxDecoration(
          color: GoogleLook.of(context).surfaceContainer,
          borderRadius: BorderRadius.circular(
            constraints.biggest.shortestSide * radius,
          ),
        ),
        child: child,
      ),
    );
  }
}
