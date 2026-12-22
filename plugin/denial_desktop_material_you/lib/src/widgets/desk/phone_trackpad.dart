import 'dart:async';

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/rendering.dart' show AppIconImage;
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart'
    show hapticsServiceProvider;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../state/desk_session.dart';
import '../../state/osk_split.dart';
import '../../state/phone_desk.dart';
import '../../state/phone_desk_input.dart';
import '../../state/reference_shell_controller.dart';
import '../../state/reference_shell_metrics.dart';
import '../google/google_look.dart';
import '../google/google_motion.dart';
import '../overview/overview_card_label.dart' show windowApplicationProvider;
import 'desk_button.dart';
import 'desk_text.dart';
import 'trackpad_gestures.dart';

/// The phone as the desk's trackpad. It lies over home and apps and under
/// the status bar, the shade, the keyboard and the gesture pill, so the phone
/// around it still is one.
class PhoneTrackpadLayer extends ConsumerStatefulWidget {
  const PhoneTrackpadLayer({super.key});

  @override
  ConsumerState<PhoneTrackpadLayer> createState() => _PhoneTrackpadLayerState();
}

class _PhoneTrackpadLayerState extends ConsumerState<PhoneTrackpadLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController.unbounded(
    vsync: this,
    value: ref.read(trackpadOpenProvider) ? 1 : 0,
  );
  late bool _built = ref.read(trackpadOpenProvider);

  @override
  void initState() {
    super.initState();
    _shown.addStatusListener((status) {
      if (status == AnimationStatus.completed && _shown.value < 0.5) {
        setState(() => _built = false);
      }
    });
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(deskSessionProvider.select((_) => null));
    ref.listen(trackpadOpenProvider, (_, open) {
      if (open) setState(() => _built = true);
      springControllerTo(
        _shown,
        open ? 1 : 0,
        GoogleSprings.standard,
        still: MediaQuery.disableAnimationsOf(context),
      );
    });
    if (!_built) return const SizedBox.shrink();
    final open = ref.watch(trackpadOpenProvider);
    return AnimatedBuilder(
      animation: _shown,
      builder: (context, child) {
        final t = _shown.value;
        return Opacity(
          opacity: (t * 1.6).clamp(0.0, 1.0),
          child: FractionalTranslation(
            translation: Offset(0, (1 - t).clamp(0.0, 1.0) * 0.08),
            child: child,
          ),
        );
      },
      child: IgnorePointer(
        ignoring: !open,
        child: ShellInputScope(
          enabled: open && ShellInputScope.enabledOf(context),
          child: const _Trackpad(),
        ),
      ),
    );
  }
}

class _Trackpad extends ConsumerWidget {
  const _Trackpad();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = GoogleLook.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final keyboard = ref.watch(
      referenceShellProvider.select(
        (shell) => (up: shell.edgePanelVisible, shortcuts: shell.oskShortcuts),
      ),
    );
    final split = ref.watch(oskSplitProvider);
    return ShellInputRegion(
      debugLabel: 'Phone trackpad',
      child: ColoredBox(
        color: scheme.surface,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final short = size.height < 480;
            final below = keyboard.up
                ? ReferenceShellMetrics.edgePanelHeight(
                        size,
                        shortcuts: keyboard.shortcuts,
                        split: split,
                      ) +
                      12
                : padding.bottom + 32;
            const pad = Expanded(child: _Pad());
            return AnimatedPadding(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.fromLTRB(
                padding.left + 16,
                padding.top + ReferenceShellMetrics.statusBarHeight + 4,
                padding.right + 16,
                below,
              ),
              child: short
                  // On its side the height is the pad's.
                  ? const Row(
                      children: [
                        pad,
                        SizedBox(width: 12),
                        _Controls(axis: Axis.vertical),
                      ],
                    )
                  : Column(
                      children: [
                        const _Heading(),
                        const SizedBox(height: 12),
                        pad,
                        if (!keyboard.up) const SizedBox(height: 12),
                        if (!keyboard.up)
                          const _Controls(axis: Axis.horizontal),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// Which monitor this moves over, and the app in front there, which one tap
/// brings to the phone.
class _Heading extends ConsumerWidget {
  const _Heading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = GoogleLook.of(context);
    final monitor = ref.watch(
      deskSessionProvider.select((session) => session.monitor),
    );
    final window = ref.watch(_deskAppProvider);
    final app = window == null
        ? null
        : ref.watch(windowApplicationProvider(window.appId));
    final name = window == null
        ? null
        : app?.name ?? localizedWindowTitle(context, window);
    final place = monitor?.name ?? 'Monitor';
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 36,
            child: window == null
                ? Icon(
                    Icons.desktop_windows_rounded,
                    size: 26,
                    color: scheme.onSurfaceVariant,
                  )
                : app?.icon != null
                ? Icon(app!.icon, size: 28, color: scheme.onSurface)
                : AppIconImage(iconPath: app?.iconPath),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name ?? place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: deskText(
                    context,
                    scheme.onSurface,
                    17,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  name == null ? 'Trackpad' : 'On $place',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: deskText(context, scheme.onSurfaceVariant, 13),
                ),
              ],
            ),
          ),
          if (window != null) ...[
            const SizedBox(width: 8),
            DeskButton(
              label: 'Bring $name to the phone',
              icon: Icons.install_mobile_rounded,
              onTap: () => _bringToPhone(ref, window),
            ),
          ],
          const SizedBox(width: 8),
          DeskButton(
            label: context.l10n.polkitClose,
            icon: Icons.close_rounded,
            tone: DeskButtonTone.plain,
            onTap: ref.read(deskSessionProvider.notifier).closeTrackpad,
          ),
        ],
      ),
    );
  }

}

void _bringToPhone(WidgetRef ref, DenialWindow window) {
  ref.read(hapticsServiceProvider).pulse();
  ref.read(deskSessionProvider.notifier).closeTrackpad();
  ref.read(referenceShellProvider.notifier).sendToPhone(window);
}

String _appName(BuildContext context, WidgetRef ref, DenialWindow window) =>
    ref.watch(windowApplicationProvider(window.appId)).name ??
    localizedWindowTitle(context, window);

/// The app in front on the desk, or the last one there: reaching for the
/// phone does not take it away.
final _deskAppProvider = Provider<DenialWindow?>((ref) {
  if (ref.watch(phoneDeskProvider) == null) return null;
  final desk = ref.watch(referenceShellProvider.select((shell) => shell.desk));
  final front = desk.foregroundWindow;
  if (front != null) return front;
  final open = desk.openAppWindows;
  return open.isEmpty ? null : open.last;
});

class _Controls extends ConsumerWidget {
  const _Controls({required this.axis});

  final Axis axis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final window = ref.watch(_deskAppProvider);
    final commands = ref.read(deskCommandsProvider);
    final shell = ref.read(referenceShellProvider.notifier);
    final keyboardUp = ref.watch(
      referenceShellProvider.select((state) => state.edgePanelVisible),
    );
    final height = axis == Axis.vertical ? 48.0 : 56.0;
    final buttons = <Widget>[
      DeskButton(
        label: 'Keyboard',
        icon: Icons.keyboard_rounded,
        height: height,
        selected: keyboardUp,
        text: axis == Axis.horizontal ? 'Type' : null,
        onTap: keyboardUp ? shell.dismissEdgePanel : shell.openEdgePanel,
      ),
      DeskButton(
        label: 'All windows',
        icon: Icons.grid_view_rounded,
        height: height,
        text: axis == Axis.horizontal ? 'Windows' : null,
        onTap: () => commands.add(DeskCommand.overview),
      ),
      DeskButton(
        label: 'Show desktop',
        icon: Icons.desktop_windows_rounded,
        height: height,
        text: axis == Axis.horizontal ? 'Desktop' : null,
        onTap: () => commands.add(DeskCommand.showDesktop),
      ),
    ];
    if (axis == Axis.vertical) {
      // All of them fit a phone on its side. Over the keyboard there may be room for less than all of them.
      return Center(
        widthFactor: 1,
        child: SingleChildScrollView(
          child: Column(
            spacing: 8,
            children: [
              DeskButton(
                label: context.l10n.polkitClose,
                icon: Icons.close_rounded,
                tone: DeskButtonTone.plain,
                height: height,
                onTap: ref.read(deskSessionProvider.notifier).closeTrackpad,
              ),
              if (window != null)
                DeskButton(
                  label: 'Bring ${_appName(context, ref, window)} to the phone',
                  icon: Icons.install_mobile_rounded,
                  height: height,
                  onTap: () => _bringToPhone(ref, window),
                ),
              ...buttons,
            ],
          ),
        ),
      );
    }
    return Row(
      spacing: 8,
      children: [for (final button in buttons) Expanded(child: button)],
    );
  }
}

/// The surface itself.
class _Pad extends ConsumerStatefulWidget {
  const _Pad();

  @override
  ConsumerState<_Pad> createState() => _PadState();
}

class _PadState extends ConsumerState<_Pad>
    with SingleTickerProviderStateMixin {
  late final DenialBridge _bridge = ref.read(denialBridgeProvider);
  late final TrackpadRegion _region = ref.read(trackpadRegionProvider.notifier);
  late final StreamSubscription<Offset> _positions;
  late final _Touches _touches = _Touches(this);
  late final DeskPointer _pointer = DeskPointer(
    move: _bridge.moveInputDeckPointer,
  );
  late final TrackpadGestures _gestures = TrackpadGestures(
    motion: (dx, dy) {
      final speed = ref.read(shellSettingsProvider).inputDeck.pointerSpeed;
      _pointer.shift(dx * speed, dy * speed);
    },
    scroll: (dx, dy, stop) {
      final way = ref.read(shellSettingsProvider).inputDeck.naturalScroll
          ? -1.0
          : 1.0;
      _bridge.scrollInputDeck(dx * way, dy * way, stop: stop);
    },
    button: (button, pressed) {
      if (pressed) ref.read(hapticsServiceProvider).tick();
      _bridge.inputDeckButton(button, pressed);
    },
    command: (command) {
      if (command != DeskCommand.settle) {
        ref.read(hapticsServiceProvider).tick();
      }
      ref.read(deskCommandsProvider).add(command);
    },
  );

  /// The hint goes with the first touch: whoever moves the pointer has read
  /// enough of it.
  bool _used = false;
  Rect? _published;

  @override
  void initState() {
    super.initState();
    _positions = _bridge.cursorPositions.listen((at) => _pointer.at = at);
    _region;
    _measure();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pointer.enter();
    });
  }

  /// Touches here must reach the shell as the keyboard's do, wherever the pad
  /// is after each layout.
  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final phone = ref.read(phoneDeskProvider)?.phoneRect;
      if (phone == null) return;
      final rect =
          (box.localToGlobal(Offset.zero) - phone.topLeft) & box.size;
      if (rect == _published) return;
      _published = rect;
      _region.set(rect);
    });
  }

  @override
  void dispose() {
    _gestures.cancel();
    _touches.dispose();
    unawaited(_positions.cancel());
    final region = _region;
    Future.microtask(() => region.set(null));
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return;
    ref.read(activeShellPartProvider.notifier).steer(event.pointer);
    // A touch hides the pointer; this one is about to move it.
    if (_touches.isEmpty) _bridge.moveInputDeckPointer(0, 0);
    if (!_used) setState(() => _used = true);
    _touches.down(event.pointer, event.localPosition);
    _gestures.down(event.pointer, event.localPosition, event.timeStamp);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final split = ref.watch(phoneDeskProvider);
    if (split != null) {
      _pointer
        ..phone = split.phoneRect
        ..desk = split.desks
            .map((desk) => desk.logicalRect)
            .reduce((left, right) => left.expandToInclude(right));
    }
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _measure();
        return true;
      },
      child: SizeChangedLayoutNotifier(
        child: Semantics(
          label: context.l10n.inputDeckTouchpadHint,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerMove: (event) {
              _touches.move(event.pointer, event.localPosition);
              _gestures.move(
                event.pointer,
                event.localPosition,
                event.timeStamp,
              );
            },
            onPointerUp: (event) {
              _touches.up(event.pointer);
              _gestures.up(event.pointer, event.timeStamp);
            },
            onPointerCancel: (event) {
              _touches.up(event.pointer);
              _gestures.up(event.pointer, event.timeStamp, cancelled: true);
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _TouchPainter(_touches, scheme.primary),
                      ),
                    ),
                    IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _used ? 0 : 1,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        child: const _Hint(),
                      ),
                    ),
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

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    Widget line(String fingers, String does) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Text.rich(
        TextSpan(
          text: '$fingers  ',
          style: deskText(
            context,
            scheme.onSurface,
            15,
            weight: FontWeight.w600,
          ),
          children: [
            TextSpan(
              text: does,
              style: deskText(context, scheme.onSurfaceVariant, 15),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
    return ExcludeSemantics(
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                line('One finger', 'move, tap to click'),
                line('Double tap and hold', 'drag'),
                line('Two fingers', 'scroll, tap to right-click'),
                line('Three fingers', 'up for windows, sideways to switch'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the fingers are: a solid disc under each, which shrinks away when it
/// lifts. Only the painter hears of it.
class _Touches extends ChangeNotifier {
  _Touches(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  static const Duration _fade = Duration(milliseconds: 180);
  static const double _radius = 30;

  final Map<int, Offset> _held = {};
  final List<({Offset at, Duration since})> _lifted = [];
  late final Ticker _ticker;
  Duration _now = Duration.zero;

  bool get isEmpty => _held.isEmpty;

  void down(int pointer, Offset at) {
    _held[pointer] = at;
    notifyListeners();
  }

  void move(int pointer, Offset at) {
    if (!_held.containsKey(pointer)) return;
    _held[pointer] = at;
    notifyListeners();
  }

  void up(int pointer) {
    final at = _held.remove(pointer);
    if (at == null) return;
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _lifted.clear();
      _ticker.start();
    }
    _lifted.add((at: at, since: _now));
    notifyListeners();
  }

  void _tick(Duration now) {
    _now = now;
    _lifted.removeWhere((touch) => now - touch.since >= _fade);
    if (_lifted.isEmpty) _ticker.stop();
    notifyListeners();
  }

  void paint(Canvas canvas, Color color) {
    final paint = Paint()..color = color.withValues(alpha: 0.28);
    for (final at in _held.values) {
      canvas.drawCircle(at, _radius, paint);
    }
    for (final touch in _lifted) {
      final left =
          1 -
          (_now - touch.since).inMicroseconds / _fade.inMicroseconds;
      if (left <= 0) continue;
      canvas.drawCircle(
        touch.at,
        _radius * (0.6 + 0.4 * left),
        paint..color = color.withValues(alpha: 0.28 * left),
      );
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _TouchPainter extends CustomPainter {
  _TouchPainter(this.touches, this.color) : super(repaint: touches);

  final _Touches touches;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => touches.paint(canvas, color);

  @override
  bool shouldRepaint(_TouchPainter oldDelegate) =>
      touches != oldDelegate.touches || color != oldDelegate.color;
}
