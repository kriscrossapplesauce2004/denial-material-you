part of 'notification_banner.dart';

/// The same card presentation and expansion controls in heads-up and history.
class MobileNotificationCard extends StatefulWidget {
  const MobileNotificationCard({
    required this.notification,
    super.key,
    this.previewMode = NotificationPreviewMode.full,
    this.interactive = true,
    this.announce = false,
    this.groupedBackdrop = false,
    this.cachedBackdrop = false,
    this.surfaceBuilder,
    this.group,
    this.onExpandGroup,
    this.onDefaultAction,
    this.onAction,
    this.onSnooze,
    this.fade,
  });

  static const horizontalMargin = MobileNotificationMetrics.horizontalMargin;

  final DesktopNotification notification;
  final NotificationPreviewMode previewMode;
  final bool interactive;
  final bool announce;
  final bool groupedBackdrop;
  final bool cachedBackdrop;
  final Widget Function(BuildContext, Widget)? surfaceBuilder;

  /// A collapsed group this card stands for; a tap runs [onExpandGroup].
  final DesktopNotificationGroup? group;
  final VoidCallback? onExpandGroup;

  final VoidCallback? onDefaultAction;
  final ValueChanged<String>? onAction;

  /// Puts the notification off for a while; offered on the opened card.
  final ValueChanged<Duration>? onSnooze;

  /// The card's own fade, glass included: [NotificationCard.fade].
  final Animation<double>? fade;

  @override
  State<MobileNotificationCard> createState() => _MobileNotificationCardState();
}

class _MobileNotificationCardState extends State<MobileNotificationCard> {
  bool _expanded = false;

  void _toggleExpanded() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    if (group != null && group.stacked) return _buildGroup(context, group);
    final canOpen =
        widget.interactive &&
        widget.previewMode == NotificationPreviewMode.full &&
        widget.onDefaultAction != null &&
        widget.notification.opensApp;
    final card = NotificationCard(
      notification: widget.notification,
      mobile: true,
      announce: widget.announce,
      groupedBackdrop: widget.groupedBackdrop,
      cachedBackdrop: widget.cachedBackdrop,
      expanded: _expanded,
      showActions: _expanded || widget.notification.incomingCall,
      previewMode: widget.previewMode,
      fade: widget.fade,
      onDefaultAction: canOpen ? widget.onDefaultAction : null,
      onAction: widget.interactive ? widget.onAction : null,
      onSnooze: _expanded && widget.interactive ? widget.onSnooze : null,
      // As on Android, the pill in the corner says that there is more.
      cornerControl:
          widget.interactive &&
              widget.previewMode == NotificationPreviewMode.full
          ? _MobileNotificationDetailsButton(
              label: context.l10n.quickSettingsOpenDetails(
                widget.notification.summary,
              ),
              expanded: _expanded,
              onPressed: _toggleExpanded,
            )
          : null,
    );
    return Semantics(
      expanded: _expanded,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: !canOpen && widget.interactive ? _toggleExpanded : null,
        child: widget.surfaceBuilder?.call(context, card) ?? card,
      ),
    );
  }

  Widget _buildGroup(BuildContext context, DesktopNotificationGroup group) {
    final card = NotificationCard(
      notification: widget.notification,
      mobile: true,
      announce: widget.announce,
      groupedBackdrop: widget.groupedBackdrop,
      cachedBackdrop: widget.cachedBackdrop,
      showActions: false,
      previewMode: widget.previewMode,
      fade: widget.fade,
      group: group,
      onExpandGroup: widget.interactive ? widget.onExpandGroup : null,
      cornerControl: widget.interactive && widget.onExpandGroup != null
          ? _MobileNotificationDetailsButton(
              label: context.l10n.notificationGroupExpand(
                group.members.length,
                notificationAppName(widget.notification, context.l10n),
              ),
              count: group.members.length,
              expanded: false,
              onPressed: widget.onExpandGroup!,
            )
          : null,
    );
    return widget.surfaceBuilder?.call(context, card) ?? card;
  }
}

class _MobileNotificationDetailsButton extends StatelessWidget {
  const _MobileNotificationDetailsButton({
    required this.label,
    required this.expanded,
    required this.onPressed,
    this.count,
  });

  final String label;

  /// How many a group holds.
  final int? count;
  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final metrics = MobileUiMetrics.of(context);
    final scheme = GoogleLook.of(context);
    return Semantics(
      button: true,
      label: label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.all(
              metrics.visual(
                (MobileNotificationMetrics.detailsExtent -
                        MobileNotificationMetrics.detailsPill) /
                    2,
              ),
            ),
            child: Container(
              height: metrics.visual(MobileNotificationMetrics.detailsPill),
              padding: EdgeInsets.symmetric(horizontal: metrics.visual(5)),
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(
                  metrics.visual(MobileNotificationMetrics.detailsPill / 2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (count case final count?)
                    Padding(
                      padding: EdgeInsets.only(left: metrics.visual(5)),
                      child: Text(
                        '$count',
                        style: ShellText.base.copyWith(
                          fontFamily: GoogleLook.fontOf(context),
                          color: scheme.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          height: 1,
                        ),
                      ),
                    ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : Motion.pill,
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: scheme.onSurface,
                      size: metrics.visual(20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
