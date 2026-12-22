part of 'notification_banner.dart';

class NotificationCard extends StatelessWidget {
  const NotificationCard({
    required this.notification,
    super.key,
    this.previewMode = NotificationPreviewMode.full,
    this.announce = false,
    this.compact = false,
    this.mobile = false,
    this.groupedBackdrop = false,
    this.cachedBackdrop = false,
    this.expanded = false,
    this.showActions = true,
    this.group,
    this.onExpandGroup,
    this.onDismiss,
    this.onDefaultAction,
    this.onAction,
    this.onSnooze,
    this.fade,
    this.cornerControl,
  });

  final DesktopNotification notification;
  final NotificationPreviewMode previewMode;
  final bool announce;
  final bool compact;
  final bool mobile;
  final bool groupedBackdrop;

  /// Draw the enclosing [WindowBackdropCache]'s frost as the glass instead
  /// of filtering the live scene, when one is in scope.
  final bool cachedBackdrop;

  final bool expanded;
  final bool showActions;

  /// The stacked group this card, its newest member, stands for: a header
  /// with app, count and time, and lines for the next members.
  final DesktopNotificationGroup? group;

  /// A tap on a stacked card shows the group's members instead of opening.
  final VoidCallback? onExpandGroup;

  final VoidCallback? onDismiss;
  final VoidCallback? onDefaultAction;
  final ValueChanged<String>? onAction;

  /// Offers to put a phone card's notification off for a while.
  final ValueChanged<Duration>? onSnooze;

  /// A phone card's own fade: its live glass and its content fade apart,
  /// so the glass keeps blurring the scene behind it. An enclosing
  /// snapshot or opacity group would leave the blur nothing to read.
  final Animation<double>? fade;

  /// A phone card's control in its top right corner, such as the details
  /// chevron; the copy keeps clear of it.
  final Widget? cornerControl;

  @override
  Widget build(BuildContext context) {
    final theme = ShellTheme.of(context);
    final mobileMetrics = MobileUiMetrics.of(context);
    final visual = mobileMetrics.visual;
    final l10n = context.l10n;
    final appName = notificationAppName(notification, l10n);
    final fullPreview = previewMode == NotificationPreviewMode.full;
    final summary = fullPreview
        ? (notification.summary.isEmpty
              ? l10n.notificationGeneric
              : notification.summary)
        : l10n.notificationNew;
    final messages = notification.messages;
    final body = !fullPreview
        ? ''
        : messages.isEmpty
        ? plainNotificationBody(notification.body)
        : notificationMessageLines(messages, l10n, expanded ? null : 2);
    final stack = group?.stacked ?? false ? group : null;
    var hasDefaultAction = false;
    final namedActions = <DesktopNotificationAction>[];
    if (fullPreview && stack == null) {
      for (final action in notification.actions) {
        if (action.key != 'default') namedActions.add(action);
      }
      hasDefaultAction = onDefaultAction != null && notification.opensApp;
    }
    final code = mobile && fullPreview && stack == null && onAction != null
        ? verificationCodeIn('$summary $body')
        : null;
    final shownActions = showActions && onAction != null
        ? namedActions
        : const <DesktopNotificationAction>[];
    final semanticLabel = body.isEmpty
        ? l10n.notificationSemantics(appName, summary)
        : l10n.notificationSemanticsWithBody(appName, summary, body);
    final banner = !compact && !mobile;

    final panelSurface = banner || mobile;
    final radius = mobile
        ? MobileUiMetrics.notificationCorners(context)
        : BorderRadius.circular(banner ? 24 : theme.nestedPanelRadius);
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stack != null) ...[
          _NotificationGroupHeader(
            notification: notification,
            count: stack.members.length,
            mobile: mobile,
          ),
          SizedBox(
            height: mobile ? visual(MobileNotificationMetrics.copySpacing) : 4,
          ),
        ],
        if (banner && stack == null) ...[
          _BannerHeader(appName: appName, notification: notification),
          const SizedBox(height: 8),
        ],
        _NotificationBody(
          notification: notification,
          summary: mobile && !fullPreview ? appName : summary,
          body: mobile && !fullPreview ? l10n.notificationNew : body,
          // A group's header has the age already.
          showAge: stack == null,
          fullPreview: fullPreview,
          compact: compact,
          mobile: mobile,
          expanded: expanded,
        ),
        if (stack != null && fullPreview)
          for (final record in stack.members.skip(1).take(2))
            _NotificationGroupLine(
              notification: record.notification,
              mobile: mobile,
            ),
        if (fullPreview && notification.hasProgress) ...[
          SizedBox(
            height: mobile
                ? visual(MobileNotificationMetrics.sectionSpacing)
                : 11,
          ),
          _NotificationProgress(
            value: notification.progress,
            visualScale: mobile ? visual(1) : 1,
          ),
        ],
        if (code != null || shownActions.isNotEmpty || onSnooze != null) ...[
          SizedBox(
            height: mobile
                ? visual(MobileNotificationMetrics.sectionSpacing)
                : 11,
          ),
          _CardActions(
            spacing: mobile
                ? visual(MobileNotificationMetrics.actionSpacing)
                : 7,
            visualScale: visual(1),
            onSnooze: onSnooze,
            children: [
              if (code != null)
                _CopyCodeButton(code: code, visualScale: visual(1)),
              for (final action in shownActions)
                _NotificationActionButton(
                  label: action.label.isEmpty ? action.key : action.label,
                  mobile: mobile,
                  fontSize: mobile
                      ? MobileNotificationMetrics.actionFontSize
                      : 12,
                  visualScale: mobile ? visual(1) : 1,
                  onPressed: () => onAction!(action.key),
                ),
            ],
          ),
        ],
      ],
    );

    final corner = mobile ? cornerControl : null;
    // The pill lines up with the title; its touch target reaches past it.
    final cornerOffset = visual(
      MobileNotificationMetrics.horizontalContentInset -
          (MobileNotificationMetrics.detailsExtent -
                  MobileNotificationMetrics.detailsPill) /
              2,
    );
    final scheme = GoogleLook.of(context);
    final decoration = DecoratedBox(
      decoration: BoxDecoration(
        color: panelSurface
            ? scheme.surfaceContainerHigh
            : theme.cardColor(context.shellColors.surfaceContainerLow),
        borderRadius: radius,
        border: panelSurface
            ? null
            : Border.all(color: context.shellColors.hairlineSoft),
      ),
      child: Padding(
        padding: mobile
            ? mobileMetrics.visualInsets(
                left: MobileNotificationMetrics.horizontalContentInset,
                top: MobileNotificationMetrics.verticalContentInset,
                right: MobileNotificationMetrics.horizontalContentInset,
                bottom: MobileNotificationMetrics.verticalContentInset,
              )
            : banner
            ? const EdgeInsets.fromLTRB(16, 14, 16, 14)
            : EdgeInsets.fromLTRB(
                compact ? 12 : 14,
                compact ? 11 : 13,
                compact ? 10 : 12,
                compact ? 12 : 14,
              ),
        child: mobile
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NotificationArtwork(
                    notification: notification,
                    size: visual(MobileNotificationMetrics.leadingArtwork),
                    preferContentImage: fullPreview,
                  ),
                  SizedBox(width: visual(MobileNotificationMetrics.leadingGap)),
                  Expanded(
                    child: cornerControl == null
                        ? copy
                        : Padding(
                            padding: EdgeInsets.only(
                              right: visual(
                                stack == null
                                    ? MobileNotificationMetrics.detailsWidth
                                    : MobileNotificationMetrics
                                          .detailsCountWidth,
                              ),
                            ),
                            child: copy,
                          ),
                  ),
                  if (onDismiss != null)
                    _NotificationIconButton(
                      label: l10n.notificationDismiss,
                      icon: Icons.close_rounded,
                      visualScale: visual(1),
                      onPressed: onDismiss!,
                    ),
                ],
              )
            : copy,
      ),
    );
    final surface = corner == null
        ? decoration
        : Stack(
            fit: StackFit.passthrough,
            children: [
              decoration,
              Positioned(right: cornerOffset, top: cornerOffset, child: corner),
            ],
          );

    final content = mobile
        ? mobileCardGlass(
            context,
            surface: surface,
            radius: radius,
            cachedBackdrop: cachedBackdrop,
            groupedBackdrop: groupedBackdrop,
            fade: fade,
          )
        : surface;

    final expandGroup = stack == null ? null : onExpandGroup;
    final activate = expandGroup ?? (hasDefaultAction ? onDefaultAction : null);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: announce
          ? notification.urgency == DesktopNotificationUrgency.critical
                ? .alert
                : .status
          : null,
      button: activate != null,
      expanded: stack == null ? null : false,
      label: semanticLabel,
      onTap: activate,
      onDismiss: onDismiss,
      child: activate != null
          ? _NotificationActivator(
              semanticLabel: stack == null
                  ? l10n.notificationOpen(summary)
                  : l10n.notificationGroupExpand(stack.members.length, appName),
              onActivate: activate,
              borderRadius: radius,
              child: content,
            )
          : content,
    );
  }
}

/// A phone card's glass under [surface]: the enclosing
/// [WindowBackdropCache]'s frost when [cachedBackdrop] finds one, a live
/// blur otherwise. [fade] fades glass and content apart, as
/// [NotificationCard.fade] describes.
Widget mobileCardGlass(
  BuildContext context, {
  required Widget surface,
  required BorderRadius radius,
  bool cachedBackdrop = false,
  bool groupedBackdrop = false,
  Animation<double>? fade,
}) {
  final theme = ShellTheme.of(context);
  final cache = cachedBackdrop && theme.effectivePanelOpacity < 1.0
      ? WindowBackdropCache.maybeOf(context)
      : null;
  if (cache == null) {
    final reveal = NotificationReveal.maybeOf(context);
    final revealed = NotificationReveal.revealed(context, surface);
    return ShellBackdropBlur(
      grouped: groupedBackdrop,
      blur:
          !ShadeBackdropScene.sharesBlur(context) &&
          theme.effectivePanelOpacity < 1.0,
      separateChild: true,
      borderRadius: radius,
      opacity: fade,
      backdropOpacity: fade ?? reveal,
      child: revealed,
    );
  }
  // The shared frost replaces a live blur pass per card.
  final revealed = NotificationReveal.revealed(context, surface);
  return Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: WindowBackdropSlice(
          cache: cache,
          borderRadius: radius,
          glass: theme.windowGlassShading,
          opacity: fade ?? NotificationReveal.maybeOf(context),
          fadeOverlay: true,
        ),
      ),
      if (fade == null)
        revealed
      else
        FadeTransition(opacity: fade, child: revealed),
    ],
  );
}

/// A phone card's fill, wherever it shows.
BoxDecoration mobileCardDecoration(BuildContext context, BorderRadius radius) {
  return BoxDecoration(
    color: GoogleLook.of(context).surfaceContainerHigh,
    borderRadius: radius,
  );
}

/// The app and the time over a desktop banner.
class _BannerHeader extends StatelessWidget {
  const _BannerHeader({required this.appName, required this.notification});

  final String appName;
  final DesktopNotification notification;

  @override
  Widget build(BuildContext context) {
    final style = ShellText.base.copyWith(
      fontFamily: GoogleLook.fontOf(context),
      color: GoogleLook.of(context).onSurfaceVariant,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.2,
    );
    return Row(
      children: [
        Flexible(
          child: TrimmedEllipsisText(appName, maxLines: 1, style: style),
        ),
        if (notification.timeMs > 0)
          Text(
            ' · ${_notificationTime(context, DateTime.fromMillisecondsSinceEpoch(notification.timeMs))}',
            maxLines: 1,
            softWrap: false,
            style: style,
          ),
      ],
    );
  }
}

class _NotificationBody extends StatelessWidget {
  const _NotificationBody({
    required this.notification,
    required this.summary,
    required this.body,
    required this.fullPreview,
    required this.compact,
    this.showAge = true,
    this.mobile = false,
    this.expanded = false,
  });

  final DesktopNotification notification;
  final String summary;
  final String body;
  final bool fullPreview;
  final bool compact;
  final bool showAge;
  final bool mobile;
  final bool expanded;

  /// A phone card's age beside its title, as on Android.
  Widget _withAge(BuildContext context, Widget title) {
    if (!mobile || !showAge || !fullPreview || notification.timeMs <= 0) {
      return title;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(child: title),
        Text(
          ' · ${notificationAge(context, notification.timeMs)}',
          maxLines: 1,
          softWrap: false,
          style: ShellText.base.copyWith(
            fontFamily: GoogleLook.fontOf(context),
            color: context.shellColors.textSecondary,
            fontSize: MobileNotificationMetrics.groupHeaderFontSize,
            fontWeight: FontWeight.w400,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final visual = MobileUiMetrics.of(context).visual;
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _withAge(
          context,
          TrimmedEllipsisText(
            summary,
            maxLines: expanded ? null : (mobile ? 1 : 2),
            style: ShellText.cardTitle.copyWith(
              fontFamily: GoogleLook.fontOf(context),
              color: mobile ? context.shellColors.textPrimary : null,
              fontSize: mobile
                  ? MobileNotificationMetrics.titleFontSize
                  : (compact ? 13.5 : 14.5),
              fontWeight: FontWeight.w500,
              height: 1.2,
              letterSpacing: 0,
            ),
          ),
        ),
        if (body.isNotEmpty) ...[
          SizedBox(
            height: mobile ? visual(MobileNotificationMetrics.copySpacing) : 4,
          ),
          TrimmedEllipsisText(
            body,
            maxLines: expanded ? null : (mobile || compact ? 2 : 3),
            style: ShellText.base.copyWith(
              fontFamily: GoogleLook.fontOf(context),
              color: mobile
                  ? context.shellColors.textPrimary
                  : context.shellColors.textSecondary,
              fontSize: mobile
                  ? MobileNotificationMetrics.bodyFontSize
                  : (compact ? 12 : 12.5),
              fontWeight: FontWeight.w400,
              height: 1.34,
            ),
          ),
        ],
      ],
    );
    if (mobile) {
      return copy;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NotificationArtwork(
          notification: notification,
          size: compact ? 58 : 44,
          preferContentImage: fullPreview,
        ),
        const SizedBox(width: 14),
        Expanded(child: copy),
      ],
    );
  }
}

class _NotificationProgress extends StatelessWidget {
  const _NotificationProgress({required this.value, this.visualScale = 1});

  final int value;
  final double visualScale;

  @override
  Widget build(BuildContext context) {
    final normalized = value.clamp(0, 100).toInt();
    return Semantics(
      label: context.l10n.notificationProgress(normalized),
      value: context.l10n.settingsPercent(normalized),
      child: ClipRRect(
        borderRadius: context.shellTheme.borderRadius(2 * visualScale),
        child: SizedBox(
          height: MobileNotificationMetrics.progressHeight * visualScale,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: GoogleLook.tonalOf(context)),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: normalized / 100,
                child: ColoredBox(color: GoogleLook.of(context).primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A conversation's last [count] messages, one per line; all when null.
String notificationMessageLines(
  List<DesktopNotificationMessage> messages,
  AppLocalizations l10n, [
  int? count,
]) {
  final shown = count == null || messages.length <= count
      ? messages
      : messages.sublist(messages.length - count);
  return [
    for (final message in shown)
      message.sender.isEmpty
          ? message.text
          : l10n.notificationMessage(message.sender, message.text),
  ].join('\n');
}

/// App, count and time of the newest member, above a stacked group's card.
class _NotificationGroupHeader extends StatelessWidget {
  const _NotificationGroupHeader({
    required this.notification,
    required this.count,
    required this.mobile,
  });

  final DesktopNotification notification;
  final int count;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final appName = notificationAppName(notification, l10n);
    // A phone's card has the count in its corner.
    final header = mobile
        ? appName
        : l10n.notificationGroupHeader(appName, count);
    final time = notification.timeMs <= 0
        ? null
        : mobile
        ? notificationAge(context, notification.timeMs)
        : _notificationTime(
            context,
            DateTime.fromMillisecondsSinceEpoch(notification.timeMs),
          );
    return TrimmedEllipsisText(
      time == null ? header : '$header · $time',
      maxLines: 1,
      style: ShellText.base.copyWith(
        fontFamily: GoogleLook.fontOf(context),
        color: context.shellColors.textSecondary,
        fontSize: mobile ? MobileNotificationMetrics.groupHeaderFontSize : 11.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
    );
  }
}

/// `now`, `5m`, `3h` or `2d`, and the date after a week.
String notificationAge(BuildContext context, int timeMs) {
  final time = DateTime.fromMillisecondsSinceEpoch(timeMs);
  final age = DateTime.now().difference(time);
  if (age.inMinutes < 1) return 'now';
  if (age.inHours < 1) return '${age.inMinutes}m';
  if (age.inDays < 1) return '${age.inHours}h';
  if (age.inDays < 7) return '${age.inDays}d';
  return localizedShortDate(context, time);
}

String _notificationTime(BuildContext context, DateTime time) {
  final now = DateTime.now();
  final today =
      time.year == now.year && time.month == now.month && time.day == now.day;
  return today
      ? localizedTime(context, time)
      : localizedShortDate(context, time);
}

/// One more member of a stacked group, on a single line under the newest.
class _NotificationGroupLine extends StatelessWidget {
  const _NotificationGroupLine({
    required this.notification,
    required this.mobile,
  });

  final DesktopNotification notification;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messages = notification.messages;
    final detail = messages.isEmpty
        ? plainNotificationBody(notification.body)
        : notificationMessageLines(messages, l10n, 1);
    final visual = MobileUiMetrics.of(context).visual;
    final fontSize = mobile ? MobileNotificationMetrics.bodyFontSize : 12.0;
    return Padding(
      padding: EdgeInsets.only(
        top: mobile ? visual(MobileNotificationMetrics.copySpacing) : 3,
      ),
      child: TrimmedEllipsisText.spans(
        [
          TrimmedEllipsisSpan(
            notification.summary.isEmpty
                ? l10n.notificationGeneric
                : notification.summary,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (detail.isNotEmpty)
            TrimmedEllipsisSpan('  ${detail.split('\n').first}'),
        ],
        maxLines: 1,
        style: ShellText.base.copyWith(
          fontFamily: GoogleLook.fontOf(context),
          color: context.shellColors.textSecondary,
          fontSize: fontSize,
          fontWeight: FontWeight.w400,
          height: 1.3,
        ),
      ),
    );
  }
}

/// The code of a sign-in message, when [text] talks about one. A year isn't.
String? verificationCodeIn(String text) {
  final about = RegExp(
    r'\b(code|otp|pin|passcode|verif\w*|2fa|two-factor|one-time|'
    r'log-?in|sign[- ]in)\b',
    caseSensitive: false,
  );
  if (!about.hasMatch(text)) return null;
  final split = RegExp(r'\b(\d{3})[- ](\d{3})\b').firstMatch(text);
  if (split != null) return '${split[1]}${split[2]}';
  for (final match in RegExp(r'\b\d{4,8}\b').allMatches(text)) {
    final code = match[0]!;
    if (!RegExp(r'^(19|20)\d\d$').hasMatch(code)) return code;
  }
  return null;
}

/// Copies a sign-in code with one tap, and says that it did.
class _CopyCodeButton extends StatefulWidget {
  const _CopyCodeButton({required this.code, required this.visualScale});

  final String code;
  final double visualScale;

  @override
  State<_CopyCodeButton> createState() => _CopyCodeButtonState();
}

class _CopyCodeButtonState extends State<_CopyCodeButton> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) => _NotificationActionButton(
    label: _copied ? 'Copied' : 'Copy ${widget.code}',
    mobile: true,
    fontSize: MobileNotificationMetrics.actionFontSize,
    visualScale: widget.visualScale,
    onPressed: () {
      Clipboard.setData(ClipboardData(text: widget.code));
      setState(() => _copied = true);
    },
  );
}

/// A card's row of buttons. Snooze comes last and makes way for how long.
class _CardActions extends StatefulWidget {
  const _CardActions({
    required this.children,
    required this.spacing,
    required this.visualScale,
    this.onSnooze,
  });

  final List<Widget> children;
  final double spacing;
  final double visualScale;
  final ValueChanged<Duration>? onSnooze;

  static const lengths = {
    '15 min': Duration(minutes: 15),
    '1 hour': Duration(hours: 1),
    '3 hours': Duration(hours: 3),
  };

  @override
  State<_CardActions> createState() => _CardActionsState();
}

class _CardActionsState extends State<_CardActions> {
  bool _choosing = false;

  Widget _button(String label, VoidCallback onPressed) =>
      _NotificationActionButton(
        label: label,
        mobile: true,
        fontSize: MobileNotificationMetrics.actionFontSize,
        visualScale: widget.visualScale,
        onPressed: onPressed,
      );

  @override
  Widget build(BuildContext context) {
    final snooze = widget.onSnooze;
    final choosing = snooze != null && _choosing;
    final buttons = choosing
        ? [
            for (final MapEntry(key: label, value: length)
                in _CardActions.lengths.entries)
              _button(label, () => snooze(length)),
            _button('Cancel', () => setState(() => _choosing = false)),
          ]
        : [
            ...widget.children,
            if (snooze != null)
              _button('Snooze', () => setState(() => _choosing = true)),
          ];
    // What does not fit goes to the next line, never past the edge.
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Motion.pill,
      layoutBuilder: (current, previous) => Stack(
        children: [
          for (final old in previous)
            Positioned(left: 0, top: 0, right: 0, child: old),
          ?current,
        ],
      ),
      child: SizedBox(
        key: ValueKey(choosing),
        width: double.infinity,
        child: Wrap(
          spacing: widget.spacing,
          runSpacing: widget.spacing,
          children: buttons,
        ),
      ),
    );
  }
}
