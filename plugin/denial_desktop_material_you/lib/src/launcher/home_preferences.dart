import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The outline every app icon on the phone takes.
enum HomeIconShape {
  circle(0.5),
  rounded(0.24),

  /// The icon theme's own artwork, as it is drawn.
  original(0.24);

  const HomeIconShape(this.radiusFraction);

  /// Corner radius relative to the icon's size: of a folder's plate, and of
  /// the window that grows from or shrinks into an icon.
  final double radiusFraction;

  static HomeIconShape decode(Object? value) =>
      values.where((shape) => shape.name == value).firstOrNull ?? circle;
}

/// Home's own switches, kept with the plugin options in `settings.json`.
abstract final class HomePreferences {
  static const String iconShape = 'denial_desktop.home_icon_shape';
  static const String notificationDots =
      'denial_desktop.home_notification_dots';
}

final homeIconShapeProvider = Provider<HomeIconShape>(
  (ref) => HomeIconShape.decode(
    ref.watch(
      shellSettingsProvider.select(
        (settings) => settings.plugins.values[HomePreferences.iconShape],
      ),
    ),
  ),
);

/// Apps with unread notifications carry a dot, unless switched off.
final homeNotificationDotsEnabledProvider = Provider<bool>(
  (ref) => ref.watch(
    shellSettingsProvider.select(
      (settings) =>
          settings.plugins.values[HomePreferences.notificationDots] != false,
    ),
  ),
);
