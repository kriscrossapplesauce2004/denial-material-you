import 'package:denial_desktop_material_you/src/desktop/settings_application.dart'
    show openDenialSettingsPage;
import 'package:denial_desktop_material_you/src/state/notification_groups.dart';
import 'package:denial_desktop_material_you/src/state/reference_shell_controller.dart';

import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/controls.dart' show TrimmedEllipsisText;
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart' show DesktopNotificationUrgency;
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/rendering.dart'
    show WindowBackdropCache, WindowBackdropMotion;
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/tokens.dart' show ShellText;

import '../notification_banner.dart';
import '../notification_rows.dart';
import '../google/google_look.dart';
import '../mobile_ui_metrics.dart';
import 'notification_shade_list.dart';
import 'quick_settings_tiles.dart' show QuickSettingsIconButton;
import 'shade_backdrop_scene.dart';
import 'shade_dismiss_gesture.dart';
import 'shade_live_scope.dart';

/// A separate scrollable notification stack for the notification page.
/// Only a completed close rearms the staggered entrance, never a drag reversal.
class MobileNotificationHistory extends ConsumerStatefulWidget {
  const MobileNotificationHistory({
    required this.progress,
    required this.closed,
    this.active = true,
    this.live,
    super.key,
  });

  final Animation<double> progress;

  /// The shell is in its closed state (neither open nor actively dragging).
  /// The animation must also reach zero before the next entrance is armed.
  final bool closed;
  final bool active;

  /// True while the notification page is visible or animating. When false,
  /// the widget avoids watching live notification and media providers.
  /// Defaults to `active || !closed`.
  final bool? live;

  @override
  ConsumerState<MobileNotificationHistory> createState() =>
      _MobileNotificationHistoryState();
}

class _MobileNotificationHistoryState
    extends ConsumerState<MobileNotificationHistory>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  final ScrollController _scroll = ScrollController();
  final _rowMotion = _RowMotion();
  Animation<double>? _motionProgress;
  Listenable? _motion;
  bool _armed = true;
  bool _reducedMotion = false;
  bool _acknowledgeScheduled = false;
  bool _scopeLive = true;
  Widget? _frozen;

  @override
  void initState() {
    super.initState();
    _entrance = MotionController(
      vsync: this,
      duration:
          Motion.notificationHistorySlide +
          Motion.notificationHistoryStagger *
              Motion.notificationHistoryMaxStagger,
    );
    widget.progress.addListener(_observeProgress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scopeLive = ShadeLiveScope.of(context);
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) _entrance.value = 1;
    _observeProgress();
  }

  @override
  void didUpdateWidget(covariant MobileNotificationHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      oldWidget.progress.removeListener(_observeProgress);
      widget.progress.addListener(_observeProgress);
      _reveals.clear();
    }
    _observeProgress();
  }

  bool get _isLive =>
      (widget.live ?? (widget.active || !widget.closed)) && _scopeLive;

  void _observeProgress() {
    if (widget.closed && widget.progress.value <= 0) _armed = true;
    if (!_isLive) return;
    if (_armed && widget.progress.value > 0) {
      _armed = false;
      if (_reducedMotion) {
        _entrance.value = 1;
      } else {
        _entrance.forward(from: 0);
      }
    }
    _scheduleAcknowledgement();
  }

  void _scheduleAcknowledgement() {
    if (_acknowledgeScheduled || !widget.active || widget.progress.value <= 0) {
      return;
    }
    _acknowledgeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _acknowledgeScheduled = false;
      if (!mounted ||
          !widget.active ||
          widget.progress.value <= 0 ||
          ref.read(referenceShellProvider).lockLayerVisible) {
        return;
      }
      final state = ref.read(desktopNotificationsProvider);
      final controller = ref.read(desktopNotificationsProvider.notifier);
      // A notification already shown in the drawer must not pop up again
      // when the drawer closes. Its history and active actions remain intact.
      for (final id in state.bannerQueue) {
        controller.hideBanner(id);
      }
      if (widget.progress.value >= 1) controller.markAllRead();
    });
  }

  /// Everything that moves a card on screen without repainting it, for the
  /// cached glass slices: the shade, the entrance, scrolling, and row layout
  /// or dismissal. The same merge while the shade progress is unchanged.
  Listenable _motionFor(Animation<double> progress) {
    if (!identical(progress, _motionProgress)) {
      _motionProgress = progress;
      _motion = Listenable.merge([progress, _entrance, _scroll, _rowMotion]);
    }
    return _motion!;
  }

  @override
  Widget build(BuildContext context) {
    _scopeLive = ShadeLiveScope.of(context);
    if (!_isLive) {
      return _frozen ?? const SizedBox.shrink();
    }
    final state = ref.watch(desktopNotificationsProvider);
    final cachedGlass =
        context.shellTheme.effectivePanelOpacity < 1 &&
        WindowBackdropCache.maybeOf(context) != null;
    final controller = ref.read(desktopNotificationsProvider.notifier);
    final locked = ref.watch(
      referenceShellProvider.select((state) => state.lockLayerVisible),
    );
    final preview = locked ? state.lockPreview : NotificationPreviewMode.full;
    final groups = preview == NotificationPreviewMode.hidden
        ? const <DesktopNotificationGroup>[]
        : state.groups;
    // Locked, groups stay folded and history only shows.
    final opened = locked
        ? const <String>{}
        : ref.watch(expandedNotificationGroupsProvider);
    // What made no sound goes last, under a heading of its own: the null.
    final silent = [
      for (final group in groups)
        if (isSilentGroup(group)) group,
    ];
    final rows = <NotificationHistoryRow?>[
      ...notificationHistoryRows([
        for (final group in groups)
          if (!isSilentGroup(group)) group,
      ], opened),
      if (silent.isNotEmpty) null,
      ...notificationHistoryRows(silent, opened),
    ];
    // The playing media leads the list, as its own card.
    final media = ref.watch(
      mediaPlaybackProvider.select(
        (playback) => playback.value?.available ?? false,
      ),
    );
    final first = media ? 1 : 0;
    final indices = <Object, int>{
      if (media) mediaPlayerOpenKey: 0,
      for (var i = 0; i < rows.length; i++)
        rows[i]?.key ?? _silentKey: first + i,
    };
    _scheduleAcknowledgement();
    // Clamping physics only installs a scroll drag recognizer when content
    // actually overflows. Otherwise the parent moves the shade with the finger.
    return _frozen = ShadeDismissGesture(
      progress: widget.progress,
      canDrag: () =>
          _scroll.hasClients &&
          _scroll.position.hasContentDimensions &&
          _scroll.position.maxScrollExtent <= _scroll.position.minScrollExtent,
      child: WindowBackdropMotion(
        motion: _motionFor(widget.progress),
        child: CustomScrollView(
          key: const PageStorageKey('mobile-notification-history'),
          controller: _scroll,
          physics: const _HistoryScrollPhysics(),
          primary: false,
          clipBehavior: Clip.none,
          slivers: [
            NotificationShadeList(
              progress: widget.progress,
              entrance: _entrance,
              opaqueRows: cachedGlass,
              onRowsMoved: _rowMotion.moved,
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (media && index == 0) {
                    return _ColorOsNotificationReveal(
                      reveal: _revealOf(0),
                      index: 0,
                      cachedGlass: cachedGlass,
                      child: _HistoryMedia(
                        key: const ValueKey<Object>(mediaPlayerOpenKey),
                        showDetails: preview == NotificationPreviewMode.full,
                        onOpen: locked
                            ? null
                            : (from) {
                                openMediaPlayer(ref, from: from);
                                ref
                                    .read(referenceShellProvider.notifier)
                                    .closeQuickSettings();
                              },
                      ),
                    );
                  }
                  final rowIndex = index - first;
                  if (rowIndex == rows.length) {
                    final padding = MediaQuery.viewPaddingOf(context);
                    final metrics = MobileUiMetrics.of(context);
                    return _ColorOsNotificationReveal(
                      reveal: _revealOf(index),
                      index: index,
                      cachedGlass: cachedGlass,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          padding.left +
                              metrics.visual(
                                MobileNotificationCard.horizontalMargin,
                              ),
                          0,
                          padding.right +
                              metrics.visual(
                                MobileNotificationCard.horizontalMargin,
                              ),
                          metrics.visual(MobileNotificationMetrics.rowSpacing),
                        ),
                        child: Builder(
                          builder: (context) => NotificationReveal.revealed(
                            context,
                            const _HistoryFooter(),
                          ),
                        ),
                      ),
                    );
                  }
                  final row = rows[rowIndex];
                  final key = ValueKey<Object>(row?.key ?? _silentKey);
                  bool card(int index) =>
                      index >= 0 &&
                      index < rows.length &&
                      rows[index] != null &&
                      rows[index] is! NotificationGroupHeaderRow;
                  return _ColorOsNotificationReveal(
                    reveal: _revealOf(index),
                    index: index,
                    cachedGlass: cachedGlass,
                    child: NotificationStackScope(
                      above: card(rowIndex - 1),
                      below: card(rowIndex + 1),
                      child: switch (row) {
                        null => _SilentHeader(
                          key: key,
                          onClear:
                              locked || !silent.any((group) => group.clearable)
                              ? null
                              : () {
                                  for (final group in silent) {
                                    if (!group.clearable) continue;
                                    controller.dismissGroupFromHistory(
                                      group.key,
                                    );
                                  }
                                },
                        ),
                        NotificationGroupHeaderRow(:final group) =>
                          _HistoryGroupHeader(
                            key: key,
                            group: group,
                            onCollapse: () => ref
                                .read(
                                  expandedNotificationGroupsProvider.notifier,
                                )
                                .collapse(group.key),
                          ),
                        NotificationGroupRow(:final group) =>
                          _HistoryNotification(
                            key: key,
                            record: group.newest,
                            group: group,
                            preview: preview,
                            interactive: !locked,
                            onDismiss: () =>
                                controller.dismissGroupFromHistory(group.key),
                            onExpand: () => ref
                                .read(
                                  expandedNotificationGroupsProvider.notifier,
                                )
                                .expand(group.key),
                          ),
                        NotificationRow(:final record) => _HistoryNotification(
                          key: key,
                          record: record,
                          preview: preview,
                          interactive: !locked,
                          onDismiss: () => controller.dismissFromHistory(
                            record.notification.id,
                          ),
                          onOpen: () {
                            if (openNotification(ref, record.notification.id)) {
                              ref
                                  .read(referenceShellProvider.notifier)
                                  .closeQuickSettings();
                            }
                          },
                          onAction: (key) => controller.invokeAction(
                            record.notification.id,
                            key,
                          ),
                        ),
                      },
                    ),
                  );
                },
                childCount:
                    first + rows.length + (rows.isNotEmpty && !locked ? 1 : 0),
                findChildIndexCallback: (key) =>
                    key is ValueKey && indices.containsKey(key.value)
                    ? indices[key.value]
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Rows past the last stagger share one reveal.
  Animation<double> _revealOf(int index) {
    final stagger = index.clamp(0, Motion.notificationHistoryMaxStagger);
    return _reveals[stagger] ??= AnimationMin(
      _entrance.drive(
        Animatable.fromCallback(
          (entrance) => _ColorOsNotificationReveal.revealAt(entrance, stagger),
        ),
      ),
      // The finger fades them too, both ways.
      widget.progress.drive(CurveTween(curve: const Interval(0.3, 0.9))),
    );
  }

  final _reveals = <int, Animation<double>>{};

  @override
  void dispose() {
    widget.progress.removeListener(_observeProgress);
    _entrance.dispose();
    _scroll.dispose();
    _rowMotion.dispose();
    super.dispose();
  }
}

const _silentKey = 'silent';

/// As the desktop's notification centre sorts them: what came in without a
/// sound, and what an app keeps there while it works.
bool isSilentGroup(DesktopNotificationGroup group) {
  final newest = group.newest.notification;
  if (newest.incomingCall ||
      newest.urgency == DesktopNotificationUrgency.critical) {
    return false;
  }
  return newest.urgency == DesktopNotificationUrgency.low ||
      newest.suppressSound ||
      newest.historyOnly ||
      !group.clearable;
}

class _RowMotion extends ChangeNotifier {
  void moved() => notifyListeners();
}

/// Separate notification rows reveal with alpha, scale, and negative vertical
/// spacing. This mirrors ColorOS' NotificationPanelSeparateAnimation instead
/// of treating the notification center as a horizontally sliding drawer.
class _ColorOsNotificationReveal extends StatelessWidget {
  const _ColorOsNotificationReveal({
    required this.reveal,
    required this.index,
    required this.cachedGlass,
    required this.child,
  });

  /// The row's eased reveal: [revealAt] its stagger.
  final Animation<double> reveal;
  final int index;

  /// Over cached glass the row fades through [NotificationReveal], without
  /// an opacity layer, and its text scales as an image.
  final bool cachedGlass;
  final Widget child;

  /// The row's eased reveal at [entrance], after its stagger.
  static double revealAt(double entrance, int index) {
    final staggerIndex = index.clamp(0, Motion.notificationHistoryMaxStagger);
    final duration = Motion.notificationHistorySlide.inMilliseconds;
    final stagger = Motion.notificationHistoryStagger.inMilliseconds;
    final total = duration + stagger * Motion.notificationHistoryMaxStagger;
    final phase = ((entrance * total - staggerIndex * stagger) / duration)
        .clamp(0.0, 1.0)
        .toDouble();
    return Curves.easeOutCubic.transform(phase);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: reveal,
      child: NotificationReveal(reveal: reveal, child: child),
      builder: (context, child) {
        final staggerIndex = index.clamp(
          0,
          Motion.notificationHistoryMaxStagger,
        );
        final value = reveal.value;
        final initialScale = (0.85 - staggerIndex * 0.1)
            .clamp(0.0, 1.0)
            .toDouble();
        final baseSpacing = -30.0 * staggerIndex;
        final initialSpacing =
            baseSpacing - (1 - initialScale) * baseSpacing.abs();
        return Transform.translate(
          offset: Offset(0, initialSpacing * (1 - value)),
          child: Transform.scale(
            scale: initialScale + (1 - initialScale) * value,
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
    );
  }
}

/// The playing media's card in the history: not dismissible, its controls
/// work locked too; a tap opens the player when [onOpen] is set.
class _HistoryMedia extends LiveGatedConsumerWidget {
  const _HistoryMedia({required this.showDetails, this.onOpen, super.key});

  final bool showDetails;
  final ValueChanged<Rect?>? onOpen;

  @override
  Widget buildLive(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(mediaPlaybackProvider).value;
    if (playback == null || !playback.available) {
      return const SizedBox.shrink();
    }
    final padding = MediaQuery.viewPaddingOf(context);
    final metrics = MobileUiMetrics.of(context);
    final radius = MobileUiMetrics.notificationCorners(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left + metrics.visual(MobileNotificationCard.horizontalMargin),
        0,
        padding.right + metrics.visual(MobileNotificationCard.horizontalMargin),
        metrics.visual(MobileNotificationMetrics.rowSpacing),
      ),
      child: NotificationShadeSurface(
        borderRadius: radius,
        child: ShadeBackdropRegion(
          borderRadius: radius,
          child: MobileMediaCard(
            playback: playback,
            showDetails: showDetails,
            groupedBackdrop: true,
            cachedBackdrop: true,
            onOpen: onOpen,
          ),
        ),
      ),
    );
  }
}

class _HistoryNotification extends StatelessWidget {
  const _HistoryNotification({
    required this.record,
    required this.preview,
    required this.interactive,
    required this.onDismiss,
    this.onOpen,
    this.onAction,
    this.group,
    this.onExpand,
    super.key,
  });

  final DesktopNotificationRecord record;
  final NotificationPreviewMode preview;
  final bool interactive;
  final bool Function() onDismiss;
  final VoidCallback? onOpen;
  final ValueChanged<String>? onAction;

  /// A stacked group this row stands for, collapsed; a tap runs [onExpand].
  final DesktopNotificationGroup? group;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final notification = record.notification;
    final padding = MediaQuery.viewPaddingOf(context);
    final metrics = MobileUiMetrics.of(context);
    final clearable =
        interactive && (group?.clearable ?? notification.clearable);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left + metrics.visual(MobileNotificationCard.horizontalMargin),
        0,
        padding.right + metrics.visual(MobileNotificationCard.horizontalMargin),
        metrics.visual(NotificationStackScope.spacingOf(context)),
      ),
      child: Dismissible(
        key: ValueKey(notification.id),
        direction: clearable
            ? MobileUiMetrics.notificationDismissDirection(context)
            : DismissDirection.none,
        onUpdate: (_) => NotificationShadeList.invalidateOcclusion(context),
        confirmDismiss: (_) async {
          // The controller removes the row only if the request succeeds.
          // Do not leave a dismissed widget in the tree on bridge failure.
          onDismiss();
          return false;
        },
        child: Semantics(
          onDismiss: clearable
              ? () {
                  onDismiss();
                }
              : null,
          child: MobileNotificationCard(
            notification: notification,
            interactive: interactive,
            groupedBackdrop: true,
            cachedBackdrop: true,
            previewMode: preview,
            group: group,
            onExpandGroup: onExpand,
            onDefaultAction: onOpen,
            onAction: onAction,
            surfaceBuilder: (context, card) {
              final radius = MobileUiMetrics.notificationCorners(context);
              return NotificationShadeSurface(
                borderRadius: radius,
                child: ShadeBackdropRegion(borderRadius: radius, child: card),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Above an opened group's members: its app and count, and a button that
/// folds it back into one card.
class _HistoryGroupHeader extends StatelessWidget {
  const _HistoryGroupHeader({
    required this.group,
    required this.onCollapse,
    super.key,
  });

  final DesktopNotificationGroup group;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.viewPaddingOf(context);
    final metrics = MobileUiMetrics.of(context);
    final l10n = context.l10n;
    final appName = notificationAppName(group.newest.notification, l10n);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left +
            metrics.visual(
              MobileNotificationCard.horizontalMargin +
                  MobileNotificationMetrics.horizontalContentInset,
            ),
        0,
        padding.right + metrics.visual(MobileNotificationCard.horizontalMargin),
        0,
      ),
      child: Builder(
        builder: (context) => NotificationReveal.revealed(
          context,
          Row(
            children: [
              Expanded(
                child: TrimmedEllipsisText(
                  l10n.notificationGroupHeader(appName, group.members.length),
                  maxLines: 1,
                  style: ShellText.base.copyWith(
                    fontFamily: GoogleLook.fontOf(context),
                    color: context.shellColors.textSecondary,
                    fontSize: MobileNotificationMetrics.groupHeaderFontSize,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                ),
              ),
              _HistoryButton(
                label: l10n.notificationGroupCollapse(appName),
                icon: Icons.expand_less_rounded,
                onPressed: onCollapse,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Over the notifications that made no sound, with a button that clears them.
class _SilentHeader extends StatelessWidget {
  const _SilentHeader({required this.onClear, super.key});

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.viewPaddingOf(context);
    final metrics = MobileUiMetrics.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left +
            metrics.visual(
              MobileNotificationCard.horizontalMargin +
                  MobileNotificationMetrics.horizontalContentInset,
            ),
        0,
        padding.right + metrics.visual(MobileNotificationCard.horizontalMargin),
        0,
      ),
      child: Builder(
        builder: (context) => NotificationReveal.revealed(
          context,
          SizedBox(
            height: metrics.visual(MobileNotificationMetrics.detailsExtent),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Silent',
                    style: ShellText.base.copyWith(
                      fontFamily: GoogleLook.fontOf(context),
                      color: GoogleLook.of(context).onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                  ),
                ),
                if (onClear case final clear?)
                  _HistoryButton(
                    label: 'Clear silent notifications',
                    icon: Icons.close_rounded,
                    onPressed: clear,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the last notification, as in the desktop's centre: Do not disturb,
/// Clear all, and the notification settings.
class _HistoryFooter extends LiveGatedConsumerWidget {
  const _HistoryFooter();

  @override
  Widget buildLive(BuildContext context, WidgetRef ref) {
    final scheme = GoogleLook.of(context);
    final metrics = MobileUiMetrics.of(context);
    final quiet = ref.watch(
      desktopNotificationsProvider.select((state) => state.doNotDisturb),
    );
    final extent = metrics.visual(MobileNotificationMetrics.clearActionHeight);
    final gap = SizedBox(width: metrics.visual(8));
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        QuickSettingsIconButton(
          label: 'Do Not Disturb',
          icon: quiet
              ? Icons.notifications_off_rounded
              : Icons.notifications_rounded,
          toggled: quiet,
          extent: extent,
          fill: quiet ? scheme.primary : scheme.surfaceContainerHighest,
          color: quiet ? scheme.onPrimary : scheme.onSurface,
          onPressed: ref
              .read(desktopNotificationsProvider.notifier)
              .toggleDoNotDisturb,
        ),
        gap,
        const ClearNotificationHistoryButton(),
        gap,
        QuickSettingsIconButton(
          label: 'Notification settings',
          icon: Icons.settings_rounded,
          extent: extent,
          fill: scheme.surfaceContainerHighest,
          onPressed: () {
            ref.read(referenceShellProvider.notifier).closeQuickSettings();
            openDenialSettingsPage(ref, 'notifications');
          },
        ),
      ],
    );
  }
}

class _HistoryButton extends StatelessWidget {
  const _HistoryButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final metrics = MobileUiMetrics.of(context);
    return Semantics(
      container: true,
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
          child: SizedBox.square(
            dimension: metrics.visual(MobileNotificationMetrics.detailsExtent),
            child: Icon(
              icon,
              color: context.shellColors.textSecondary,
              size: metrics.visual(MobileNotificationMetrics.detailsIcon),
            ),
          ),
        ),
      ),
    );
  }
}

class ClearNotificationHistoryButton extends LiveGatedConsumerWidget {
  const ClearNotificationHistoryButton({super.key});
  @override
  Widget buildLive(BuildContext context, WidgetRef ref) {
    final canClear = ref.watch(
      desktopNotificationsProvider.select(
        (s) => s.history.any((record) => record.notification.clearable),
      ),
    );
    final locked = ref.watch(
      referenceShellProvider.select((s) => s.lockLayerVisible),
    );
    if (!canClear || locked) return const SizedBox.shrink();
    final scheme = GoogleLook.of(context);
    final metrics = MobileUiMetrics.of(context);
    final clear = ref.read(desktopNotificationsProvider.notifier).clearAll;
    return Semantics(
      button: true,
      label: context.l10n.notificationsClearAll,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              clear();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: clear,
          child: ExcludeSemantics(
            child: Container(
              height: metrics.visual(48),
              padding: EdgeInsets.symmetric(horizontal: metrics.visual(28)),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(metrics.visual(24)),
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  context.l10n.notificationsClearAll,
                  maxLines: 1,
                  style: ShellText.base.copyWith(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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

/// Avoid inheriting an always-scrollable platform physics for a short history.
/// The presence of a vertical scroll recognizer must match actual overflow.
class _HistoryScrollPhysics extends ClampingScrollPhysics {
  const _HistoryScrollPhysics({super.parent});

  @override
  _HistoryScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _HistoryScrollPhysics(parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) =>
      position.maxScrollExtent > position.minScrollExtent;
}
