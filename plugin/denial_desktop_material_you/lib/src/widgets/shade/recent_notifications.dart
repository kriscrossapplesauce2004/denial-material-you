import 'package:flutter/widgets.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart' show DesktopNotification;
import 'package:denial_flutter_sdk/tokens.dart' show ShellText;

import '../google/google_look.dart';
import '../mobile_ui_metrics.dart';
import '../notification_banner.dart';
import '../notification_media.dart';
import 'notification_shade_list.dart';
import 'shade_backdrop_scene.dart';

/// A notification that is not in the shade now: cleared, or put off until
/// later. Quieter than a live card.
class RecentNotificationCard extends StatelessWidget {
  const RecentNotificationCard({
    required this.notification,
    required this.note,
    this.hint,
    this.onTap,
    super.key,
  });

  final DesktopNotification notification;

  /// When it left, or when it comes back.
  final String note;

  /// What a tap does.
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final metrics = MobileUiMetrics.of(context);
    final radius = MobileUiMetrics.notificationCorners(context);
    final app = notificationAppName(notification, context.l10n);
    final body = plainNotificationBody(notification.body);
    final quiet = ShellText.base.copyWith(
      fontFamily: GoogleLook.fontOf(context),
      color: scheme.onSurfaceVariant,
      fontSize: 16,
      height: 1.3,
    );
    return Semantics(
      container: true,
      button: onTap != null,
      hint: hint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: NotificationShadeSurface(
          borderRadius: radius,
          child: ShadeBackdropRegion(
            borderRadius: radius,
            child: mobileCardGlass(
              context,
              radius: radius,
              cachedBackdrop: true,
              groupedBackdrop: true,
              surface: DecoratedBox(
                decoration: mobileCardDecoration(context, radius),
                child: Padding(
                  padding: metrics.visualInsets(
                    left: MobileNotificationMetrics.horizontalContentInset,
                    top: MobileNotificationMetrics.verticalContentInset,
                    right: MobileNotificationMetrics.horizontalContentInset,
                    bottom: MobileNotificationMetrics.verticalContentInset,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NotificationArtwork(
                        notification: notification,
                        size: metrics.visual(
                          MobileNotificationMetrics.leadingArtwork,
                        ),
                      ),
                      SizedBox(
                        width: metrics.visual(
                          MobileNotificationMetrics.leadingGap,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$app · $note',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: quiet.copyWith(fontSize: 14),
                            ),
                            Text(
                              notification.summary.isEmpty
                                  ? app
                                  : notification.summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: quiet.copyWith(
                                color: scheme.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (body.isNotEmpty)
                              Text(
                                body,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: quiet,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
