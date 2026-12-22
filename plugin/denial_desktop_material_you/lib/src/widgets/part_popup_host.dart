import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/popups.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';

import '../state/phone_desk.dart';
import '../state/popup_parts.dart';
import '../state/reference_shell_controller.dart';
import 'back_gesture_layer.dart';
import 'shade/shade_dismiss_gesture.dart';
import 'shade/shade_expansion_motion.dart';
import 'shade/shade_progress.dart';

/// Hosts the managed popups of the part it is in, beneath the part's own
/// overlays. The SDK's host shows every popup of the session, which beside a
/// desk would be each of them twice.
class PartPopupHost extends ConsumerWidget {
  const PartPopupHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final part = ShellPart.of(context);
    final surfaces = ref.watch(shellPopupControllerProvider);
    final parts = ref.watch(popupPartsProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        for (final surface in surfaces)
          if (part == ShellPart.whole || parts[surface.id] == part)
            if (isShadePage(surface))
              _ShadePageLayer(
                key: ValueKey<int>(surface.id),
                surface: surface,
              )
            else
              _PopupLayer(key: ValueKey<int>(surface.id), surface: surface),
      ],
    );
  }
}

class _PopupHandle implements ShellPopupHandle {
  const _PopupHandle(this._popups, this.id);

  final ShellPopupController _popups;

  @override
  final int id;

  @override
  void close() => _popups.close(id);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

/// A page of the shade. It fades and moves with the shade under it, follows
/// a finger that drags the shade, and is gone when the shade is: whatever
/// closes the shade, no page is left over home.
class _ShadePageLayer extends ConsumerStatefulWidget {
  const _ShadePageLayer({required this.surface, super.key});

  final ManagedShellPopup surface;

  @override
  ConsumerState<_ShadePageLayer> createState() => _ShadePageLayerState();
}

class _ShadePageLayerState extends ConsumerState<_ShadePageLayer> {
  static final Animatable<double> _cover = Animatable.fromCallback(
    ColorOsShadeMotion.blurFraction,
  );

  /// Nothing of the page is seen below this, while the shade's spring still
  /// has a way to go.
  static const double _gone = 0.02;

  late final Animation<double> _progress = ref.read(shadeProgressProvider)
    ..addListener(_follow);

  /// The shade's progress also changes while a scene is torn down, when this
  /// widget may no longer look anything up.
  late final ProviderContainer _session = ProviderScope.containerOf(
    context,
    listen: false,
  );

  bool get _closing {
    final shell = _session.read(referenceShellProvider);
    return !shell.quickSettingsVisible && !shell.quickSettingsDragActive;
  }

  @override
  void initState() {
    super.initState();
    _session;
    _progress;
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  void _follow() {
    if (!mounted || !_closing || _progress.value > _gone) return;
    final popups = _session.read(shellPopupControllerProvider.notifier);
    final id = widget.surface.id;
    // The shade may be moving, or going away, in the middle of a frame.
    scheduleMicrotask(() => popups.completeClose(id));
  }

  @override
  void dispose() {
    _progress.removeListener(_follow);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final closing = ref.watch(
      referenceShellProvider.select(
        (shell) =>
            !shell.quickSettingsVisible && !shell.quickSettingsDragActive,
      ),
    );
    // A shade dragged shut has no way left to move when it is let go.
    ref.listen(
      referenceShellProvider.select((shell) => shell.quickSettingsDragActive),
      (_, _) => _follow(),
    );
    final popups = ref.read(shellPopupControllerProvider.notifier);
    final page = Stack(
      fit: StackFit.expand,
      children: [
        ShadeDismissGesture(
          progress: _progress,
          child: _PopupLayer(surface: widget.surface),
        ),
        MobileBackGestureLayer(onBack: () => popups.close(widget.surface.id)),
      ],
    );
    return IgnorePointer(
      ignoring: closing,
      child: ref.watch(shadeSheetProvider)
          ? AnimatedBuilder(
              animation: _progress,
              child: page,
              builder: (context, child) => FractionalTranslation(
                translation: Offset(0, _progress.value.clamp(0.0, 1.0) - 1),
                child: child,
              ),
            )
          : FadeTransition(
              opacity: _progress.drive(_cover),
              child: ColorOsShadeContentTranslation(
                progress: _progress,
                child: page,
              ),
            ),
    );
  }
}

class _PopupLayer extends ConsumerStatefulWidget {
  const _PopupLayer({required this.surface, super.key});

  final ManagedShellPopup surface;

  @override
  ConsumerState<_PopupLayer> createState() => _PopupLayerState();
}

class _PopupLayerState extends ConsumerState<_PopupLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _shown;
  late final Animation<double> _scale;
  late final _PopupHandle _handle = _PopupHandle(
    ref.read(shellPopupControllerProvider.notifier),
    widget.surface.id,
  );
  final FocusScopeNode _focus = FocusScopeNode(
    debugLabel: 'managed-shell-surface',
  );
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    final duration =
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations
        ? Duration.zero
        : widget.surface.transitionDuration;
    _controller = MotionController(
      vsync: this,
      duration: duration,
      reverseDuration: duration,
    );
    _shown = CurvedAnimation(
      parent: _controller,
      curve: Motion.md3EmphasizedDecelerate,
      reverseCurve: Motion.md3EmphasizedAccelerate,
    );
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(_shown);
    unawaited(_controller.forward());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.surface.closing) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant _PopupLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.surface.closing || _closing) return;
    _closing = true;
    final popups = ref.read(shellPopupControllerProvider.notifier);
    _controller.reverse().whenCompleteOrCancel(() {
      if (mounted) popups.completeClose(widget.surface.id);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _shown.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.surface;
    final policy = surface.dismissPolicy;
    return IgnorePointer(
      ignoring: surface.closing,
      child: FadeTransition(
        opacity: _shown,
        child: FocusScope(
          node: _focus,
          onKeyEvent: (_, event) {
            if (policy == ShellDismissPolicy.outsideTapAndEscape &&
                event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              _handle.close();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: policy == ShellDismissPolicy.none
                      ? null
                      : _handle.close,
                  child: ColoredBox(
                    color:
                        surface.barrierColor ??
                        context.shellColors.overviewScrim,
                  ),
                ),
                ScaleTransition(
                  scale: _scale,
                  // What is no button on a popup does nothing, whatever a
                  // tap around it means.
                  child: GestureDetector(
                    onTap: () {},
                    child: surface.builder(context, _handle),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
