import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_assistant.dart';
import '../ai/ai_desktop.dart' show notificationsText;
import '../color/theme.dart';
import '../denial_settings.dart';
import '../launcher/launcher.dart' show showHostLauncher;
import '../omnibox/omnibox_controller.dart' show pendingOmniboxMode;
import '../omnibox/omnibox_models.dart' show OmniboxMode;
import '../overlays/toast_overlay.dart' show notificationReplyHookProvider;
import '../widgets/app_icon_disc.dart';
import '../widgets/expressive_shape.dart';
import '../widgets/flyout.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'clock_math.dart';

/// Session-scoped notification history populated whenever the user dismisses
/// individual alerts or taps "Clear all", backing the History subpage.
final sessionNotificationHistoryProvider =
    NotifierProvider<
      SessionNotificationHistoryController,
      SessionNotificationHistory
    >(SessionNotificationHistoryController.new);

class SessionNotificationHistoryController
    extends Notifier<SessionNotificationHistory> {
  @override
  SessionNotificationHistory build() => const SessionNotificationHistory();

  void recordRecords(
    Iterable<DesktopNotificationRecord> records,
    DateTime now,
  ) {
    final nowMs = now.millisecondsSinceEpoch;
    final entries = <NotificationHistoryEntry>[];
    for (final record in records) {
      final n = record.notification;
      if (!n.clearable) continue;
      final app = n.appName.trim().isEmpty ? 'App' : n.appName.trim();
      final iconKey = n.desktopEntry.isNotEmpty ? n.desktopEntry : app;
      final title = n.summary.trim().isNotEmpty ? n.summary.trim() : app;
      entries.add(
        NotificationHistoryEntry(
          id: n.id,
          appName: app,
          iconKey: iconKey,
          title: title,
          body: n.body.trim(),
          timestampMs: n.timeMs > 0 ? n.timeMs : nowMs,
          dismissedAtMs: nowMs,
          desktopEntry: n.desktopEntry,
        ),
      );
    }
    if (entries.isEmpty) return;
    state = state.record(entries);
  }

  void recordGroups(Iterable<DesktopNotificationGroup> groups, DateTime now) {
    recordRecords([for (final g in groups) ...g.members], now);
  }

  void remove(int id, int timestampMs) => state = state.remove(id, timestampMs);

  void clear() => state = state.clear();
}

enum _NotifPage { main, history, settings }

/// Googlebook OS Notifications flyout (`design/gbos/` & `may6.jpg` / `7a.jpg`):
/// - Solid `sys.panel` sheet (`408 px` wide, `32 px` corners)
/// - Stacked `sys.control` cards split into Alerting and `Silent` sections
/// - Per-card spring-rotating expand/collapse chevrons, OTP quick-copy chips,
///   themed swipe-to-dismiss, right-click actions, and inline reply
/// - Bottom footer pill row: History (left), Clear all (center), Settings (right)
class ClockPanel extends ConsumerStatefulWidget {
  const ClockPanel({required this.handle, this.monitorId, super.key});

  static const double width = PanelShellMetrics.width;

  final FlyoutHandle handle;
  final int? monitorId;

  @override
  ConsumerState<ClockPanel> createState() => _ClockPanelState();
}

class _ClockPanelState extends ConsumerState<ClockPanel> {
  var _page = _NotifPage.main;
  var _slideDirection = 1.0;
  var _markReadScheduled = false;

  void _go(_NotifPage next) {
    if (next == _page) return;
    setState(() {
      _slideDirection = next == _NotifPage.main ? -1.0 : 1.0;
      _page = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(
      desktopNotificationsProvider.select((s) => s.unreadCount),
    );
    if (unread > 0 && !_markReadScheduled) {
      _markReadScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _markReadScheduled = false;
        if (mounted) {
          ref.read(desktopNotificationsProvider.notifier).markAllRead();
        }
      });
    }

    void back() => _go(_NotifPage.main);
    final Widget page = switch (_page) {
      _NotifPage.main => _NotificationsMainView(
        handle: widget.handle,
        onOpenHistory: () => _go(_NotifPage.history),
        onOpenSettings: () => _go(_NotifPage.settings),
      ),
      _NotifPage.history => _NotificationsHistoryPage(
        monitorId: widget.monitorId,
        handle: widget.handle,
        onBack: back,
      ),
      _NotifPage.settings => _NotificationsSettingsPage(
        monitorId: widget.monitorId,
        handle: widget.handle,
        onBack: back,
      ),
    };

    return CallbackShortcuts(
      bindings: {
        if (_page != _NotifPage.main)
          const SingleActivator(LogicalKeyboardKey.backspace): back,
      },
      child: SpringHeight(
        spring: LiquidSprings.layout,
        animateOn: _page,
        child: ClipRect(
          child: _SlideSubpage(
            key: ValueKey(_page),
            fromOffsetX: _page == _NotifPage.main
                ? 0.0
                : _slideDirection * 40.0,
            child: page,
          ),
        ),
      ),
    );
  }
}

class _SlideSubpage extends StatelessWidget {
  const _SlideSubpage({
    required this.fromOffsetX,
    required this.child,
    super.key,
  });

  final double fromOffsetX;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (fromOffsetX == 0) return child;
    return SpringValue(
      from: 1.0,
      value: 0.0,
      spring: LiquidSprings.slide,
      builder: (context, t, content) {
        final dx = fromOffsetX * t;
        final scale = (1.0 - 0.04 * t.clamp(0.0, 1.0)).clamp(0.92, 1.02);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(dx, 0.0, 0.0, 1.0)
            ..scaleByDouble(scale, scale, 1.0, 1.0),
          child: content,
        );
      },
      child: child,
    );
  }
}

/// Joins stacked notification cards with `24 px` outer corners and `6 px`
/// inner corners (`7a.jpg`).
enum _StackSlot {
  only,
  top,
  middle,
  bottom;

  static _StackSlot of(int index, int count) {
    if (count <= 1) return only;
    if (index == 0) return top;
    if (index == count - 1) return bottom;
    return middle;
  }

  BorderRadius get radius {
    final rTop = this == only || this == _StackSlot.top
        ? PanelShellMetrics.cardOuterRadius
        : PanelShellMetrics.cardInnerRadius;
    final rBottom = this == only || this == _StackSlot.bottom
        ? PanelShellMetrics.cardOuterRadius
        : PanelShellMetrics.cardInnerRadius;
    return BorderRadius.vertical(
      top: Radius.circular(rTop),
      bottom: Radius.circular(rBottom),
    );
  }
}

// ---------------------------------------------------------------------------
// Main notifications view

class _NotificationsMainView extends ConsumerWidget {
  const _NotificationsMainView({
    required this.handle,
    required this.onOpenHistory,
    required this.onOpenSettings,
  });

  final FlyoutHandle handle;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final state = ref.watch(desktopNotificationsProvider);
    final controller = ref.read(desktopNotificationsProvider.notifier);
    final historyController = ref.read(
      sessionNotificationHistoryProvider.notifier,
    );
    final historyCount = ref.watch(
      sessionNotificationHistoryProvider.select((h) => h.entries.length),
    );

    final alerting = <DesktopNotificationGroup>[];
    final silent = <DesktopNotificationGroup>[];
    for (final group in state.groups) {
      final n = group.newest.notification;
      final isSilent = isSilentNotification(
        lowUrgency: n.urgency == DesktopNotificationUrgency.low,
        suppressSound: n.suppressSound,
        historyOnly: n.historyOnly,
        clearable: group.clearable,
      );
      if (isSilent) {
        silent.add(group);
      } else {
        alerting.add(group);
      }
    }

    final clearable = state.groups.any((g) => g.clearable);
    final empty = alerting.isEmpty && silent.isEmpty;

    void dismissGroup(DesktopNotificationGroup group) {
      historyController.recordGroups([group], now);
      controller.dismissGroupFromHistory(group.key);
    }

    void dismissMember(DesktopNotificationRecord record) {
      historyController.recordRecords([record], now);
      controller.dismissFromHistory(record.notification.id);
    }

    void clearAll() {
      historyController.recordGroups(state.groups, now);
      controller.clearAll();
    }

    Widget buildSection(
      List<DesktopNotificationGroup> items, {
      required bool expandLead,
    }) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: PanelShellMetrics.cardJointGap),
          SpringValue(
            key: ValueKey('enter-${items[i].key}'),
            from: 1.0,
            value: 0.0,
            spring: LiquidSprings.layout,
            builder: (context, t, card) {
              final dy = (8.0 + math.min(i, 4) * 5.0) * t;
              final scale = (1.0 - 0.025 * t.clamp(0.0, 1.0)).clamp(0.95, 1.02);
              return Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.identity()
                  ..translateByDouble(0.0, dy, 0.0, 1.0)
                  ..scaleByDouble(scale, scale, 1.0, 1.0),
                child: card,
              );
            },
            child: _NotificationCard(
              key: ValueKey(items[i].key),
              group: items[i],
              now: now,
              slot: _StackSlot.of(i, items.length),
              initiallyExpanded:
                  (expandLead && i == 0) ||
                  items[i].newest.notification.urgency ==
                      DesktopNotificationUrgency.critical ||
                  items[i].newest.notification.incomingCall,
              onOpen: (id) {
                controller.invokeDefaultAction(id);
                handle.close();
              },
              onAction: (id, key) {
                controller.invokeAction(id, key);
                handle.close();
              },
              onDismiss: items[i].clearable
                  ? () => dismissGroup(items[i])
                  : null,
              onDismissMember: dismissMember,
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(PanelShellMetrics.panelPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.doNotDisturb) ...[
            _DndBanner(onTurnOff: () => controller.setDoNotDisturb(false)),
            const SizedBox(height: PanelShellMetrics.sectionGap),
          ],
          Flexible(
            child: SpringHeight(
              spring: LiquidSprings.layout,
              child: empty
                  ? _EmptyNotificationsCard(dnd: state.doNotDisturb)
                  : SingleChildScrollView(
                      padding: EdgeInsets.zero,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (alerting.isNotEmpty)
                            buildSection(alerting, expandLead: true),
                          if (silent.isNotEmpty) ...[
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                10,
                                alerting.isNotEmpty ? 16 : 4,
                                10,
                                10,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    'Silent',
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.2,
                                      color: sys.onPanel,
                                      fontVariations: const [
                                        FontVariation('wght', 540),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${silent.length}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.2,
                                      color: sys.onPanelVariant,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            buildSection(silent, expandLead: false),
                          ],
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          _NotificationsFooterBar(
            dnd: state.doNotDisturb,
            clearable: clearable,
            hasHistory: historyCount > 0,
            onHistory: onOpenHistory,
            onClearAll: clearAll,
            onSettings: onOpenSettings,
            onSummarize: ref.watch(aiEnabledProvider) && !empty
                ? () {
                    final text = notificationsText(state);
                    if (text == null) return;
                    unawaited(
                      ref
                          .read(aiAssistantProvider.notifier)
                          .ask(
                            'What did I miss? Sum up what matters first.',
                            content: text,
                            about: 'Your notifications',
                          ),
                    );
                    handle.close();
                    pendingOmniboxMode = OmniboxMode.assistant;
                    showHostLauncher?.call();
                  }
                : null,
          ),
        ],
      ),
    );
  }
}

class _DndBanner extends StatelessWidget {
  const _DndBanner({required this.onTurnOff});

  final VoidCallback onTurnOff;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Material(
      color: sys.control,
      borderRadius: BorderRadius.circular(PanelShellMetrics.cardOuterRadius),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
        child: Row(
          children: [
            Icon(
              Icons.do_not_disturb_on_rounded,
              size: 18,
              color: sys.controlOn,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Do not disturb is on',
                style: TextStyle(
                  fontSize: 13.5,
                  color: sys.onPanel,
                  fontVariations: const [FontVariation('wght', 540)],
                ),
              ),
            ),
            _TextActionPill(label: 'Turn off', onPressed: onTurnOff),
          ],
        ),
      ),
    );
  }
}

class _EmptyNotificationsCard extends StatelessWidget {
  const _EmptyNotificationsCard({required this.dnd});

  final bool dnd;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Material(
      color: sys.control,
      borderRadius: BorderRadius.circular(PanelShellMetrics.cardOuterRadius),
      child: SizedBox(
        height: 92,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExpressiveShapeBox(
              shape: dnd ? ExpressiveShape.cookie9 : ExpressiveShape.cookie12,
              size: 42,
              color: sys.panel,
              hoverTilt: true,
              child: Center(
                child: Icon(
                  dnd
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_none_rounded,
                  size: 19,
                  color: dnd ? sys.controlOn : sys.onPanelVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No notifications',
                  style: TextStyle(
                    fontSize: 14.5,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 560)],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dnd ? 'Alerts are paused' : 'You’re all caught up',
                  style: TextStyle(fontSize: 12.5, color: sys.onPanelVariant),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Notification card (expanded & collapsed, matching may6.jpg & 7a.jpg)

class _NotificationCard extends ConsumerStatefulWidget {
  const _NotificationCard({
    required this.group,
    required this.now,
    required this.slot,
    required this.initiallyExpanded,
    required this.onOpen,
    required this.onAction,
    required this.onDismiss,
    required this.onDismissMember,
    super.key,
  });

  final DesktopNotificationGroup group;
  final DateTime now;
  final _StackSlot slot;
  final bool initiallyExpanded;
  final ValueChanged<int> onOpen;
  final void Function(int id, String key) onAction;
  final VoidCallback? onDismiss;
  final ValueChanged<DesktopNotificationRecord> onDismissMember;

  @override
  ConsumerState<_NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends ConsumerState<_NotificationCard> {
  final _replyController = TextEditingController();
  final _contextMenu = MenuController();
  late bool _expanded = widget.initiallyExpanded;
  var _hover = false;
  var _replyOpen = false;
  var _copiedCode = false;
  Timer? _copiedResetTimer;

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _replyController.dispose();
    super.dispose();
  }

  void _sendReply(int id) {
    final value = _replyController.text.trim();
    if (value.isEmpty) return;
    ref.read(notificationReplyHookProvider)?.call(id, value);
    widget.onAction(id, 'inline-reply');
    _replyController.clear();
    setState(() => _replyOpen = false);
  }

  void _copyToClipboard(String text, {bool markCodeCopied = false}) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    if (!markCodeCopied) return;
    _copiedResetTimer?.cancel();
    setState(() => _copiedCode = true);
    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedCode = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final group = widget.group;
    final n = group.newest.notification;
    final others = group.members.skip(1).toList(growable: false);
    final app = n.appName.trim().isEmpty ? 'App' : n.appName.trim();
    final iconKey = n.desktopEntry.isNotEmpty ? n.desktopEntry : app;
    final title = n.summary.trim().isNotEmpty ? n.summary.trim() : app;
    final body = n.body.trim();
    final age = n.timeMs > 0
        ? formatCompactNotificationAge(
            DateTime.fromMillisecondsSinceEpoch(n.timeMs),
            widget.now,
          )
        : '';
    final actions = [
      for (final a in n.actions)
        if (a.key != 'default') a,
    ].take(3).toList(growable: false);
    final otpCode = extractVerificationCode(title, body);
    final hasThumbnail =
        n.imageData != null || _validLocalImagePath(n.imagePath) != null;
    final isUrgent =
        n.urgency == DesktopNotificationUrgency.critical || n.incomingCall;
    final copyableText = body.isEmpty ? title : '$title\n$body';

    final cardSurface = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ShellMenuAnchor(
        controller: _contextMenu,
        debugLabel: 'Notification actions',
        menuChildren: [
          if (n.opensApp)
            MenuItemButton(
              leadingIcon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => widget.onOpen(n.id),
              child: Text('Open $app'),
            ),
          MenuItemButton(
            leadingIcon: Icon(
              _expanded ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
            ),
            onPressed: () => setState(() => _expanded = !_expanded),
            child: Text(_expanded ? 'Collapse' : 'Expand'),
          ),
          if (otpCode != null)
            MenuItemButton(
              leadingIcon: const Icon(Icons.pin_outlined),
              onPressed: () => _copyToClipboard(otpCode, markCodeCopied: true),
              child: Text('Copy code $otpCode'),
            ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.content_copy_rounded),
            onPressed: () => _copyToClipboard(copyableText),
            child: const Text('Copy text'),
          ),
          if (widget.onDismiss != null) ...[
            const Divider(),
            MenuItemButton(
              leadingIcon: const Icon(Icons.close_rounded),
              onPressed: widget.onDismiss,
              child: Text(group.stacked ? 'Dismiss group' : 'Dismiss'),
            ),
          ],
        ],
        builder: (context, menu, child) => GestureDetector(
          behavior: HitTestBehavior.translucent,
          onSecondaryTapUp: (details) =>
              menu.open(position: details.localPosition),
          child: child,
        ),
        child: Squash(
          scaleX: 0.014,
          scaleY: 0.024,
          kick: 3,
          child: Material(
            color: sys.control,
            shape: RoundedRectangleBorder(
              borderRadius: widget.slot.radius,
              side: isUrgent
                  ? BorderSide(
                      color: sys.controlOn.withValues(alpha: 0.55),
                      width: 1.25,
                    )
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => widget.onOpen(n.id),
              hoverColor: sys.onPanel.withValues(alpha: 0.06),
              splashFactory: NoSplash.splashFactory,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  _expanded ? 14 : 13,
                  12,
                  _expanded ? 14 : 13,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: _expanded
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        SpringValue(
                          value: _hover ? 1.06 : 1.0,
                          spring: LiquidSprings.stretch,
                          builder: (context, s, icon) => Transform.scale(
                            scale: s.clamp(0.92, 1.12),
                            child: icon,
                          ),
                          child: ExpressiveShapeBox(
                            shape: isUrgent
                                ? ExpressiveShape.cookie9
                                : _expanded
                                ? ExpressiveShape.squircle
                                : ExpressiveShape.circle,
                            size: 38,
                            child: AppIconDisc(
                              id: 'notif-$iconKey',
                              size: 38,
                              plateShape: 'bare',
                              icon: services.buildApplicationIcon(
                                context,
                                iconKey,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _expanded
                              ? _buildExpandedContent(
                                  sys: sys,
                                  app: app,
                                  age: age,
                                  title: title,
                                  body: body,
                                  n: n,
                                  isUrgent: isUrgent,
                                )
                              : _buildCollapsedContent(
                                  sys: sys,
                                  title: title,
                                  body: body,
                                  age: age,
                                  extraCount: others.length,
                                ),
                        ),
                        if (hasThumbnail) ...[
                          const SizedBox(width: 10),
                          _NotificationThumbnail(
                            notification: n,
                            size: _expanded ? 46 : 40,
                          ),
                        ],
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.onDismiss != null)
                              SpringValue(
                                value: _hover ? 1.0 : 0.0,
                                spring: LiquidSprings.bouncy,
                                builder: (context, t, btn) {
                                  final clamped = t.clamp(0.0, 1.0);
                                  if (clamped < 0.02) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      right: 4 * clamped,
                                    ),
                                    child: SizedBox(
                                      width: 24 * clamped,
                                      height: 24,
                                      child: OverflowBox(
                                        maxWidth: 24,
                                        maxHeight: 24,
                                        child: Transform.scale(
                                          scale: t.clamp(0.0, 1.18),
                                          child: btn,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                child: _CardCircleButton(
                                  tooltip: 'Dismiss',
                                  onPressed: widget.onDismiss!,
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15.5,
                                    color: sys.onPanel,
                                  ),
                                ),
                              ),
                            _ExpandChevronButton(
                              expanded: _expanded,
                              onPressed: () =>
                                  setState(() => _expanded = !_expanded),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SpringHeight(
                      spring: LiquidSprings.layout,
                      child: _expanded
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (others.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 50,
                                      top: 10,
                                      right: 2,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Divider(
                                          height: 1,
                                          color: sys.panel.withValues(
                                            alpha: 0.9,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        for (final record in others.take(4))
                                          _StackedMemberRow(
                                            record: record,
                                            now: widget.now,
                                            onTap: () => widget.onOpen(
                                              record.notification.id,
                                            ),
                                            onDismiss:
                                                record.notification.clearable
                                                ? () => widget.onDismissMember(
                                                    record,
                                                  )
                                                : null,
                                          ),
                                        if (others.length > 4)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                              left: 4,
                                            ),
                                            child: Text(
                                              '+${others.length - 4} more',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: sys.onPanelVariant,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                if (actions.isNotEmpty || otpCode != null)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 42,
                                      top: 8,
                                      right: 4,
                                    ),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        if (otpCode != null)
                                          _TextActionPill(
                                            icon: _copiedCode
                                                ? Icons.check_rounded
                                                : Icons.content_copy_rounded,
                                            label: _copiedCode
                                                ? 'Copied $otpCode'
                                                : 'Copy $otpCode',
                                            onPressed: () => _copyToClipboard(
                                              otpCode,
                                              markCodeCopied: true,
                                            ),
                                          ),
                                        for (final action in actions)
                                          _TextActionPill(
                                            label: action.label,
                                            subtle: isSubtleActionKey(
                                              action.key,
                                              action.label,
                                            ),
                                            onPressed: () {
                                              if (isReplyActionKey(
                                                action.key,
                                                action.label,
                                              )) {
                                                setState(
                                                  () =>
                                                      _replyOpen = !_replyOpen,
                                                );
                                              } else {
                                                widget.onAction(
                                                  n.id,
                                                  action.key,
                                                );
                                              }
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                if (_replyOpen)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      50,
                                      10,
                                      4,
                                      2,
                                    ),
                                    child: _InlineReplyField(
                                      controller: _replyController,
                                      onSend: () => _sendReply(n.id),
                                    ),
                                  ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.onDismiss == null) return cardSurface;
    return Dismissible(
      key: ValueKey('dismiss-${group.key}'),
      direction: DismissDirection.horizontal,
      background: _SwipeDismissPlate(
        radius: widget.slot.radius,
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: _SwipeDismissPlate(
        radius: widget.slot.radius,
        alignment: Alignment.centerRight,
      ),
      onDismissed: (_) => widget.onDismiss?.call(),
      child: cardSurface,
    );
  }

  Widget _buildCollapsedContent({
    required SystemRoles sys,
    required String title,
    required String body,
    required String age,
    required int extraCount,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.25,
                  color: sys.onPanel,
                  fontVariations: const [FontVariation('wght', 600)],
                ),
              ),
            ),
            if (age.isNotEmpty)
              Text(
                ' · $age',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.25,
                  color: sys.onPanelVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            if (extraCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: sys.panel,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '+$extraCount',
                  style: TextStyle(
                    fontSize: 11,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 600)],
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            body,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.3,
              color: sys.onPanelVariant,
              fontVariations: const [FontVariation('wght', 420)],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildExpandedContent({
    required SystemRoles sys,
    required String app,
    required String age,
    required String title,
    required String body,
    required DesktopNotification n,
    required bool isUrgent,
  }) {
    final meta = age.isEmpty ? app : '$app · $age';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (isUrgent) ...[
              Container(
                width: 6.5,
                height: 6.5,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: sys.controlOn,
                  shape: BoxShape.circle,
                ),
              ),
            ],
            Expanded(
              child: Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.2,
                  color: isUrgent ? sys.controlOn : sys.onPanelVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontVariations: isUrgent
                      ? const [FontVariation('wght', 600)]
                      : null,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.28,
            color: sys.onPanel,
            fontVariations: const [FontVariation('wght', 620)],
          ),
        ),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            body,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.38,
              color: sys.onPanel.withValues(alpha: 0.86),
              fontVariations: const [FontVariation('wght', 420)],
            ),
          ),
        ],
        if (n.messages.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (final msg in n.messages.reversed.take(3).toList().reversed)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text.rich(
                TextSpan(
                  children: [
                    if (msg.sender.trim().isNotEmpty)
                      TextSpan(
                        text: '${msg.sender.trim()}  ',
                        style: TextStyle(
                          color: sys.onPanel,
                          fontVariations: const [FontVariation('wght', 600)],
                        ),
                      ),
                    TextSpan(
                      text: msg.text,
                      style: TextStyle(
                        color: sys.onPanel.withValues(alpha: 0.86),
                      ),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.32),
              ),
            ),
        ],
        if (n.hasProgress) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (n.progress / 100.0).clamp(0.0, 1.0),
              minHeight: 5,
              color: sys.controlOn,
              backgroundColor: sys.panel,
            ),
          ),
        ],
      ],
    );
  }
}

class _SwipeDismissPlate extends StatelessWidget {
  const _SwipeDismissPlate({required this.radius, required this.alignment});

  final BorderRadius radius;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Container(
      decoration: BoxDecoration(
        color: sys.control.withValues(alpha: 0.55),
        borderRadius: radius,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: alignment,
      child: Icon(
        Icons.delete_outline_rounded,
        size: 20,
        color: sys.onPanelVariant,
      ),
    );
  }
}

class _ExpandChevronButton extends StatelessWidget {
  const _ExpandChevronButton({required this.expanded, required this.onPressed});

  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return _CardCircleButton(
      tooltip: expanded ? 'Collapse' : 'Expand',
      onPressed: onPressed,
      child: SpringValue(
        value: expanded ? 0.5 : 0.0,
        spring: LiquidSprings.layout,
        builder: (context, turns, icon) =>
            Transform.rotate(angle: turns * 2 * math.pi, child: icon),
        child: Icon(
          Icons.keyboard_arrow_down_rounded,
          size: 17,
          color: sys.onPanel,
        ),
      ),
    );
  }
}

class _StackedMemberRow extends StatefulWidget {
  const _StackedMemberRow({
    required this.record,
    required this.now,
    required this.onTap,
    this.onDismiss,
  });

  final DesktopNotificationRecord record;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback? onDismiss;

  @override
  State<_StackedMemberRow> createState() => _StackedMemberRowState();
}

class _StackedMemberRowState extends State<_StackedMemberRow> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final n = widget.record.notification;
    final title = n.summary.trim().isNotEmpty
        ? n.summary.trim()
        : n.body.trim();
    final body = n.summary.trim().isNotEmpty ? n.body.trim() : '';
    final age = n.timeMs > 0
        ? formatCompactNotificationAge(
            DateTime.fromMillisecondsSinceEpoch(n.timeMs),
            widget.now,
          )
        : '';
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(10),
        splashFactory: NoSplash.splashFactory,
        hoverColor: sys.onPanel.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        color: sys.onPanel.withValues(alpha: 0.94),
                        fontVariations: const [FontVariation('wght', 540)],
                      ),
                    ),
                    if (body.isNotEmpty)
                      Text(
                        body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.25,
                          color: sys.onPanelVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_hover && widget.onDismiss != null)
                _CardCircleButton(
                  tooltip: 'Dismiss',
                  onPressed: widget.onDismiss!,
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: sys.onPanel,
                  ),
                )
              else if (age.isNotEmpty)
                Text(
                  age,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: sys.onPanelVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardCircleButton extends StatelessWidget {
  const _CardCircleButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Squash(
          scaleX: 0.06,
          scaleY: 0.06,
          child: Material(
            color: sys.panel.withValues(alpha: sys.dark ? 0.85 : 0.72),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              hoverColor: sys.onPanel.withValues(alpha: 0.12),
              splashFactory: NoSplash.splashFactory,
              child: SizedBox.square(
                dimension: 24,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TextActionPill extends StatelessWidget {
  const _TextActionPill({
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtle = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final color = subtle ? sys.onPanelVariant : sys.controlOn;
    return Material(
      type: MaterialType.transparency,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        hoverColor: color.withValues(alpha: 0.12),
        splashFactory: NoSplash.splashFactory,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.15,
                  color: color,
                  fontVariations: const [FontVariation('wght', 600)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineReplyField extends StatelessWidget {
  const _InlineReplyField({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Row(
      children: [
        Expanded(
          child: TextField(
            contextMenuBuilder: shellTextMenu,
            controller: controller,
            autofocus: true,
            onSubmitted: (_) => onSend(),
            style: TextStyle(fontSize: 13.5, color: sys.onPanel),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Reply…',
              hintStyle: TextStyle(color: sys.onPanelVariant),
              filled: true,
              fillColor: sys.panel,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Squash(
          scaleX: 0.06,
          scaleY: 0.06,
          child: Material(
            color: sys.controlOn,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onSend,
              splashFactory: NoSplash.splashFactory,
              child: SizedBox.square(
                dimension: 34,
                child: Center(
                  child: Icon(
                    Icons.send_rounded,
                    size: 16,
                    color: sys.onControlOn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Notification content thumbnail (`7a.jpg` right-side rounded square preview)

String? _validLocalImagePath(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.startsWith('file://')) {
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.scheme == 'file') {
      final path = uri.toFilePath();
      return path.startsWith('/') ? path : null;
    }
    return null;
  }
  return trimmed.startsWith('/') ? trimmed : null;
}

class _NotificationThumbnail extends StatelessWidget {
  const _NotificationThumbnail({
    required this.notification,
    required this.size,
  });

  final DesktopNotification notification;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rawData = notification.imageData;
    final path = _validLocalImagePath(notification.imagePath);
    Widget? inner;
    if (rawData != null) {
      inner = _RawPixelImage(image: rawData);
    } else if (path != null) {
      final file = File(path);
      final cachePx = (size * MediaQuery.devicePixelRatioOf(context))
          .ceil()
          .clamp(32, 256);
      inner = Image.file(
        file,
        fit: BoxFit.cover,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    if (inner == null) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(dimension: size, child: inner),
    );
  }
}

class _RawPixelImage extends StatefulWidget {
  const _RawPixelImage({required this.image});

  final DesktopNotificationImageData image;

  @override
  State<_RawPixelImage> createState() => _RawPixelImageState();
}

class _RawPixelImageState extends State<_RawPixelImage> {
  ui.Image? _decoded;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(covariant _RawPixelImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.image, widget.image)) {
      _decoded?.dispose();
      _decoded = null;
      _decode();
    }
  }

  @override
  void dispose() {
    _decoded?.dispose();
    super.dispose();
  }

  void _decode() {
    final src = widget.image;
    if (src.width <= 0 ||
        src.height <= 0 ||
        src.bitsPerSample != 8 ||
        (src.channels != 3 && src.channels != 4)) {
      return;
    }
    final rgba = Uint8List(src.width * src.height * 4);
    for (var y = 0; y < src.height; y++) {
      final rowStart = y * src.rowStride;
      for (var x = 0; x < src.width; x++) {
        final s = rowStart + x * src.channels;
        if (s + src.channels > src.data.length) break;
        final d = (y * src.width + x) * 4;
        rgba[d] = src.data[s];
        rgba[d + 1] = src.data[s + 1];
        rgba[d + 2] = src.data[s + 2];
        rgba[d + 3] = src.channels == 4 && src.hasAlpha ? src.data[s + 3] : 255;
      }
    }
    ui.decodeImageFromPixels(
      rgba,
      src.width,
      src.height,
      ui.PixelFormat.rgba8888,
      (img) {
        if (!mounted) {
          img.dispose();
          return;
        }
        setState(() {
          _decoded?.dispose();
          _decoded = img;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = _decoded;
    if (img == null) return const SizedBox.shrink();
    return RawImage(image: img, fit: BoxFit.cover);
  }
}

// ---------------------------------------------------------------------------
// Footer action row (`may6.jpg` & `7a.jpg`: History | Clear all | Settings)

class _NotificationsFooterBar extends StatelessWidget {
  const _NotificationsFooterBar({
    required this.dnd,
    required this.clearable,
    required this.hasHistory,
    required this.onHistory,
    required this.onClearAll,
    required this.onSettings,
    this.onSummarize,
  });

  final bool dnd;
  final bool clearable;
  final bool hasHistory;
  final VoidCallback onHistory;
  final VoidCallback onClearAll;
  final VoidCallback onSettings;

  /// Null while the assistant is off or nothing is waiting.
  final VoidCallback? onSummarize;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return SizedBox(
      height: PanelShellMetrics.footerPillHeight,
      child: Row(
        children: [
          _FooterPillButton(
            width: PanelShellMetrics.footerIconPillWidth,
            tooltip: 'Notification history',
            label: 'Notification history',
            onPressed: onHistory,
            builder: (context, hovered) => Stack(
              clipBehavior: Clip.none,
              children: [
                SpringValue(
                  value: hovered ? -0.11 : 0.0,
                  spring: LiquidSprings.bouncy,
                  builder: (context, turns, icon) =>
                      Transform.rotate(angle: turns * 2 * math.pi, child: icon),
                  child: Icon(
                    Icons.history_rounded,
                    size: 20,
                    color: sys.onPanel,
                  ),
                ),
                if (hasHistory)
                  Positioned(
                    top: -1,
                    right: -2,
                    child: SpringValue(
                      from: 0.0,
                      value: 1.0,
                      spring: LiquidSprings.bouncy,
                      builder: (context, s, dot) =>
                          Transform.scale(scale: s.clamp(0.0, 1.3), child: dot),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: sys.controlOn,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (onSummarize case final summarize?) ...[
            const SizedBox(width: PanelShellMetrics.footerGap),
            _FooterPillButton(
              width: PanelShellMetrics.footerIconPillWidth,
              tooltip: 'Summarize',
              label: 'Summarize notifications',
              onPressed: summarize,
              builder: (context, _) => Icon(
                Icons.auto_awesome_rounded,
                size: 20,
                color: sys.onPanel,
              ),
            ),
          ],
          if (clearable) ...[
            const SizedBox(width: PanelShellMetrics.footerGap),
            Expanded(
              child: _FooterPillButton(
                label: 'Clear all notifications',
                onPressed: onClearAll,
                builder: (context, _) => Text(
                  'Clear all',
                  style: TextStyle(
                    fontSize: 14,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 540)],
                  ),
                ),
              ),
            ),
            const SizedBox(width: PanelShellMetrics.footerGap),
          ] else
            const Spacer(),
          _FooterPillButton(
            width: PanelShellMetrics.footerIconPillWidth,
            selected: dnd,
            tooltip: dnd
                ? 'Notification settings (Do not disturb on)'
                : 'Notification settings',
            label: 'Notification settings',
            onPressed: onSettings,
            builder: (context, hovered) => _BellSettingsIcon(hovered: hovered),
          ),
        ],
      ),
    );
  }
}

class _FooterPillButton extends StatefulWidget {
  const _FooterPillButton({
    required this.label,
    required this.onPressed,
    required this.builder,
    this.width,
    this.tooltip,
    this.selected = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget Function(BuildContext context, bool hovered) builder;
  final double? width;
  final String? tooltip;
  final bool selected;

  @override
  State<_FooterPillButton> createState() => _FooterPillButtonState();
}

class _FooterPillButtonState extends State<_FooterPillButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    // Material 3 Expressive tonal pill: morphs fill, ink, and corner shape
    // smoothly on a spatial spring (stadium at rest -> tightened 14 px pill
    // when active/selected).
    Widget button = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Squash(
        scaleX: 0.04,
        scaleY: 0.06,
        child: SpringValue(
          value: widget.selected ? 1.0 : 0.0,
          spring: LiquidSprings.layout,
          builder: (context, t, _) {
            final k = t.clamp(0.0, 1.0);
            final fill = Color.lerp(sys.control, sys.controlOn, k)!;
            final ink = Color.lerp(sys.onPanel, sys.onControlOn, k)!;
            final radius = 20.0 - 6.0 * k;
            return Material(
              color: fill,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onPressed,
                hoverColor: ink.withValues(alpha: 0.09),
                splashFactory: NoSplash.splashFactory,
                child: SizedBox(
                  width: widget.width,
                  height: PanelShellMetrics.footerPillHeight,
                  child: IconTheme.merge(
                    data: IconThemeData(color: ink),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: ink),
                      child: Center(child: widget.builder(context, _hovered)),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    button = Semantics(button: true, label: widget.label, child: button);
    return widget.tooltip == null
        ? button
        : Tooltip(message: widget.tooltip!, child: button);
  }
}

/// Bell with a compact settings badge in the upper right, matching the bottom-
/// right notification settings pill in `may6.jpg` and `7a.jpg`. Hovering spins
/// the settings gear on a Material 3 Expressive spring.
class _BellSettingsIcon extends StatelessWidget {
  const _BellSettingsIcon({this.hovered = false});

  final bool hovered;

  @override
  Widget build(BuildContext context) {
    final resolved = IconTheme.of(context).color;
    return SizedBox(
      width: 22,
      height: 20,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 0,
            bottom: 0,
            child: Icon(Icons.notifications_rounded, size: 18, color: resolved),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: SpringValue(
              value: hovered ? 0.18 : 0.0,
              spring: LiquidSprings.stretch,
              builder: (context, turns, icon) =>
                  Transform.rotate(angle: turns * 2 * math.pi, child: icon),
              child: Icon(Icons.settings_rounded, size: 10.5, color: resolved),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inline subpages (History & Notification settings)

class _SubpageHeader extends StatelessWidget {
  const _SubpageHeader({
    required this.title,
    required this.onBack,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          Tooltip(
            message: 'Back',
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onBack,
                hoverColor: sys.onPanel.withValues(alpha: 0.09),
                splashFactory: NoSplash.splashFactory,
                child: SizedBox.square(
                  dimension: 38,
                  child: Center(
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: sys.onPanel,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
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
                    fontSize: 16,
                    height: 1.15,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 600)],
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.2,
                      color: sys.onPanelVariant,
                    ),
                  ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _NotificationsHistoryPage extends ConsumerStatefulWidget {
  const _NotificationsHistoryPage({
    required this.monitorId,
    required this.handle,
    required this.onBack,
  });

  final int? monitorId;
  final FlyoutHandle handle;
  final VoidCallback onBack;

  @override
  ConsumerState<_NotificationsHistoryPage> createState() =>
      _NotificationsHistoryPageState();
}

class _NotificationsHistoryPageState
    extends ConsumerState<_NotificationsHistoryPage> {
  final _searchController = TextEditingController();
  var _query = '';
  (int, int)? _copiedKey;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _copyEntry(NotificationHistoryEntry entry) {
    final text = entry.body.isEmpty
        ? entry.title
        : '${entry.title}\n${entry.body}';
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    _copiedTimer?.cancel();
    setState(() => _copiedKey = (entry.id, entry.timestampMs));
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedKey = null);
    });
  }

  String? _matchingAppId(
    ShellServices services,
    NotificationHistoryEntry entry,
  ) {
    final target = entry.desktopEntry.trim().toLowerCase();
    if (target.isEmpty) return null;
    final cleanTarget = target.replaceFirst(RegExp(r'\.desktop$'), '');
    for (final app in ref.read(services.applications)) {
      final appId = app.appId.trim().toLowerCase().replaceFirst(
        RegExp(r'\.desktop$'),
        '',
      );
      if (appId == cleanTarget || app.id.trim().toLowerCase() == target) {
        return app.id;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final history = ref.watch(sessionNotificationHistoryProvider);
    final allEntries = history.entries;
    final needle = _query.trim().toLowerCase();
    final entries = needle.isEmpty
        ? allEntries
        : [
            for (final e in allEntries)
              if (e.appName.toLowerCase().contains(needle) ||
                  e.title.toLowerCase().contains(needle) ||
                  e.body.toLowerCase().contains(needle))
                e,
          ];

    return Padding(
      padding: const EdgeInsets.all(PanelShellMetrics.panelPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SubpageHeader(
            title: 'Notification history',
            subtitle: allEntries.isEmpty
                ? null
                : 'Dismissed this session · ${allEntries.length}',
            onBack: widget.onBack,
            action: allEntries.isNotEmpty
                ? _TextActionPill(
                    label: 'Clear',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                      ref
                          .read(sessionNotificationHistoryProvider.notifier)
                          .clear();
                    },
                  )
                : null,
          ),
          if (allEntries.length > 3) ...[
            const SizedBox(height: 8),
            TextField(
              contextMenuBuilder: shellTextMenu,
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(fontSize: 13.5, color: sys.onPanel),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Filter history…',
                hintStyle: TextStyle(color: sys.onPanelVariant),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: sys.onPanelVariant,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear filter',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: sys.onPanelVariant,
                        ),
                      )
                    : null,
                filled: true,
                fillColor: sys.control,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (entries.isEmpty)
            Material(
              color: sys.control,
              borderRadius: BorderRadius.circular(
                PanelShellMetrics.cardOuterRadius,
              ),
              child: SizedBox(
                height: 84,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 20,
                      color: sys.onPanelVariant,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      allEntries.isEmpty
                          ? 'No earlier notifications'
                          : 'No matching notifications',
                      style: TextStyle(
                        fontSize: 14,
                        color: sys.onPanelVariant,
                        fontVariations: const [FontVariation('wght', 500)],
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: PanelShellMetrics.cardJointGap),
                  itemBuilder: (context, i) {
                    final entry = entries[i];
                    final age = formatCompactNotificationAge(
                      DateTime.fromMillisecondsSinceEpoch(entry.timestampMs),
                      now,
                    );
                    final copied = _copiedKey == (entry.id, entry.timestampMs);
                    final appId = _matchingAppId(services, entry);
                    return _HistoryEntryCard(
                      entry: entry,
                      age: age,
                      slot: _StackSlot.of(i, entries.length),
                      copied: copied,
                      onCopy: () => _copyEntry(entry),
                      onOpenApp: appId != null
                          ? () {
                              widget.handle.close();
                              unawaited(
                                services.launchApplication(
                                  appId,
                                  monitorId: widget.monitorId,
                                ),
                              );
                            }
                          : null,
                      onRemove: () => ref
                          .read(sessionNotificationHistoryProvider.notifier)
                          .remove(entry.id, entry.timestampMs),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryEntryCard extends StatefulWidget {
  const _HistoryEntryCard({
    required this.entry,
    required this.age,
    required this.slot,
    required this.copied,
    required this.onCopy,
    required this.onRemove,
    this.onOpenApp,
  });

  final NotificationHistoryEntry entry;
  final String age;
  final _StackSlot slot;
  final bool copied;
  final VoidCallback onCopy;
  final VoidCallback onRemove;
  final VoidCallback? onOpenApp;

  @override
  State<_HistoryEntryCard> createState() => _HistoryEntryCardState();
}

class _HistoryEntryCardState extends State<_HistoryEntryCard> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final entry = widget.entry;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: sys.control,
        borderRadius: widget.slot.radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onCopy,
          hoverColor: sys.onPanel.withValues(alpha: 0.06),
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIconDisc(
                  id: 'hist-${entry.iconKey}',
                  size: 34,
                  icon: services.buildApplicationIcon(context, entry.iconKey),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.copied
                            ? 'Copied to clipboard'
                            : '${entry.appName} · ${widget.age}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: widget.copied
                              ? sys.controlOn
                              : sys.onPanelVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontVariations: widget.copied
                              ? const [FontVariation('wght', 600)]
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: sys.onPanel,
                          fontVariations: const [FontVariation('wght', 600)],
                        ),
                      ),
                      if (entry.body.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          entry.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: sys.onPanelVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_hover) ...[
                  const SizedBox(width: 6),
                  if (widget.onOpenApp != null) ...[
                    _CardCircleButton(
                      tooltip: 'Open ${entry.appName}',
                      onPressed: widget.onOpenApp!,
                      child: Icon(
                        Icons.open_in_new_rounded,
                        size: 13.5,
                        color: sys.onPanel,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  _CardCircleButton(
                    tooltip: 'Remove from history',
                    onPressed: widget.onRemove,
                    child: Icon(
                      Icons.close_rounded,
                      size: 14.5,
                      color: sys.onPanel,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsSettingsPage extends ConsumerWidget {
  const _NotificationsSettingsPage({
    required this.monitorId,
    required this.handle,
    required this.onBack,
  });

  final int? monitorId;
  final FlyoutHandle handle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final state = ref.watch(desktopNotificationsProvider);
    final controller = ref.read(desktopNotificationsProvider.notifier);
    final policyReady =
        ref.watch(shellSettingsSyncStatusProvider).phase ==
        ShellSettingsSyncPhase.ready;
    final showOnLock = state.lockPreview == NotificationPreviewMode.full;

    var silentCount = 0;
    for (final group in state.groups) {
      final n = group.newest.notification;
      if (isSilentNotification(
        lowUrgency: n.urgency == DesktopNotificationUrgency.low,
        suppressSound: n.suppressSound,
        historyOnly: n.historyOnly,
        clearable: group.clearable,
      )) {
        silentCount++;
      }
    }
    final activeCount = state.groups.length - silentCount;
    final subtitle = state.groups.isEmpty
        ? 'No active notifications'
        : '$activeCount alerting · $silentCount silent';

    final switchTheme = SwitchThemeData(
      splashRadius: 0,
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return sys.onControlOn;
        return sys.onPanelVariant;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return sys.controlOn;
        return sys.panel;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return sys.onPanelVariant.withValues(alpha: 0.45);
      }),
    );

    return Theme(
      data: Theme.of(context).copyWith(switchTheme: switchTheme),
      child: Padding(
        padding: const EdgeInsets.all(PanelShellMetrics.panelPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SubpageHeader(
              title: 'Notification settings',
              subtitle: subtitle,
              onBack: onBack,
            ),
            const SizedBox(height: 10),
            Material(
              color: sys.control,
              borderRadius: _StackSlot.top.radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => controller.setDoNotDisturb(!state.doNotDisturb),
                hoverColor: sys.onPanel.withValues(alpha: 0.06),
                splashFactory: NoSplash.splashFactory,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Icon(
                        state.doNotDisturb
                            ? Icons.do_not_disturb_on_rounded
                            : Icons.do_not_disturb_off_outlined,
                        size: 20,
                        color: state.doNotDisturb
                            ? sys.controlOn
                            : sys.onPanelVariant,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Do not disturb',
                              style: TextStyle(
                                fontSize: 14.5,
                                color: sys.onPanel,
                                fontVariations: const [
                                  FontVariation('wght', 560),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Silence pop-up alerts and banners',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: sys.onPanelVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: state.doNotDisturb,
                        onChanged: controller.setDoNotDisturb,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: PanelShellMetrics.cardJointGap),
            Material(
              color: sys.control,
              borderRadius: _StackSlot.middle.radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: policyReady
                    ? () => controller.setLockPreview(
                        showOnLock
                            ? NotificationPreviewMode.hidden
                            : NotificationPreviewMode.full,
                      )
                    : null,
                hoverColor: sys.onPanel.withValues(alpha: 0.06),
                splashFactory: NoSplash.splashFactory,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Icon(
                        showOnLock
                            ? Icons.lock_open_rounded
                            : Icons.lock_outline_rounded,
                        size: 20,
                        color: sys.onPanelVariant,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Lock screen previews',
                              style: TextStyle(
                                fontSize: 14.5,
                                color: sys.onPanel,
                                fontVariations: const [
                                  FontVariation('wght', 560),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              showOnLock
                                  ? 'Show full message content'
                                  : 'Hide content while locked',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: sys.onPanelVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: showOnLock,
                        onChanged: policyReady
                            ? (show) => controller.setLockPreview(
                                show
                                    ? NotificationPreviewMode.full
                                    : NotificationPreviewMode.hidden,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: PanelShellMetrics.cardJointGap),
            Material(
              color: sys.control,
              borderRadius: _StackSlot.bottom.radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  handle.close();
                  openDenialSettings(ref, services, monitorId: monitorId);
                },
                hoverColor: sys.onPanel.withValues(alpha: 0.06),
                splashFactory: NoSplash.splashFactory,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.settings_rounded,
                        size: 20,
                        color: sys.onPanelVariant,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'All notification settings',
                          style: TextStyle(
                            fontSize: 14.5,
                            color: sys.onPanel,
                            fontVariations: const [FontVariation('wght', 560)],
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: sys.onPanelVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
