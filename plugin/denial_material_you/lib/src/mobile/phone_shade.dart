import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/liquid_slider.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import '../widgets/water_reveal.dart';
import 'mobile_contracts.dart';

const _kRobotoFlex = 'RobotoFlex';
const _kSdkPackage = 'denial_flutter_sdk';

/// Denial Phone Split Shade uniting the Left Glass Notifications sheet
/// (`0..50%` pull zone) and the Right Converged Liquid Control Centre
/// (`50..100%` pull zone, Two-Step Accordion `E = 0..1`).
///
/// In portrait (`width < 680`), horizontal swipes spring smoothly between
/// Notifications and Controls on [LiquidSprings.slide]. In landscape
/// (`width >= 680`), both sheets render side-by-side with zero overlap.
class PhoneSplitShade extends StatefulWidget {
  const PhoneSplitShade({
    required this.viewport,
    required this.clockTimeLabel,
    required this.dateLabel,
    required this.notifications,
    required this.toggles,
    required this.brightness,
    required this.volume,
    required this.wifiConnected,
    required this.wifiLabel,
    required this.bluetoothConnected,
    required this.bluetoothLabel,
    this.initialPage = 1,
    this.initialExpansion = 0.0,
    this.doNotDisturb = false,
    this.media,
    this.onToggleDoNotDisturb,
    this.onClearAllNotifications,
    this.onDismissNotification,
    this.onNotificationAction,
    this.onNotificationReply,
    this.onToggleWifi,
    this.onToggleBluetooth,
    this.onBrightnessChanged,
    this.onVolumeChanged,
    this.onToggleTile,
    this.onMediaPlayPause,
    this.onMediaPrevious,
    this.onMediaNext,
    this.onDismissShade,
    super.key,
  });

  final MobileViewportGeometry viewport;
  final String clockTimeLabel;
  final String dateLabel;
  final List<MobileNotificationItem> notifications;
  final List<MobileQuickToggleItem> toggles;
  final double brightness;
  final double volume;
  final bool wifiConnected;
  final String wifiLabel;
  final bool bluetoothConnected;
  final String bluetoothLabel;

  /// `0` = Notifications, `1` = Controls (portrait mode).
  final int initialPage;

  /// Initial Two-Step Accordion expansion `E` in `[0, 1]`.
  final double initialExpansion;
  final bool doNotDisturb;
  final MobileMediaState? media;

  final VoidCallback? onToggleDoNotDisturb;
  final VoidCallback? onClearAllNotifications;
  final ValueChanged<String>? onDismissNotification;
  final void Function(String notificationId, String action)?
  onNotificationAction;
  final void Function(String notificationId, String replyText)?
  onNotificationReply;
  final VoidCallback? onToggleWifi;
  final VoidCallback? onToggleBluetooth;
  final ValueChanged<double>? onBrightnessChanged;
  final ValueChanged<double>? onVolumeChanged;
  final ValueChanged<String>? onToggleTile;
  final VoidCallback? onMediaPlayPause;
  final VoidCallback? onMediaPrevious;
  final VoidCallback? onMediaNext;
  final VoidCallback? onDismissShade;

  @override
  State<PhoneSplitShade> createState() => _PhoneSplitShadeState();
}

class _PhoneSplitShadeState extends State<PhoneSplitShade> {
  late int _activePage = widget.initialPage.clamp(0, 1);
  late double _expansionTarget = widget.initialExpansion.clamp(0.0, 1.0);
  double _dragAccumX = 0;

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    final delta = details.delta.dy / SplitShadeMetrics.pullLength;
    setState(() {
      _expansionTarget = (_expansionTarget + delta).clamp(0.0, 1.0);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    final vy = details.primaryVelocity ?? 0;
    if (vy < -900 && _expansionTarget <= 0.05) {
      widget.onDismissShade?.call();
      return;
    }
    setState(() {
      if (vy > 320) {
        _expansionTarget = 1.0;
      } else if (vy < -320) {
        _expansionTarget = 0.0;
      } else {
        _expansionTarget = _expansionTarget >= 0.5 ? 1.0 : 0.0;
      }
    });
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (widget.viewport.isSideBySide) return;
    _dragAccumX += details.delta.dx;
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (widget.viewport.isSideBySide) return;
    final vx = details.primaryVelocity ?? 0;
    final nextPage = vx < -260 || _dragAccumX < -56
        ? 1
        : (vx > 260 || _dragAccumX > 56 ? 0 : _activePage);
    _dragAccumX = 0;
    if (nextPage != _activePage) {
      HapticFeedback.selectionClick();
      setState(() => _activePage = nextPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      child: SpringValue(
        value: _expansionTarget,
        spring: LiquidSprings.slide,
        builder: (context, animatedExpansion, _) {
          final expansion = animatedExpansion.clamp(0.0, 1.0);
          final layout = computeSplitShadeLayout(
            viewport: widget.viewport,
            expansion: expansion,
          );

          if (layout.isSideBySide) {
            return SizedBox(
              width: widget.viewport.width,
              height: widget.viewport.height,
              child: Stack(
                children: [
                  Positioned(
                    left: layout.notificationsSheetRect.left,
                    top: layout.notificationsSheetRect.top,
                    width: layout.notificationsSheetRect.width,
                    height: layout.notificationsSheetRect.height,
                    child: PhoneNotificationsSheet(
                      clockTimeLabel: widget.clockTimeLabel,
                      dateLabel: widget.dateLabel,
                      notifications: widget.notifications,
                      doNotDisturb: widget.doNotDisturb,
                      sideBySide: true,
                      onToggleDoNotDisturb: widget.onToggleDoNotDisturb,
                      onClearAll: widget.onClearAllNotifications,
                      onDismissNotification: widget.onDismissNotification,
                      onAction: widget.onNotificationAction,
                      onReply: widget.onNotificationReply,
                    ),
                  ),
                  Positioned(
                    left: layout.controlsLayout.sheetRect.left,
                    top: layout.controlsLayout.sheetRect.top,
                    width: layout.controlsLayout.sheetRect.width,
                    height: layout.controlsLayout.sheetRect.height,
                    child: PhoneControlCentreSheet(
                      layout: layout.controlsLayout,
                      clockTimeLabel: widget.clockTimeLabel,
                      dateLabel: widget.dateLabel,
                      wifiConnected: widget.wifiConnected,
                      wifiLabel: widget.wifiLabel,
                      bluetoothConnected: widget.bluetoothConnected,
                      bluetoothLabel: widget.bluetoothLabel,
                      brightness: widget.brightness,
                      volume: widget.volume,
                      toggles: widget.toggles,
                      media: widget.media,
                      sideBySide: true,
                      onToggleWifi: widget.onToggleWifi,
                      onToggleBluetooth: widget.onToggleBluetooth,
                      onBrightnessChanged: widget.onBrightnessChanged,
                      onVolumeChanged: widget.onVolumeChanged,
                      onToggleTile: widget.onToggleTile,
                      onMediaPlayPause: widget.onMediaPlayPause,
                      onMediaPrevious: widget.onMediaPrevious,
                      onMediaNext: widget.onMediaNext,
                      onToggleExpansion: () => setState(() {
                        _expansionTarget = _expansionTarget < 0.5 ? 1.0 : 0.0;
                      }),
                    ),
                  ),
                ],
              ),
            );
          }

          return SizedBox(
            width: widget.viewport.width,
            height: widget.viewport.height,
            child: SpringValue(
              value: _activePage.toDouble(),
              spring: LiquidSprings.slide,
              builder: (context, pageOffset, _) {
                final w = widget.viewport.width;
                return Stack(
                  children: [
                    Positioned(
                      left: -pageOffset * w,
                      top: 0,
                      width: w,
                      height: widget.viewport.height,
                      child: PhoneNotificationsSheet(
                        clockTimeLabel: widget.clockTimeLabel,
                        dateLabel: widget.dateLabel,
                        notifications: widget.notifications,
                        doNotDisturb: widget.doNotDisturb,
                        sideBySide: false,
                        onToggleDoNotDisturb: widget.onToggleDoNotDisturb,
                        onClearAll: widget.onClearAllNotifications,
                        onDismissNotification: widget.onDismissNotification,
                        onAction: widget.onNotificationAction,
                        onReply: widget.onNotificationReply,
                      ),
                    ),
                    Positioned(
                      left: (1.0 - pageOffset) * w,
                      top: 0,
                      width: w,
                      height: layout.controlsLayout.sheetRect.height,
                      child: PhoneControlCentreSheet(
                        layout: layout.controlsLayout,
                        clockTimeLabel: widget.clockTimeLabel,
                        dateLabel: widget.dateLabel,
                        wifiConnected: widget.wifiConnected,
                        wifiLabel: widget.wifiLabel,
                        bluetoothConnected: widget.bluetoothConnected,
                        bluetoothLabel: widget.bluetoothLabel,
                        brightness: widget.brightness,
                        volume: widget.volume,
                        toggles: widget.toggles,
                        media: widget.media,
                        sideBySide: false,
                        onToggleWifi: widget.onToggleWifi,
                        onToggleBluetooth: widget.onToggleBluetooth,
                        onBrightnessChanged: widget.onBrightnessChanged,
                        onVolumeChanged: widget.onVolumeChanged,
                        onToggleTile: widget.onToggleTile,
                        onMediaPlayPause: widget.onMediaPlayPause,
                        onMediaPrevious: widget.onMediaPrevious,
                        onMediaNext: widget.onMediaNext,
                        onToggleExpansion: () => setState(() {
                          _expansionTarget = _expansionTarget < 0.5 ? 1.0 : 0.0;
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// Left half of the Split Shade: `52 px` variable `RobotoFlex` clock
/// (`wght: 300, wdth: 60`), grouped `24/8 px` stacks, swipe-to-dismiss, inline
/// reply, DND toggle, and Clear all pill.
class PhoneNotificationsSheet extends StatefulWidget {
  const PhoneNotificationsSheet({
    required this.clockTimeLabel,
    required this.dateLabel,
    required this.notifications,
    required this.doNotDisturb,
    required this.sideBySide,
    this.onToggleDoNotDisturb,
    this.onClearAll,
    this.onDismissNotification,
    this.onAction,
    this.onReply,
    super.key,
  });

  final String clockTimeLabel;
  final String dateLabel;
  final List<MobileNotificationItem> notifications;
  final bool doNotDisturb;
  final bool sideBySide;
  final VoidCallback? onToggleDoNotDisturb;
  final VoidCallback? onClearAll;
  final ValueChanged<String>? onDismissNotification;
  final void Function(String notificationId, String action)? onAction;
  final void Function(String notificationId, String replyText)? onReply;

  @override
  State<PhoneNotificationsSheet> createState() =>
      _PhoneNotificationsSheetState();
}

class _PhoneNotificationsSheetState extends State<PhoneNotificationsSheet> {
  String? _replyingId;
  final _replyController = TextEditingController();

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final borderRadius = widget.sideBySide
        ? BorderRadius.circular(28)
        : const BorderRadius.vertical(
            bottom: Radius.circular(SplitShadeMetrics.bottomCornerRadius),
          );

    return GlassBox(
      tier: GlassTier.panel,
      borderRadius: borderRadius,
      shadow: true,
      padding: const EdgeInsets.fromLTRB(18, 28, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.clockTimeLabel,
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: SplitShadeMetrics.notificationsClockSize,
                        height: 1.0,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontVariations: const [
                          FontVariation(
                            'wght',
                            SplitShadeMetrics.notificationsClockWeight,
                          ),
                          FontVariation(
                            'wdth',
                            SplitShadeMetrics.notificationsClockWidth,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.dateLabel,
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              GlassSurfaceCard(
                radius: 999,
                selected: widget.doNotDisturb,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                onTap: widget.onToggleDoNotDisturb,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.doNotDisturb
                          ? Symbols.doNotDisturbOnFilled
                          : Symbols.doNotDisturbOff,
                      size: 16,
                      color: widget.doNotDisturb
                          ? scheme.onSecondaryContainer
                          : scheme.onSurface,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Do Not Disturb',
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: widget.doNotDisturb
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: widget.notifications.isEmpty
                ? Center(
                    child: Text(
                      'No notifications',
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: widget.notifications.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final item = widget.notifications[index];
                      final isFirst = index == 0;
                      final isLast = index == widget.notifications.length - 1;
                      final radius = BorderRadius.vertical(
                        top: Radius.circular(
                          isFirst
                              ? SplitShadeMetrics.stackOuterRadius
                              : SplitShadeMetrics.stackInnerRadius,
                        ),
                        bottom: Radius.circular(
                          isLast
                              ? SplitShadeMetrics.stackOuterRadius
                              : SplitShadeMetrics.stackInnerRadius,
                        ),
                      );
                      return _SwipeableNotificationCard(
                        item: item,
                        borderRadius: radius,
                        tokens: tokens,
                        replying: _replyingId == item.id,
                        replyController: _replyController,
                        onDismiss: () =>
                            widget.onDismissNotification?.call(item.id),
                        onStartReply: () {
                          _replyController.clear();
                          setState(() {
                            _replyingId = _replyingId == item.id
                                ? null
                                : item.id;
                          });
                        },
                        onSubmitReply: () {
                          final text = _replyController.text.trim();
                          if (text.isNotEmpty) {
                            widget.onReply?.call(item.id, text);
                          }
                          _replyController.clear();
                          setState(() => _replyingId = null);
                        },
                        onAction: (action) =>
                            widget.onAction?.call(item.id, action),
                      );
                    },
                  ),
          ),
          if (widget.notifications.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: GlassSurfaceCard(
                radius: 999,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                onTap: widget.onClearAll,
                child: Text(
                  'Clear all',
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SwipeableNotificationCard extends StatefulWidget {
  const _SwipeableNotificationCard({
    required this.item,
    required this.borderRadius,
    required this.tokens,
    required this.replying,
    required this.replyController,
    required this.onDismiss,
    required this.onStartReply,
    required this.onSubmitReply,
    required this.onAction,
  });

  final MobileNotificationItem item;
  final BorderRadius borderRadius;
  final MaterialYouTokens tokens;
  final bool replying;
  final TextEditingController replyController;
  final VoidCallback onDismiss;
  final VoidCallback onStartReply;
  final VoidCallback onSubmitReply;
  final ValueChanged<String> onAction;

  @override
  State<_SwipeableNotificationCard> createState() =>
      _SwipeableNotificationCardState();
}

class _SwipeableNotificationCardState
    extends State<_SwipeableNotificationCard> {
  double _dragX = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onHorizontalDragUpdate: (d) => setState(() => _dragX += d.delta.dx),
      onHorizontalDragEnd: (d) {
        final vx = d.primaryVelocity ?? 0;
        if (_dragX.abs() > 96 || vx.abs() > 650) {
          HapticFeedback.lightImpact();
          widget.onDismiss();
        }
        setState(() => _dragX = 0);
      },
      child: SpringValue(
        value: _dragX,
        spring: LiquidSprings.slide,
        builder: (context, dx, child) =>
            Transform.translate(offset: Offset(dx, 0), child: child),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.tokens.glassCardFill,
            borderRadius: widget.borderRadius,
            border: Border.all(
              color: widget.tokens.glassRimHairline.withValues(alpha: 0.65),
              width: 0.75,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      widget.item.icon ?? Symbols.notifications,
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.item.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: _kRobotoFlex,
                          package: _kSdkPackage,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      widget.item.timestampLabel,
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.item.title,
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.item.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (widget.item.actions.isNotEmpty ||
                    widget.item.supportsInlineReply) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (widget.item.supportsInlineReply)
                        GlassSurfaceCard(
                          radius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          onTap: widget.onStartReply,
                          child: Text(
                            'Reply',
                            style: TextStyle(
                              fontFamily: _kRobotoFlex,
                              package: _kSdkPackage,
                              fontSize: 12,
                              color: scheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      for (final action in widget.item.actions)
                        GlassSurfaceCard(
                          radius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          onTap: () => widget.onAction(action),
                          child: Text(
                            action,
                            style: TextStyle(
                              fontFamily: _kRobotoFlex,
                              package: _kSdkPackage,
                              fontSize: 12,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                SpringHeight(
                  animateOn: widget.replying,
                  child: widget.replying
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  contextMenuBuilder: shellTextMenu,
                                  controller: widget.replyController,
                                  style: TextStyle(
                                    fontFamily: _kRobotoFlex,
                                    package: _kSdkPackage,
                                    fontSize: 13,
                                    color: scheme.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Write a reply…',
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onSubmitted: (_) => widget.onSubmitReply(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GlassSurfaceCard(
                                radius: 14,
                                selected: true,
                                padding: const EdgeInsets.all(8),
                                onTap: widget.onSubmitReply,
                                child: Icon(
                                  Symbols.sendFilled,
                                  size: 16,
                                  color: scheme.onSecondaryContainer,
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Right half of the Split Shade: Converged Liquid Control Centre driven by
/// [ControlCentreLayout] (`E = 0..1`, toggle scale strictly `>= 0.86`, zero
/// element overlap).
class PhoneControlCentreSheet extends StatelessWidget {
  const PhoneControlCentreSheet({
    required this.layout,
    required this.clockTimeLabel,
    required this.dateLabel,
    required this.wifiConnected,
    required this.wifiLabel,
    required this.bluetoothConnected,
    required this.bluetoothLabel,
    required this.brightness,
    required this.volume,
    required this.toggles,
    required this.sideBySide,
    this.media,
    this.onToggleWifi,
    this.onToggleBluetooth,
    this.onBrightnessChanged,
    this.onVolumeChanged,
    this.onToggleTile,
    this.onMediaPlayPause,
    this.onMediaPrevious,
    this.onMediaNext,
    this.onToggleExpansion,
    super.key,
  });

  final ControlCentreLayout layout;
  final String clockTimeLabel;
  final String dateLabel;
  final bool wifiConnected;
  final String wifiLabel;
  final bool bluetoothConnected;
  final String bluetoothLabel;
  final double brightness;
  final double volume;
  final List<MobileQuickToggleItem> toggles;
  final MobileMediaState? media;
  final bool sideBySide;

  final VoidCallback? onToggleWifi;
  final VoidCallback? onToggleBluetooth;
  final ValueChanged<double>? onBrightnessChanged;
  final ValueChanged<double>? onVolumeChanged;
  final ValueChanged<String>? onToggleTile;
  final VoidCallback? onMediaPlayPause;
  final VoidCallback? onMediaPrevious;
  final VoidCallback? onMediaNext;
  final VoidCallback? onToggleExpansion;

  Widget _positioned(MobileRect rect, Widget child) => Positioned(
    left: rect.left - layout.sheetRect.left,
    top: rect.top - layout.sheetRect.top,
    width: rect.width,
    height: rect.height,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final borderRadius = sideBySide
        ? BorderRadius.circular(28)
        : const BorderRadius.vertical(
            bottom: Radius.circular(SplitShadeMetrics.bottomCornerRadius),
          );

    return GlassBox(
      tier: GlassTier.panel,
      borderRadius: borderRadius,
      shadow: true,
      child: Stack(
        children: [
          _positioned(
            layout.headerRect,
            Row(
              children: [
                Text(
                  clockTimeLabel,
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: sideBySide ? 18 : 22,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: _kRobotoFlex,
                      package: _kSdkPackage,
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _positioned(
            layout.wifiTileRect,
            _SplitConnectivityTile(
              icon: wifiConnected ? Symbols.wifi : Symbols.wifiOff,
              title: 'Wi-Fi',
              subtitle: wifiLabel,
              active: wifiConnected,
              onTap: onToggleWifi,
            ),
          ),
          _positioned(
            layout.bluetoothTileRect,
            _SplitConnectivityTile(
              icon: bluetoothConnected
                  ? Symbols.bluetoothConnected
                  : Symbols.bluetoothDisabled,
              title: 'Bluetooth',
              subtitle: bluetoothLabel,
              active: bluetoothConnected,
              onTap: onToggleBluetooth,
            ),
          ),
          _positioned(
            layout.brightnessSliderRect,
            LiquidSlider(
              value: brightness,
              icon: Symbols.brightness6,
              label: 'Brightness',
              axis: Axis.vertical,
              onChanged: (v) => onBrightnessChanged?.call(v),
              onChangeEnd: (v) => onBrightnessChanged?.call(v),
            ),
          ),
          _positioned(
            layout.volumeSliderRect,
            LiquidSlider(
              value: volume,
              icon: Symbols.volumeUpFilled,
              label: 'Volume',
              axis: Axis.vertical,
              onChanged: (v) => onVolumeChanged?.call(v),
              onChangeEnd: (v) => onVolumeChanged?.call(v),
            ),
          ),
          for (
            var i = 0;
            i < layout.toggleRects.length && i < toggles.length;
            i++
          )
            _positioned(
              layout.toggleRects[i],
              WaterReveal(
                child: GlassSurfaceCard(
                  radius: 20,
                  selected: toggles[i].active,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  onTap: () => onToggleTile?.call(toggles[i].id),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Symbols.when(toggles[i].icon, on: toggles[i].active),
                        size: 20,
                        color: toggles[i].active
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        toggles[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: _kRobotoFlex,
                          package: _kSdkPackage,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: toggles[i].active
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          _positioned(
            layout.mediaCardRect,
            GlassSurfaceCard(
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Symbols.musicNote,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          media?.title ?? 'Nothing playing',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: _kRobotoFlex,
                            package: _kSdkPackage,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                        Text(
                          media?.artist ?? 'Media',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: _kRobotoFlex,
                            package: _kSdkPackage,
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Squash(
                    child: IconButton(
                      onPressed: onMediaPrevious,
                      icon: const Icon(Symbols.skipPreviousFilled, size: 20),
                      color: scheme.onSurface,
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                    ),
                  ),
                  Squash(
                    child: IconButton(
                      onPressed: onMediaPlayPause,
                      icon: Icon(
                        (media?.playing ?? false)
                            ? Symbols.pauseFilled
                            : Symbols.playArrowFilled,
                        size: 22,
                      ),
                      color: scheme.primary,
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                    ),
                  ),
                  Squash(
                    child: IconButton(
                      onPressed: onMediaNext,
                      icon: const Icon(Symbols.skipNextFilled, size: 20),
                      color: scheme.onSurface,
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _positioned(
            layout.handleRect,
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onToggleExpansion,
              child: Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.glassRimHighlight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplitConnectivityTile extends StatelessWidget {
  const _SplitConnectivityTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.active,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? scheme.onSecondaryContainer : scheme.onSurface;
    return GlassSurfaceCard(
      radius: 20,
      selected: active,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          Icon(Symbols.when(icon, on: active), size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: _kRobotoFlex,
                    package: _kSdkPackage,
                    fontSize: 11,
                    color: fg.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
