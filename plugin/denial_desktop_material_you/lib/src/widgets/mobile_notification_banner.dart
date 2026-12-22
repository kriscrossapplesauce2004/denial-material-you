part of 'notification_banner.dart';

class _PhoneHeadsUp extends ConsumerWidget {
  const _PhoneHeadsUp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final headsUp = ref.watch(headsUpProvider);
    final controller = ref.read(headsUpProvider.notifier);
    final notifications = ref.read(desktopNotificationsProvider.notifier);
    return MobileNotificationBannerView(
      notification: headsUp.notification,
      entry: headsUp.entry,
      onEnter: controller.enter,
      onHold: controller.hold,
      onRelease: controller.release,
      onHide: controller.hide,
      onDismiss: notifications.dismiss,
      onDefaultAction: (id) => openNotification(ref, id),
      onAction: notifications.invokeAction,
    );
  }
}

/// A single mobile heads-up card. The top inset travels with the card, so its
/// starting position is above the screen rather than clipped at the safe area.
///
/// It follows the finger: up puts it away, sideways dismisses it.
class MobileNotificationBannerView extends StatefulWidget {
  const MobileNotificationBannerView({
    required this.notification,
    required this.entry,
    required this.onEnter,
    required this.onHide,
    super.key,
    this.onHold,
    this.onRelease,
    this.onDismiss,
    this.onDefaultAction,
    this.onAction,
  });

  final DesktopNotification? notification;

  /// The entrance [notification] belongs to; see [HeadsUp.entry].
  final int entry;

  /// Whether an entrance still has to run.
  final bool Function(int entry) onEnter;
  final ValueChanged<int> onHide;
  final VoidCallback? onHold;
  final VoidCallback? onRelease;
  final bool Function(int)? onDismiss;
  final bool Function(int)? onDefaultAction;
  final bool Function(int, String)? onAction;

  @override
  State<MobileNotificationBannerView> createState() =>
      _MobileNotificationBannerViewState();
}

/// One card on its way in, resting or on its way out.
class _HeadsUpCard {
  _HeadsUpCard({
    required this.entry,
    required this.notification,
    required TickerProvider vsync,
    required double shown,
  }) : shown = AnimationController.unbounded(vsync: vsync, value: shown),
       aside = AnimationController.unbounded(vsync: vsync, value: 0);

  final int entry;
  DesktopNotification notification;

  /// 0 above the screen, 1 in place.
  final AnimationController shown;

  /// Logical pixels to the side.
  final AnimationController aside;
  bool leaving = false;

  void dispose() {
    shown.dispose();
    aside.dispose();
  }
}

class _MobileNotificationBannerViewState
    extends State<MobileNotificationBannerView>
    with TickerProviderStateMixin {
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 380,
    ratio: 0.86,
  );
  static final _leave = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 420,
  );

  final _cards = <_HeadsUpCard>[];

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cards.isEmpty) _follow();
  }

  @override
  void didUpdateWidget(covariant MobileNotificationBannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  _HeadsUpCard? get _current {
    final last = _cards.lastOrNull;
    return last != null && !last.leaving ? last : null;
  }

  void _follow() {
    final next = widget.notification;
    final current = _current;
    if (current != null && (next == null || current.entry != widget.entry)) {
      _remove(current);
    }
    if (next == null) return;
    if (current != null && current.entry == widget.entry) {
      current.notification = next;
      return;
    }
    final enters = widget.onEnter(widget.entry) && !_still;
    final card = _HeadsUpCard(
      entry: widget.entry,
      notification: next,
      vsync: this,
      shown: enters ? 0 : 1,
    );
    _cards.add(card);
    if (enters) _settle(card.shown, 1, 0, _spring);
  }

  TickerFuture _settle(
    AnimationController controller,
    double target,
    double velocity,
    SpringDescription spring, {
    double tolerance = 0.002,
  }) => controller.animateWith(
    SpringSimulation(
      spring,
      controller.value,
      target,
      velocity,
      tolerance: Tolerance(distance: tolerance, velocity: tolerance * 10),
      snapToEnd: true,
    ),
  );

  void _remove(_HeadsUpCard card, {double velocity = 0}) {
    if (card.leaving) return;
    card.leaving = true;
    if (_still) {
      // The build that follows drops it.
      _cards.remove(card);
      WidgetsBinding.instance.addPostFrameCallback((_) => card.dispose());
      return;
    }
    // One swiped to the side is on its way out there.
    if (card.aside.value != 0) return;
    _settle(card.shown, 0, math.min(0, velocity), _leave)
        .whenComplete(() => _drop(card));
  }

  void _drop(_HeadsUpCard card) {
    if (!mounted || !_cards.contains(card)) return;
    setState(() => _cards.remove(card));
    card.dispose();
  }

  void _endVertical(_HeadsUpCard card, double velocity, double height) {
    if (card.leaving) return;
    final speed = velocity / math.max(1, height);
    if (velocity < -300 || (card.shown.value < 0.7 && velocity < 300)) {
      _remove(card, velocity: speed);
      widget.onHide(card.notification.id);
    } else {
      _settle(card.shown, 1, speed.clamp(-4, 4), _spring);
    }
    widget.onRelease?.call();
  }

  void _endHorizontal(_HeadsUpCard card, double velocity, double width) {
    if (card.leaving) return;
    final aside = card.aside.value;
    final out =
        velocity.abs() > 500 && velocity.sign == aside.sign ||
        aside.abs() > width * 0.35;
    if (out && (widget.onDismiss?.call(card.notification.id) ?? false)) {
      card.leaving = true;
      _settle(
        card.aside,
        aside.sign * (width + 32),
        velocity,
        _leave,
        tolerance: 1,
      ).whenComplete(() => _drop(card));
    } else {
      _settle(card.aside, 0, velocity, _spring, tolerance: 0.5);
    }
    widget.onRelease?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final card in _cards)
          Align(
            key: ObjectKey(card),
            alignment: Alignment.topCenter,
            child: _place(card, constraints.maxWidth),
          ),
      ],
    ),
  );

  Widget _place(_HeadsUpCard card, double width) {
    final padding = MediaQuery.viewPaddingOf(context);
    // The slide repaints only its own boundary, not the overlays and chrome
    // up to the root.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([card.shown, card.aside]),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            padding.left + MobileNotificationCard.horizontalMargin,
            padding.top + ReferenceShellMetrics.statusBarHeight + 8,
            padding.right + MobileNotificationCard.horizontalMargin,
            12,
          ),
          child: SizedBox(width: double.infinity, child: _card(card, width)),
        ),
        builder: (context, child) {
          final shown = card.shown.value;
          final aside = card.aside.value;
          return FractionalTranslation(
            translation: Offset(0, shown - 1),
            child: Transform.translate(
              offset: Offset(aside, 0),
              // The banner takes input once it has arrived. A region that
              // followed the slide would republish the native input layout
              // on every frame of it.
              child: ShellInputScope(
                enabled:
                    !card.leaving &&
                    (shown - 1).abs() < 0.05 &&
                    aside.abs() < 1 &&
                    ShellInputScope.enabledOf(context),
                child: IgnorePointer(
                  ignoring: card.leaving,
                  child: ExcludeSemantics(
                    excluding: card.leaving,
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _card(_HeadsUpCard card, double width) {
    final id = card.notification.id;
    return RepaintBoundary(
      child: ShellInputRegion(
        debugLabel: 'Mobile notification',
        child: Semantics(
          onDismiss: () => widget.onHide(id),
          child: Builder(
            builder: (context) {
              double height() => context.size?.height ?? 100;
              return GestureDetector(
                onVerticalDragStart: (_) {
                  card.shown.stop();
                  widget.onHold?.call();
                },
                onVerticalDragUpdate: (event) {
                  final delta = event.primaryDelta! / height();
                  final value = card.shown.value;
                  // It gives a little when pulled down.
                  card.shown.value =
                      value + (value > 1 && delta > 0 ? delta * 0.25 : delta);
                },
                onVerticalDragEnd: (event) =>
                    _endVertical(card, event.primaryVelocity ?? 0, height()),
                onVerticalDragCancel: () => _endVertical(card, 0, height()),
                onHorizontalDragStart: (_) {
                  card.aside.stop();
                  widget.onHold?.call();
                },
                onHorizontalDragUpdate: (event) =>
                    card.aside.value += event.primaryDelta!,
                onHorizontalDragEnd: (event) =>
                    _endHorizontal(card, event.primaryVelocity ?? 0, width),
                onHorizontalDragCancel: () => _endHorizontal(card, 0, width),
                child: MobileNotificationCard(
                  notification: card.notification,
                  announce: true,
                  onDefaultAction: widget.onDefaultAction == null
                      ? null
                      : () => widget.onDefaultAction!(id),
                  onAction: widget.onAction == null
                      ? null
                      : (key) => widget.onAction!(id, key),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final card in _cards) {
      card.dispose();
    }
    super.dispose();
  }
}
