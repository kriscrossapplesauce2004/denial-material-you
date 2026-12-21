import 'dart:async';
import 'dart:io';

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bar/clock_pill.dart';
import '../color/scheme.dart' show GlassTier;
import '../color/theme.dart';
import '../panels/clock_math.dart';
import '../widgets/glass.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'toast_math.dart';

/// Optional callback invoked when the user submits an `inline-reply` message
/// from a toast or ClockPanel card (wired to D-Bus `NotificationReplied` via
/// `dmy-daemon` or SDK when available).
final notificationReplyHookProvider =
    Provider<FutureOr<void> Function(int notificationId, String text)?>(
      (_) => null,
    );

/// Optional map of notification IDs to local image attachment file paths.
final notificationImagePathProvider = Provider<Map<int, String>>(
  (_) => const {},
);

/// Desktop Folding Glass Notification Toasts (`ShellSurfaceLayer.aboveWindows`):
/// - Up to 3 stacked `372 px` `GlassBox` toasts at `(right: 8, top: barThickness + 8)`.
/// - Suppressed on DND, locked, fullscreen, or open `ClockPanel`.
/// - Supports app icon, title + timestamp, body, optional image attachment,
///   freedesktop action buttons, and inline `inline-reply`.
/// - Swipe-right dismisses/clears; `×` or `6.5 s` timeout (paused on hover or
///   active reply input) folds geometry into `ClockPill`'s center, shrinking to
///   a `16 px` round bead and firing `ClockPill.ping()`.
class ToastOverlay extends ConsumerStatefulWidget {
  const ToastOverlay({
    required this.monitorId,
    required this.barThickness,
    this.locked = false,
    this.fullscreen = false,
    super.key,
  });

  final int monitorId;
  final double barThickness;
  final bool locked;
  final bool fullscreen;

  @override
  ConsumerState<ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends ConsumerState<ToastOverlay> {
  final Set<int> _foldedOrDismissedIds = {};
  final Set<int> _foldingIds = {};

  void _dismiss(int id, String? groupKey) {
    setState(() {
      _foldingIds.remove(id);
      _foldedOrDismissedIds.add(id);
    });
    final controller = ref.read(desktopNotificationsProvider.notifier);
    if (groupKey != null) {
      controller.dismissGroupFromHistory(groupKey);
    }
  }

  void _beginFold(int id) {
    if (_foldingIds.contains(id)) return;
    setState(() => _foldingIds.add(id));
  }

  void _completeFold(int id) {
    if (!mounted) return;
    setState(() {
      _foldingIds.remove(id);
      _foldedOrDismissedIds.add(id);
    });
    ClockPill.ping(widget.monitorId);
  }

  @override
  Widget build(BuildContext context) {
    final notifState = ref.watch(desktopNotificationsProvider);
    final suppressed = shouldSuppressToasts(
      doNotDisturb: notifState.doNotDisturb,
      locked: widget.locked,
      fullscreen: widget.fullscreen,
      clockPanelOpen: ClockPill.isOpenFor(widget.monitorId),
    );
    if (suppressed) return const SizedBox.shrink();

    final imagePaths = ref.watch(notificationImagePathProvider);
    final activeList = notifState.active.values.toList()
      ..sort((a, b) => b.timeMs.compareTo(a.timeMs));

    // Clean up tracked IDs no longer in active notifications.
    final liveIds = {for (final n in activeList) n.id};
    _foldedOrDismissedIds.removeWhere((id) => !liveIds.contains(id));
    _foldingIds.removeWhere((id) => !liveIds.contains(id));

    final visible = [
      for (final n in activeList)
        if (!_foldedOrDismissedIds.contains(n.id)) n,
    ].take(ToastLayout.maxVisible).toList(growable: false);

    if (visible.isEmpty) return const SizedBox.shrink();

    final groupKeyById = <int, String>{};
    for (final g in notifState.groups) {
      for (final member in g.members) {
        groupKeyById[member.notification.id] = g.key;
      }
    }

    final clockCenter = ClockPill.centerOf(widget.monitorId);
    final now = DateTime.now();

    return Positioned(
      right: ToastLayout.rightMargin,
      top: widget.barThickness + ToastLayout.topGap,
      width: ToastLayout.width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < visible.length; i++)
            Padding(
              key: ValueKey('toast-${visible[i].id}'),
              padding: EdgeInsets.only(
                bottom: i == visible.length - 1 ? 0 : ToastLayout.stackGap,
              ),
              child: _FoldingToastCard(
                notification: visible[i],
                now: now,
                folding: _foldingIds.contains(visible[i].id),
                targetClockCenter: clockCenter,
                imagePath: imagePaths[visible[i].id],
                onRequestFold: () => _beginFold(visible[i].id),
                onFoldComplete: () => _completeFold(visible[i].id),
                onSwipeDismiss: () =>
                    _dismiss(visible[i].id, groupKeyById[visible[i].id]),
              ),
            ),
        ],
      ),
    );
  }
}

class _FoldingToastCard extends ConsumerStatefulWidget {
  const _FoldingToastCard({
    required this.notification,
    required this.now,
    required this.folding,
    required this.targetClockCenter,
    required this.imagePath,
    required this.onRequestFold,
    required this.onFoldComplete,
    required this.onSwipeDismiss,
  });

  final DesktopNotification notification;
  final DateTime now;
  final bool folding;
  final Offset? targetClockCenter;
  final String? imagePath;
  final VoidCallback onRequestFold;
  final VoidCallback onFoldComplete;
  final VoidCallback onSwipeDismiss;

  @override
  ConsumerState<_FoldingToastCard> createState() => _FoldingToastCardState();
}

class _FoldingToastCardState extends ConsumerState<_FoldingToastCard>
    with SingleTickerProviderStateMixin {
  final _cardKey = GlobalKey();
  final _replyController = TextEditingController();
  final _replyFocus = FocusNode();
  Timer? _autoTimer;
  var _hovered = false;
  var _replyOpen = false;
  var _swipeDx = 0.0;
  var _foldNotified = false;
  Offset? _foldVector;

  @override
  void initState() {
    super.initState();
    _replyFocus.addListener(_syncTimer);
    _startTimer();
  }

  @override
  void didUpdateWidget(_FoldingToastCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.folding && widget.folding) {
      _autoTimer?.cancel();
      _captureFoldVector();
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _replyController.dispose();
    _replyFocus
      ..removeListener(_syncTimer)
      ..dispose();
    super.dispose();
  }

  void _captureFoldVector() {
    final target = widget.targetClockCenter;
    if (target == null) return;
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return;
    final center = (box.localToGlobal(Offset.zero) & box.size).center;
    _foldVector = target - center;
  }

  void _startTimer() {
    _autoTimer?.cancel();
    if (widget.folding || _hovered || _replyFocus.hasFocus || _replyOpen) {
      return;
    }
    _autoTimer = Timer(ToastLayout.autoTimeout, () {
      if (mounted && !_hovered && !_replyFocus.hasFocus && !_replyOpen) {
        widget.onRequestFold();
      }
    });
  }

  void _syncTimer() {
    if (_hovered || _replyFocus.hasFocus || _replyOpen || widget.folding) {
      _autoTimer?.cancel();
    } else {
      _startTimer();
    }
  }

  void _submitReply() {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;
    final hook = ref.read(notificationReplyHookProvider);
    hook?.call(widget.notification.id, text);
    ref
        .read(desktopNotificationsProvider.notifier)
        .invokeAction(widget.notification.id, 'inline-reply');
    _replyController.clear();
    setState(() => _replyOpen = false);
    widget.onRequestFold();
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final controller = ref.read(desktopNotificationsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final n = widget.notification;
    final app = n.appName.trim().isEmpty ? 'App' : n.appName.trim();
    final iconKey = n.desktopEntry.isNotEmpty ? n.desktopEntry : app;
    final title = n.summary.trim().isNotEmpty ? n.summary.trim() : app;
    final body = n.body.trim();
    final time = n.timeMs > 0
        ? formatNotificationTimestamp(
            DateTime.fromMillisecondsSinceEpoch(n.timeMs),
            widget.now,
          )
        : 'now';
    final actions = [
      for (final a in n.actions)
        if (a.key != 'default') a,
    ].take(3).toList(growable: false);
    final hasReply = actions.any((a) => isReplyActionKey(a.key, a.label));

    return SpringValue(
      value: widget.folding ? 1.0 : 0.0,
      from: 0.0,
      spring: LiquidSprings.growOut,
      builder: (context, foldT, child) {
        final t = foldT.clamp(0.0, 1.0);
        if (widget.folding && t >= 0.96 && !_foldNotified) {
          _foldNotified = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onFoldComplete();
          });
        }
        final vec = _foldVector ?? const Offset(120, -48);
        final dx = vec.dx * t + _swipeDx;
        final dy = vec.dy * t;
        final scale =
            1.0 - (1.0 - ToastLayout.beadDiameter / ToastLayout.width) * t;
        final radius =
            ToastLayout.restingRadius +
            (ToastLayout.beadDiameter / 2 - ToastLayout.restingRadius) * t;

        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(
            scale: scale.clamp(0.04, 1.05),
            alignment: Alignment.topRight,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: child,
            ),
          ),
        );
      },
      child: MouseRegion(
        onEnter: (_) {
          _hovered = true;
          _syncTimer();
        },
        onExit: (_) {
          _hovered = false;
          _syncTimer();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) {
            if (d.delta.dx > 0 || _swipeDx > 0) {
              setState(
                () => _swipeDx = (_swipeDx + d.delta.dx).clamp(0.0, 320.0),
              );
            }
          },
          onHorizontalDragEnd: (d) {
            if (_swipeDx > 96 || d.velocity.pixelsPerSecond.dx > 500) {
              widget.onSwipeDismiss();
            } else {
              setState(() => _swipeDx = 0.0);
            }
          },
          onHorizontalDragCancel: () => setState(() => _swipeDx = 0.0),
          child: KeyedSubtree(
            key: _cardKey,
            child: GlassBox(
              tier: GlassTier.panel,
              solidFill: MaterialYouScope.of(context).sys.panel,
              radius: ToastLayout.restingRadius,
              shadow: true,
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox.square(
                          dimension: 32,
                          child: services.buildApplicationIcon(
                            context,
                            iconKey,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            splashFactory: NoSplash.splashFactory,
                            onTap: () {
                              controller.invokeDefaultAction(n.id);
                              widget.onRequestFold();
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$app · $time',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleSmall?.copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (body.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    body,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Squash(
                          child: InkWell(
                            splashFactory: NoSplash.splashFactory,
                            borderRadius: BorderRadius.circular(14),
                            onTap: widget.onRequestFold,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.imagePath case final imgPath?
                        when imgPath.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 132),
                          child: Image.file(
                            File(imgPath),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ],
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final action in actions)
                            _ToastActionChip(
                              label: action.label,
                              primary: isPrimaryActionKey(
                                action.key,
                                action.label,
                              ),
                              subtle: isSubtleActionKey(
                                action.key,
                                action.label,
                              ),
                              onTap: () {
                                if (isReplyActionKey(
                                  action.key,
                                  action.label,
                                )) {
                                  setState(() => _replyOpen = !_replyOpen);
                                  _syncTimer();
                                  if (_replyOpen) {
                                    _replyFocus.requestFocus();
                                  }
                                } else {
                                  controller.invokeAction(n.id, action.key);
                                  widget.onRequestFold();
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                    if (hasReply && _replyOpen) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              contextMenuBuilder: shellTextMenu,
                              controller: _replyController,
                              focusNode: _replyFocus,
                              onSubmitted: (_) => _submitReply(),
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurface,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Reply…',
                                filled: true,
                                fillColor: scheme.onSurface.withValues(
                                  alpha: 0.08,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Squash(
                            child: InkWell(
                              splashFactory: NoSplash.splashFactory,
                              borderRadius: BorderRadius.circular(14),
                              onTap: _submitReply,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.send_rounded,
                                  size: 16,
                                  color: scheme.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastActionChip extends StatelessWidget {
  const _ToastActionChip({
    required this.label,
    required this.primary,
    required this.subtle,
    required this.onTap,
  });

  final String label;
  final bool primary;
  final bool subtle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = primary
        ? scheme.primary
        : subtle
        ? Colors.transparent
        : scheme.onSurface.withValues(alpha: 0.10);
    final fg = primary
        ? scheme.onPrimary
        : subtle
        ? scheme.onSurfaceVariant
        : scheme.onSurface;
    return Squash(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
