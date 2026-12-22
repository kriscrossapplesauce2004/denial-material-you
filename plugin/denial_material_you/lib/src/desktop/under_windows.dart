import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells the [UnderWindows] below it which output they are on.
class WindowCover extends InheritedWidget {
  const WindowCover({
    required this.environment,
    required this.origin,
    required super.child,
    super.key,
  });

  final ShellSurfaceEnvironment environment;

  /// Where the surface starts in the scene.
  final Offset origin;

  /// [rect] of the surface in the units windows are measured in.
  Rect _inScene(Rect rect) {
    final from = environment.output.logicalRect.topLeft;
    final at = rect.shift(origin - from);
    final scale = environment.shellScale;
    return Rect.fromLTWH(
      at.left * scale,
      at.top * scale,
      at.width * scale,
      at.height * scale,
    ).shift(from);
  }

  bool _covers(ShellState state, Rect rect) {
    // The windows are out of the way then.
    if (environment.overview || environment.desktopVisible) return false;
    var covered = 0.0;
    for (final w in state.openAppWindows) {
      if (w.minimized ||
          w.monitorId != environment.output.monitorId ||
          (w.workspaceId != environment.workspaceId && !w.pinned)) {
        continue;
      }
      final both = rect.intersect(
        Rect.fromLTWH(
          w.geometryX.toDouble(),
          w.geometryY.toDouble(),
          w.geometryWidth.toDouble(),
          w.geometryHeight.toDouble(),
        ),
      );
      if (both.width > 0 && both.height > 0) {
        covered += both.width * both.height;
      }
    }
    return covered > rect.width * rect.height * 0.15;
  }

  @override
  bool updateShouldNotify(WindowCover old) =>
      old.environment != environment || old.origin != origin;
}

/// Something on the desktop that fades away while a window is over it. A
/// see-through window would show it as a blurred smudge otherwise.
class UnderWindows extends ConsumerWidget {
  const UnderWindows({required this.rect, required this.child, super.key});

  /// Where [child] is in the surface.
  final Rect rect;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = context.dependOnInheritedWidgetOfExactType<WindowCover>();
    if (cover == null) return child;
    final at = cover._inScene(rect);
    final covered = ref.watch(
      shellControllerProvider.select((state) => cover._covers(state, at)),
    );
    return IgnorePointer(
      ignoring: covered,
      child: AnimatedOpacity(
        opacity: covered ? 0 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        child: child,
      ),
    );
  }
}
