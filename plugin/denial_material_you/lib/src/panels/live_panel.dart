import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../live/live_activities.dart';
import '../widgets/flyout.dart';
import '../widgets/live_ring.dart';
import '../widgets/motion.dart';
import 'clock_math.dart';

IconData _actionIcon(LiveAction action) => switch (action) {
  LiveAction.open => Icons.open_in_new_rounded,
  LiveAction.showInFolder => Icons.folder_open_rounded,
  LiveAction.addMinute => Icons.plus_one_rounded,
  LiveAction.pause => Icons.pause_rounded,
  LiveAction.resume => Icons.play_arrow_rounded,
  LiveAction.mute => Icons.mic_off_rounded,
  LiveAction.unmute => Icons.mic_rounded,
  LiveAction.eject => Icons.eject_rounded,
  LiveAction.cancel || LiveAction.dismiss => Icons.close_rounded,
};

/// Everything going on, with what can be done about it.
class LivePanel extends ConsumerWidget {
  const LivePanel({required this.handle, super.key});

  final FlyoutHandle handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activities = ref.watch(liveActivitiesProvider);
    if (activities.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => handle.close());
    }
    return LiveActivityList(
      activities: activities,
      onAction: (activity, action) {
        runLiveAction(ref, activity, action);
        if (action == LiveAction.open || action == LiveAction.showInFolder) {
          handle.close();
        }
      },
    );
  }
}

class LiveActivityList extends StatelessWidget {
  const LiveActivityList({
    required this.activities,
    required this.onAction,
    super.key,
  });

  final List<LiveActivity> activities;
  final void Function(LiveActivity activity, LiveAction action) onAction;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(PanelShellMetrics.panelPadding),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, activity) in activities.indexed) ...[
          if (i > 0) const SizedBox(height: PanelShellMetrics.cardJointGap),
          _LiveCard(
            key: ValueKey(activity.id),
            activity: activity,
            first: i == 0,
            last: i == activities.length - 1,
            onAction: (action) => onAction(activity, action),
          ),
        ],
      ],
    ),
  );
}

class _LiveCard extends StatelessWidget {
  const _LiveCard({
    required this.activity,
    required this.first,
    required this.last,
    required this.onAction,
    super.key,
  });

  final LiveActivity activity;
  final bool first;
  final bool last;
  final ValueChanged<LiveAction> onAction;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    Radius corner(bool outer) => Radius.circular(
      outer
          ? PanelShellMetrics.cardOuterRadius
          : PanelShellMetrics.cardInnerRadius,
    );
    final tap = activity.tapAction;
    return Material(
      color: sys.control,
      borderRadius: BorderRadius.vertical(
        top: corner(first),
        bottom: corner(last),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tap == null ? null : () => onAction(tap),
        splashFactory: NoSplash.splashFactory,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              LiveRing(
                activity: activity,
                size: 44,
                stroke: 4,
                wavy: true,
                color: sys.controlOn,
                track: sys.onPanel.withValues(alpha: 0.16),
                ink: sys.onPanel,
                onColor: sys.onControlOn,
                error: scheme.error,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activity.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        color: sys.onPanel,
                        fontVariations: const [FontVariation('wght', 600)],
                      ),
                    ),
                    if (activity.detail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        activity.detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: activity.state == LiveState.failed
                              ? scheme.error
                              : sys.onPanelVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              for (final action in activity.actions)
                if (action != tap)
                  _ActionButton(
                    action: action,
                    onPressed: () => onAction(action),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action, required this.onPressed});

  final LiveAction action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: action.label,
        child: Semantics(
          button: true,
          label: action.label,
          child: Squash(
            scaleX: 0.06,
            scaleY: 0.06,
            child: Material(
              color: sys.panel,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                hoverColor: sys.onPanel.withValues(alpha: 0.1),
                splashFactory: NoSplash.splashFactory,
                child: SizedBox.square(
                  dimension: 36,
                  child: Icon(
                    _actionIcon(action),
                    size: 18,
                    color: sys.onPanel,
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
