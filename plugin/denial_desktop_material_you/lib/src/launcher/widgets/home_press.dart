import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../widgets/google/google_motion.dart';
import '../home_grid_geometry.dart';

/// Gives under the finger: an icon [pressed] sinks a little and springs back.
class HomePress extends StatelessWidget {
  const HomePress({
    super.key,
    required this.pressed,
    required this.tileHeight,
    required this.child,
  });

  final ValueListenable<bool> pressed;

  /// The tile's height, to sink toward the middle of its icon.
  final double tileHeight;
  final Widget child;

  static const double _sunk = 0.9;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: pressed,
    child: child,
    builder: (context, pressed, child) => GoogleSpring(
      value: pressed ? _sunk : 1,
      child: child,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        alignment: Alignment(0, HomeTileMetrics.iconBox / tileHeight - 1),
        child: child,
      ),
    ),
  );
}
