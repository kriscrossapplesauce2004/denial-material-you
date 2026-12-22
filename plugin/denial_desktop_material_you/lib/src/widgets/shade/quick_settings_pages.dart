import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show Drag, HorizontalDragGestureRecognizer, PointerDeviceKind;
import 'package:flutter/widgets.dart';

import 'package:denial_flutter_sdk/motion.dart';

import '../google/google_look.dart';

/// Pages of tiles side by side, with dots under them, as on Android.
///
/// A swipe past the first or last page is left to whatever is around them,
/// so the shade can still swipe over to the notifications.
class QuickSettingsPages extends StatefulWidget {
  const QuickSettingsPages({
    required this.count,
    required this.height,
    required this.gap,
    required this.pageBuilder,
    this.expansionProgress,
    super.key,
  });

  final int count;
  final double height;

  /// What is between two pages while they move.
  final double gap;
  final Widget Function(BuildContext context, int page) pageBuilder;

  /// How far the shade is open. It opens on the first page.
  final Animation<double>? expansionProgress;

  static const double dotsHeight = 26;

  @override
  State<QuickSettingsPages> createState() => _QuickSettingsPagesState();
}

class _QuickSettingsPagesState extends State<QuickSettingsPages> {
  final _controller = PageController();
  Drag? _drag;

  @override
  void initState() {
    super.initState();
    widget.expansionProgress?.addListener(_onProgress);
  }

  @override
  void didUpdateWidget(covariant QuickSettingsPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expansionProgress != widget.expansionProgress) {
      oldWidget.expansionProgress?.removeListener(_onProgress);
      widget.expansionProgress?.addListener(_onProgress);
    }
  }

  @override
  void dispose() {
    widget.expansionProgress?.removeListener(_onProgress);
    _controller.dispose();
    super.dispose();
  }

  void _onProgress() {
    if (widget.expansionProgress!.value <= 0 && _page != 0) {
      _controller.jumpToPage(0);
    }
  }

  double get _page =>
      _controller.hasClients && _controller.position.hasContentDimensions
      ? _controller.page ?? 0
      : 0;

  void _go(int page) {
    if (page < 0 || page >= widget.count) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: Motion.cardSettle,
        curve: Motion.standard,
      );
    }
  }

  /// Whether a finger that moved by [dx] pulls towards a page there is.
  bool _leadsSomewhere(double dx) {
    final forward = Directionality.of(context) == TextDirection.ltr
        ? dx < 0
        : dx > 0;
    return forward ? _page < widget.count - 1 : _page > 0;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return OverflowBox(
              alignment: AlignmentDirectional.centerStart,
              minWidth: width + widget.gap,
              maxWidth: width + widget.gap,
              child: RawGestureDetector(
                behavior: HitTestBehavior.translucent,
                gestures: {
                  _PageDragRecognizer:
                      GestureRecognizerFactoryWithHandlers<_PageDragRecognizer>(
                        () => _PageDragRecognizer(debugOwner: this),
                        (recognizer) => recognizer
                          ..leadsSomewhere = _leadsSomewhere
                          ..onStart = (details) {
                            _drag = _controller.position.drag(
                              details,
                              () => _drag = null,
                            );
                          }
                          ..onUpdate = ((details) => _drag?.update(details))
                          ..onEnd = ((details) => _drag?.end(details))
                          ..onCancel = (() => _drag?.cancel()),
                      ),
                },
                child: PageView.builder(
                  controller: _controller,
                  // The recognizer above drags it.
                  physics: const NeverScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  itemCount: widget.count,
                  itemBuilder: (context, page) => Align(
                    alignment: AlignmentDirectional.topStart,
                    child: SizedBox(
                      width: width,
                      child: widget.pageBuilder(context, page),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => _dots(context),
      ),
    ],
  );

  Widget _dots(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final page = _page.clamp(0.0, widget.count - 1.0);
    final current = page.round();
    return Semantics(
      container: true,
      label: 'Page',
      value: '${current + 1} of ${widget.count}',
      increasedValue: current + 1 < widget.count
          ? '${current + 2} of ${widget.count}'
          : null,
      decreasedValue: current > 0 ? '$current of ${widget.count}' : null,
      onIncrease: current + 1 < widget.count ? () => _go(current + 1) : null,
      onDecrease: current > 0 ? () => _go(current - 1) : null,
      child: ExcludeSemantics(
        child: SizedBox(
          height: QuickSettingsPages.dotsHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var index = 0; index < widget.count; index++)
                GestureDetector(
                  key: ValueKey('qs-page-dot-$index'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _go(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Center(
                      child: _dot(
                        scheme.onSurface,
                        math.max(0, 1 - (page - index).abs()),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The dot of the page in view is a pill; in between, both are on the way.
  static Widget _dot(Color color, double current) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: color.a * (0.35 + 0.65 * current)),
      borderRadius: BorderRadius.circular(3),
    ),
    child: SizedBox(width: 6 + 12 * current, height: 6),
  );
}

/// A sideways drag that leaves alone the ones which lead to no page.
class _PageDragRecognizer extends HorizontalDragGestureRecognizer {
  _PageDragRecognizer({super.debugOwner});

  bool Function(double dx)? leadsSomewhere;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      ) &&
      (leadsSomewhere?.call(globalDistanceMoved) ?? true);
}
