import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'mobile_contracts.dart';

const _kRobotoFlex = 'RobotoFlex';
const _kSdkPackage = 'denial_flutter_sdk';

/// External monitor hotplug `Display Connected` glass sheet (`ROADMAP.md` §8.4).
class DisplayConnectedGlassSheet extends StatelessWidget {
  const DisplayConnectedGlassSheet({
    required this.display,
    required this.visible,
    this.onUseTrackpad,
    this.onDismiss,
    super.key,
  });

  final ExternalDisplayInfo display;
  final bool visible;
  final VoidCallback? onUseTrackpad;
  final VoidCallback? onDismiss;

  String get _sideLabel => switch (display.geometry.side) {
    ExternalDisplaySide.left => 'Left',
    ExternalDisplaySide.right => 'Right',
    ExternalDisplaySide.top => 'Above',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SpringValue(
      value: visible ? 0.0 : 220.0,
      spring: LiquidSprings.slide,
      builder: (context, dy, child) {
        if (!visible && dy >= 218.0) return const SizedBox.shrink();
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: GlassBox(
        tier: GlassTier.panel,
        radius: 28,
        shadow: true,
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Symbols.monitor,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Display Connected',
                        style: TextStyle(
                          fontFamily: _kRobotoFlex,
                          package: _kSdkPackage,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        '${display.summary} · $_sideLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: _kRobotoFlex,
                          package: _kSdkPackage,
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Symbols.close, size: 18),
                  color: scheme.onSurfaceVariant,
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GlassSurfaceCard(
                    radius: 18,
                    selected: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    onTap: onUseTrackpad,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Symbols.touchApp,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Use Phone as Trackpad',
                          style: TextStyle(
                            fontFamily: _kRobotoFlex,
                            package: _kSdkPackage,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating `Move <App> to Display` glass pill above the gesture bar firing a
/// `4 deg` directional throw velocity vector onto the attached monitor.
class MoveAppToDisplayPill extends StatelessWidget {
  const MoveAppToDisplayPill({
    required this.appLabel,
    required this.display,
    required this.onThrowToDisplay,
    super.key,
  });

  final String appLabel;
  final ExternalDisplayInfo display;
  final ValueChanged<WindowThrowVector> onThrowToDisplay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Squash(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.mediumImpact();
          final vector = RecentsMetrics.computeWindowThrowVector(
            side: display.geometry.side,
          );
          onThrowToDisplay(vector);
        },
        child: GlassBox(
          tier: GlassTier.pill,
          radius: 999,
          shadow: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.openInNew, size: 16, color: scheme.primary),
              const SizedBox(width: 8),
              Text(
                'Move $appLabel to Display',
                style: TextStyle(
                  fontFamily: _kRobotoFlex,
                  package: _kSdkPackage,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen obsidian Glass Haptic Trackpad (`ROADMAP.md` §8.4):
/// - 1-finger velocity-accelerated glide (`acc = 2.0 + min(3.2, v * 0.12)`)
///   with a glowing radial touch halo and living rim light
/// - 1-finger tap = primary click, 2-finger tap = secondary click
/// - 2-finger drag = pixel-precise inertial scroll
/// - 3-finger swipe = workspace left/right, overview up, show desktop down
///   with haptic ticks on threshold crossing
/// - Top bar: remote Omnibox keyboard bridge, Show Desktop, Pull App Back, Exit
class GlassHapticTrackpad extends StatefulWidget {
  const GlassHapticTrackpad({
    required this.display,
    required this.sink,
    this.onExit,
    super.key,
  });

  final ExternalDisplayInfo display;
  final VirtualTrackpadSink sink;
  final VoidCallback? onExit;

  @override
  State<GlassHapticTrackpad> createState() => _GlassHapticTrackpadState();
}

class _GlassHapticTrackpadState extends State<GlassHapticTrackpad> {
  final _halo = _TrackpadHaloNotifier();
  final _remoteTextController = TextEditingController();
  final _remoteFocusNode = FocusNode();

  final Map<int, Offset> _pointers = {};
  final Map<int, Duration> _pointerTimestamps = {};
  int _peakPointers = 0;
  double _totalMoveDistance = 0;
  Offset _threeFingerAccum = Offset.zero;
  bool _threeFingerFired = false;
  bool _remoteKeyboardOpen = false;
  String? _lastGestureLabel;

  @override
  void dispose() {
    _halo.dispose();
    _remoteTextController.dispose();
    _remoteFocusNode.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    _pointerTimestamps[e.pointer] = e.timeStamp;
    if (_pointers.length > _peakPointers) {
      _peakPointers = _pointers.length;
    }
    if (_pointers.length == 1) {
      _totalMoveDistance = 0;
      _threeFingerAccum = Offset.zero;
      _threeFingerFired = false;
      _halo.update(e.localPosition, active: true);
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    final prevPos = _pointers[e.pointer];
    final prevTs = _pointerTimestamps[e.pointer];
    _pointers[e.pointer] = e.localPosition;
    _pointerTimestamps[e.pointer] = e.timeStamp;
    if (prevPos == null) return;

    final delta = e.localPosition - prevPos;
    _totalMoveDistance += delta.distance;

    final dtSeconds = prevTs == null
        ? (1 / 120)
        : ((e.timeStamp - prevTs).inMicroseconds / 1e6).clamp(1 / 240, 1 / 20);

    final count = _pointers.length;
    if (count == 1) {
      _halo.update(e.localPosition, active: true);
      final moved = TrackpadMath.accelerateDelta(
        dx: delta.dx,
        dy: delta.dy,
        dtSeconds: dtSeconds,
      );
      widget.sink.sendRelativeMotion(moved.dx, moved.dy);
    } else if (count == 2) {
      // Average over the two fingers by dividing by 2 per pointer event.
      widget.sink.sendScroll(delta.dx * 0.5, delta.dy * 0.5);
    } else if (count >= 3 && !_threeFingerFired) {
      _threeFingerAccum += delta / count.toDouble();
      final gesture = TrackpadMath.recognizeThreeFingerGesture(
        totalDx: _threeFingerAccum.dx,
        totalDy: _threeFingerAccum.dy,
      );
      if (gesture != ThreeFingerGesture.none) {
        _threeFingerFired = true;
        HapticFeedback.mediumImpact();
        widget.sink.sendThreeFingerGesture(gesture);
        setState(() {
          _lastGestureLabel = switch (gesture) {
            ThreeFingerGesture.workspaceLeft => 'Workspace Left',
            ThreeFingerGesture.workspaceRight => 'Workspace Right',
            ThreeFingerGesture.overviewUp => 'Overview',
            ThreeFingerGesture.showDesktopDown => 'Show Desktop',
            ThreeFingerGesture.none => null,
          };
        });
      }
    }
  }

  void _onPointerUpOrCancel(PointerEvent e) {
    _pointers.remove(e.pointer);
    _pointerTimestamps.remove(e.pointer);
    if (_pointers.isEmpty) {
      _halo.update(null, active: false);
      if (_totalMoveDistance < 10.0) {
        if (_peakPointers == 1) {
          HapticFeedback.selectionClick();
          widget.sink.sendPrimaryClick();
        } else if (_peakPointers == 2) {
          HapticFeedback.lightImpact();
          widget.sink.sendSecondaryClick();
        }
      }
      _peakPointers = 0;
      _totalMoveDistance = 0;
      _threeFingerAccum = Offset.zero;
      _threeFingerFired = false;
    }
  }

  void _toggleRemoteOmnibox() {
    HapticFeedback.selectionClick();
    setState(() => _remoteKeyboardOpen = !_remoteKeyboardOpen);
    if (_remoteKeyboardOpen) {
      widget.sink.openRemoteOmnibox();
      _remoteFocusNode.requestFocus();
    } else {
      _remoteFocusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);

    return GlassBox(
      tier: GlassTier.scrim,
      radius: 0,
      tint: const Color(0xFF0A0B0E),
      child: SafeArea(
        child: Column(
          children: [
            // Top Edge Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  _TrackpadActionChip(
                    icon: Symbols.search,
                    label: 'Omnibox',
                    active: _remoteKeyboardOpen,
                    onTap: _toggleRemoteOmnibox,
                  ),
                  const SizedBox(width: 8),
                  _TrackpadActionChip(
                    icon: Symbols.desktopWindows,
                    label: 'Desktop',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.sink.showDesktop();
                    },
                  ),
                  const SizedBox(width: 8),
                  _TrackpadActionChip(
                    icon: Symbols.callReceived,
                    label: 'Pull Back',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.sink.pullActiveAppToPhone();
                    },
                  ),
                  const Spacer(),
                  _TrackpadActionChip(
                    icon: Symbols.close,
                    label: 'Exit',
                    onTap: widget.onExit,
                  ),
                ],
              ),
            ),

            // Remote Omnibox keyboard bridge
            SpringHeight(
              animateOn: _remoteKeyboardOpen,
              child: _remoteKeyboardOpen
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      child: TextField(
                        contextMenuBuilder: shellTextMenu,
                        controller: _remoteTextController,
                        focusNode: _remoteFocusNode,
                        style: TextStyle(
                          fontFamily: _kRobotoFlex,
                          package: _kSdkPackage,
                          fontSize: 14,
                          color: scheme.onSurface,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Type into ${widget.display.name} Omnibox…',
                          isDense: true,
                          filled: true,
                          fillColor: tokens.glassTileFill,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: widget.sink.sendRemoteText,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            // Main obsidian Glass Haptic Trackpad surface
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _onPointerDown,
                  onPointerMove: _onPointerMove,
                  onPointerUp: _onPointerUpOrCancel,
                  onPointerCancel: _onPointerUpOrCancel,
                  child: GlassBox(
                    tier: GlassTier.panel,
                    radius: 28,
                    rimIntensity: 1.15,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _TrackpadHaloPainter(
                          notifier: _halo,
                          accent: scheme.primary,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.display.summary,
                                style: TextStyle(
                                  fontFamily: _kRobotoFlex,
                                  package: _kSdkPackage,
                                  fontSize: 13,
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (_lastGestureLabel != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _lastGestureLabel!,
                                  style: TextStyle(
                                    fontFamily: _kRobotoFlex,
                                    package: _kSdkPackage,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.primary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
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

class _TrackpadActionChip extends StatelessWidget {
  const _TrackpadActionChip({
    required this.icon,
    required this.label,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? scheme.onSecondaryContainer : scheme.onSurface;
    return GlassSurfaceCard(
      radius: 999,
      selected: active,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.when(icon, on: active), size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: _kRobotoFlex,
              package: _kSdkPackage,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

final class _TrackpadHaloNotifier extends ChangeNotifier {
  Offset? position;
  bool active = false;

  void update(Offset? pos, {required bool active}) {
    position = pos;
    this.active = active;
    notifyListeners();
  }
}

class _TrackpadHaloPainter extends CustomPainter {
  _TrackpadHaloPainter({required this.notifier, required this.accent})
    : super(repaint: notifier);

  final _TrackpadHaloNotifier notifier;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final pos = notifier.position;
    if (!notifier.active || pos == null) return;
    const radius = 84.0;
    final shader = RadialGradient(
      colors: [
        accent.withValues(alpha: 0.34),
        accent.withValues(alpha: 0.10),
        accent.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.45, 1.0],
    ).createShader(Rect.fromCircle(center: pos, radius: radius));
    canvas.drawCircle(pos, radius, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_TrackpadHaloPainter old) =>
      old.accent != accent || old.notifier != notifier;
}
