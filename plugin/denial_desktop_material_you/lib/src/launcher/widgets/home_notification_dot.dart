import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/applications.dart';

import '../../widgets/google/google_look.dart';
import '../../widgets/google/google_motion.dart';
import '../home_notifications.dart';
import '../home_preferences.dart';

/// The dot on [item]'s icon while it has unread notifications, over the
/// icon's square.
class HomeNotificationDot extends ConsumerWidget {
  const HomeNotificationDot({super.key, required this.item});

  final HomeGridItem item;

  static const double size = 16;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(
      homeNotificationsProvider.select((all) => all.any(item)),
    );
    // On the icon's edge: a circle's is further in than a square's corner.
    final edge = switch (ref.watch(homeIconShapeProvider)) {
      HomeIconShape.circle => 0.72,
      _ => 0.88,
    };
    final look = GoogleLook.of(context);
    return IgnorePointer(
      child: Align(
        alignment: Alignment(edge, -edge),
        child: GoogleSpring(
          value: unread ? 1 : 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: look.primary,
              shape: BoxShape.circle,
              border: Border.all(color: look.surfaceContainer, width: 2),
            ),
            child: const SizedBox.square(dimension: size),
          ),
          builder: (context, scale, child) => scale < 0.01
              ? const SizedBox.square(dimension: size)
              : Transform.scale(scale: scale, child: child),
        ),
      ),
    );
  }
}
