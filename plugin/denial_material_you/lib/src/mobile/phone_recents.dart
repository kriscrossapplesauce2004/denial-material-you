import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/liquid_slider.dart';
import '../widgets/motion.dart';
import 'mobile_contracts.dart';

const _kRobotoFlex = 'RobotoFlex';
const _kSdkPackage = 'denial_flutter_sdk';

/// Default Denial Material You implementation of [RecentsCardChromeDelegate]:
/// renders the `48 px` icon + app title + 1-tap `Move to Monitor` glass button
/// when an external display is attached.
final class MaterialYouRecentsCardChrome implements RecentsCardChromeDelegate {
  const MaterialYouRecentsCardChrome();

  @override
  Widget buildCardHeader(
    BuildContext context, {
    required MobileRecentsTask task,
    required ExternalDisplayInfo? externalDisplay,
    VoidCallback? onMoveToMonitor,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    return Row(
      children: [
        Container(
          width: RecentsMetrics.headerIconSize,
          height: RecentsMetrics.headerIconSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: tokens.glassTileFill,
            border: Border.all(
              color: tokens.glassRimHairline.withValues(alpha: 0.65),
              width: 0.75,
            ),
          ),
          child: Icon(task.icon, size: 26, color: scheme.onSurface),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            task.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: _kRobotoFlex,
              package: _kSdkPackage,
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: scheme.onSurface,
            ),
          ),
        ),
        if (externalDisplay != null) ...[
          const SizedBox(width: 8),
          Squash(
            child: GestureDetector(
              onTap: onMoveToMonitor,
              child: GlassBox(
                tier: GlassTier.pill,
                radius: 999,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.monitor_rounded,
                      size: 14,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Monitor',
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Denial `0.63×` Recents deck (`ROADMAP.md` §8.3):
/// - Horizontal coasting cards at `0.63×` scale with `16 px` spacing
/// - Above each card: `48 px` icon + title + 1-tap `Move to Monitor` glass
///   button when an external display is connected
/// - **ZERO "Clear all" button**
/// - Tap card -> expand; swipe up -> fling off & close; tap beside cards ->
///   return Home
class PhoneRecentsDeck extends StatefulWidget {
  const PhoneRecentsDeck({
    required this.viewport,
    required this.tasks,
    this.externalDisplay,
    this.chrome = const MaterialYouRecentsCardChrome(),
    this.onActivateTask,
    this.onCloseTask,
    this.onMoveTaskToMonitor,
    this.onReturnHome,
    super.key,
  });

  final MobileViewportGeometry viewport;
  final List<MobileRecentsTask> tasks;
  final ExternalDisplayInfo? externalDisplay;
  final RecentsCardChromeDelegate chrome;
  final ValueChanged<MobileRecentsTask>? onActivateTask;
  final ValueChanged<MobileRecentsTask>? onCloseTask;
  final void Function(MobileRecentsTask task, WindowThrowVector vector)?
  onMoveTaskToMonitor;
  final VoidCallback? onReturnHome;

  @override
  State<PhoneRecentsDeck> createState() => _PhoneRecentsDeckState();
}

class _PhoneRecentsDeckState extends State<PhoneRecentsDeck> {
  double _scrollOffset = 0;
  final Map<int, double> _cardDragY = {};

  double get _stride =>
      widget.viewport.width * RecentsMetrics.cardScale + RecentsMetrics.cardGap;

  double get _maxScroll =>
      widget.tasks.length <= 1 ? 0 : (widget.tasks.length - 1) * _stride;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: widget.viewport.width,
      height: widget.viewport.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onReturnHome,
        onHorizontalDragUpdate: (d) {
          setState(() {
            _scrollOffset = (_scrollOffset - d.delta.dx).clamp(
              -36.0,
              _maxScroll + 36.0,
            );
          });
        },
        onHorizontalDragEnd: (d) {
          final clamped = _scrollOffset.clamp(0.0, _maxScroll);
          final snappedIndex = _stride > 0 ? (clamped / _stride).round() : 0;
          setState(() => _scrollOffset = snappedIndex * _stride);
        },
        child: SpringValue(
          value: _scrollOffset,
          spring: LiquidSprings.slide,
          builder: (context, animatedScroll, _) {
            final animatedLayout = computeRecentsDeckLayout(
              viewport: widget.viewport,
              cardCount: widget.tasks.length,
              scrollOffset: animatedScroll,
            );
            return Stack(
              children: [
                for (
                  var i = 0;
                  i < animatedLayout.cards.length && i < widget.tasks.length;
                  i++
                )
                  _buildCard(
                    context,
                    slot: animatedLayout.cards[i],
                    task: widget.tasks[i],
                    scheme: scheme,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required RecentsCardSlot slot,
    required MobileRecentsTask task,
    required ColorScheme scheme,
  }) {
    final dy = _cardDragY[task.windowId] ?? 0;
    return Stack(
      children: [
        Positioned(
          left: slot.headerRect.left,
          top: slot.headerRect.top + dy,
          width: slot.headerRect.width,
          height: slot.headerRect.height,
          child: widget.chrome.buildCardHeader(
            context,
            task: task,
            externalDisplay: widget.externalDisplay,
            onMoveToMonitor: widget.externalDisplay == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    final vector = RecentsMetrics.computeWindowThrowVector(
                      side: widget.externalDisplay!.geometry.side,
                    );
                    widget.onMoveTaskToMonitor?.call(task, vector);
                  },
          ),
        ),
        Positioned(
          left: slot.cardRect.left,
          top: slot.cardRect.top + dy,
          width: slot.cardRect.width,
          height: slot.cardRect.height,
          child: GestureDetector(
            onTap: () => widget.onActivateTask?.call(task),
            onVerticalDragUpdate: (d) {
              setState(() {
                _cardDragY[task.windowId] =
                    (_cardDragY[task.windowId] ?? 0) + d.delta.dy;
              });
            },
            onVerticalDragEnd: (d) {
              final currentDy = _cardDragY[task.windowId] ?? 0;
              final vy = d.primaryVelocity ?? 0;
              if (currentDy < -120 || vy < -850) {
                HapticFeedback.mediumImpact();
                widget.onCloseTask?.call(task);
              }
              setState(() => _cardDragY.remove(task.windowId));
            },
            child: GlassBox(
              tier: GlassTier.panel,
              radius: 26,
              shadow: true,
              child:
                  task.previewBuilder?.call(context) ??
                  Center(
                    child: Icon(
                      task.icon,
                      size: 56,
                      color: scheme.onSurface.withValues(alpha: 0.45),
                    ),
                  ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Plays Denial's home-return icon `catch` squash (`scale(1.16, 0.86)`) when
/// [catchTrigger] increments, ringing cleanly back to `(1.0, 1.0)` on
/// [LiquidSprings.stretch].
class RecentsHomeCatchIcon extends StatefulWidget {
  const RecentsHomeCatchIcon({
    required this.child,
    required this.catchTrigger,
    super.key,
  });

  final Widget child;
  final int catchTrigger;

  @override
  State<RecentsHomeCatchIcon> createState() => _RecentsHomeCatchIconState();
}

class _RecentsHomeCatchIconState extends State<RecentsHomeCatchIcon>
    with SingleTickerProviderStateMixin {
  late final LiquidSpring _impact = LiquidTuning.stretch(0);
  late final _CatchMotion _motion = _CatchMotion(this, _impact);

  @override
  void didUpdateWidget(RecentsHomeCatchIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.catchTrigger != oldWidget.catchTrigger) {
      _impact.value = 1.0;
      _impact.target = 0.0;
      _impact.kick(4.0);
      _motion.kick(
        reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      );
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _motion,
      child: widget.child,
      builder: (context, child) {
        final s = RecentsMetrics.catchSquash(_impact.value);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(s.scaleX, s.scaleY, 1),
          child: child,
        );
      },
    );
  }
}

final class _CatchMotion extends LiquidMotionController {
  _CatchMotion(super.vsync, this._impact);

  final LiquidSpring _impact;

  @override
  List<LiquidSpring> get springs => [_impact];

  @override
  bool advance(double dt) {
    _impact.step(dt);
    return _impact.resting(0.002);
  }
}

/// Bottom liquid gesture handle (`118×5 -> 140×6 px` on hold).
class LiquidGestureHandle extends StatefulWidget {
  const LiquidGestureHandle({
    this.onFlickHome,
    this.onArmRecents,
    this.onScrubAppDelta,
    super.key,
  });

  final VoidCallback? onFlickHome;
  final VoidCallback? onArmRecents;
  final ValueChanged<double>? onScrubAppDelta;

  @override
  State<LiquidGestureHandle> createState() => _LiquidGestureHandleState();
}

class _LiquidGestureHandleState extends State<LiquidGestureHandle> {
  bool _held = false;
  double _dragY = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: (_) => setState(() {
        _held = true;
        _dragY = 0;
      }),
      onPanUpdate: (d) {
        _dragY += d.delta.dy;
        if (d.delta.dx.abs() > d.delta.dy.abs()) {
          widget.onScrubAppDelta?.call(d.delta.dx);
        }
      },
      onPanEnd: (d) {
        final vy = d.velocity.pixelsPerSecond.dy;
        if (vy < -650) {
          HapticFeedback.lightImpact();
          widget.onFlickHome?.call();
        } else if (_dragY < -56) {
          HapticFeedback.mediumImpact();
          widget.onArmRecents?.call();
        }
        setState(() {
          _held = false;
          _dragY = 0;
        });
      },
      onPanCancel: () => setState(() {
        _held = false;
        _dragY = 0;
      }),
      child: SizedBox(
        height: 28,
        child: Center(
          child: SpringValue(
            value: _held ? 1.0 : 0.0,
            spring: LiquidSprings.grab,
            builder: (context, grab, _) {
              final dim = RecentsMetrics.gestureHandleSize(grab);
              return Container(
                width: dim.width,
                height: dim.height,
                decoration: BoxDecoration(
                  color: scheme.onSurface.withValues(
                    alpha: _held ? 0.92 : 0.72,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Edge back half-pill growing organically out of the left/right bezel as a
/// dark-glass bead with a `primary` chevron that ticks haptically at commit.
class EdgeBackHalfPill extends StatelessWidget {
  const EdgeBackHalfPill({
    required this.progress,
    this.fromRightEdge = false,
    super.key,
  });

  /// Normalized pull progress in `[0, 1]`.
  final double progress;
  final bool fromRightEdge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0.01) return const SizedBox.shrink();
    final width = 20.0 + 36.0 * p;
    final height = 44.0 + 36.0 * p;
    final radius = fromRightEdge
        ? const BorderRadius.horizontal(left: Radius.circular(999))
        : const BorderRadius.horizontal(right: Radius.circular(999));

    return SizedBox(
      width: width,
      height: height,
      child: GlassBox(
        tier: GlassTier.pill,
        borderRadius: radius,
        child: Center(
          child: Icon(
            fromRightEdge
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            size: 22,
            color: p >= 0.75 ? scheme.primary : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Canonical edge volume/brightness bead tinted with `primary`.
class EdgeLiquidBeadHud extends StatelessWidget {
  const EdgeLiquidBeadHud({
    required this.value,
    required this.icon,
    required this.label,
    required this.onChanged,
    super.key,
  });

  final double value;
  final IconData icon;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 184,
      child: GlassBox(
        tier: GlassTier.pill,
        radius: 27,
        shadow: true,
        padding: const EdgeInsets.all(4),
        child: LiquidSlider(
          value: value,
          icon: icon,
          label: label,
          axis: Axis.vertical,
          radius: 23,
          onChanged: onChanged,
          onChangeEnd: onChanged,
        ),
      ),
    );
  }
}
