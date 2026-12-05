import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'mobile_contracts.dart';

const _kRobotoFlex = 'RobotoFlex';
const _kSdkPackage = 'denial_flutter_sdk';

/// Default Denial Material You implementation of [LockFaceDelegate].
///
/// Skins presentation ONLY and delegates every PIN and biometric verification
/// request to the core-owned [LockVerificationCallback].
final class MaterialYouLockFace implements LockFaceDelegate {
  const MaterialYouLockFace({
    required this.hoursLabel,
    required this.minutesLabel,
    required this.dateLabel,
    this.notificationCounts = const <String, int>{},
    this.media,
    this.subjectDepthLayer,
    this.onUnlocked,
  });

  final String hoursLabel;
  final String minutesLabel;
  final String dateLabel;
  final Map<String, int> notificationCounts;
  final MobileMediaState? media;
  final Widget? subjectDepthLayer;
  final VoidCallback? onUnlocked;

  @override
  Widget buildLockFace(
    BuildContext context, {
    required double aodProgress,
    required LockVerificationCallback verify,
  }) => PhoneLockScreen(
    hoursLabel: hoursLabel,
    minutesLabel: minutesLabel,
    dateLabel: dateLabel,
    aodProgress: aodProgress,
    verify: verify,
    notificationCounts: notificationCounts,
    media: media,
    subjectDepthLayer: subjectDepthLayer,
    onUnlocked: onUnlocked,
  );
}

/// Variable-font Depth AOD & Glass PIN Lock surface (`ROADMAP.md` §8.3):
/// - Stacked variable `RobotoFlex` clock (`wght: 800 -> 150` smooth spring
///   interpolation into AOD with zero face swap)
/// - Optional foreground subject depth matte layer overlapping the lower clock
///   edge
/// - Privacy-safe notification count pills (`1 px` hairlines in AOD)
/// - Frosted media pill & `fingerprint_mark`
/// - `3×4` `72 px` circular -> `24 px` squircle `GlassBox` PIN pad with
///   horizontal wrong-PIN shake (`PinShakeSpring`)
/// - Security invariant: NEVER checks credentials locally; delegates 100% to
///   Denial core's [verify] callback.
class PhoneLockScreen extends StatefulWidget {
  const PhoneLockScreen({
    required this.hoursLabel,
    required this.minutesLabel,
    required this.dateLabel,
    required this.aodProgress,
    required this.verify,
    this.notificationCounts = const <String, int>{},
    this.media,
    this.subjectDepthLayer,
    this.pinLength = 6,
    this.showPinPad = false,
    this.onUnlocked,
    super.key,
  });

  final String hoursLabel;
  final String minutesLabel;
  final String dateLabel;

  /// `0.0` = active Lock Screen, `1.0` = Always-On Display.
  final double aodProgress;

  /// Core-owned verification callback (PAM / polkit / fingerprint).
  final LockVerificationCallback verify;

  /// Privacy-safe per-app unread counts (icons + counts only until unlocked).
  final Map<String, int> notificationCounts;
  final MobileMediaState? media;

  /// Optional foreground subject depth matte overlapping the lower clock edge.
  final Widget? subjectDepthLayer;
  final int pinLength;
  final bool showPinPad;
  final VoidCallback? onUnlocked;

  @override
  State<PhoneLockScreen> createState() => _PhoneLockScreenState();
}

class _PhoneLockScreenState extends State<PhoneLockScreen>
    with SingleTickerProviderStateMixin {
  late bool _pinOpen = widget.showPinPad;
  final _pinBuffer = StringBuffer();
  bool _verifying = false;
  String? _statusMessage;

  late final PinShakeSpring _shakeSpring = PinShakeSpring();
  late final _PinShakeController _shakeController = _PinShakeController(
    this,
    _shakeSpring,
  );

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _submitPin() async {
    if (_verifying || _pinBuffer.isEmpty) return;
    setState(() {
      _verifying = true;
      _statusMessage = null;
    });
    final candidate = _pinBuffer.toString();
    final result = await widget.verify(LockVerificationRequest.pin(candidate));
    if (!mounted) return;
    if (result.accepted) {
      HapticFeedback.lightImpact();
      _pinBuffer.clear();
      setState(() => _verifying = false);
      widget.onUnlocked?.call();
      return;
    }
    HapticFeedback.heavyImpact();
    _pinBuffer.clear();
    _shakeSpring.trigger();
    _shakeController.kick(
      reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
    );
    setState(() {
      _verifying = false;
      _statusMessage = result.errorMessage ?? 'Incorrect PIN';
    });
  }

  Future<void> _requestBiometric() async {
    if (_verifying) return;
    HapticFeedback.selectionClick();
    setState(() {
      _verifying = true;
      _statusMessage = null;
    });
    final result = await widget.verify(
      const LockVerificationRequest.biometric(),
    );
    if (!mounted) return;
    setState(() => _verifying = false);
    if (result.accepted) {
      widget.onUnlocked?.call();
    } else {
      HapticFeedback.heavyImpact();
      _shakeSpring.trigger();
      _shakeController.kick(
        reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      );
      setState(() => _statusMessage = result.errorMessage);
    }
  }

  void _appendDigit(String digit) {
    if (_verifying || _pinBuffer.length >= widget.pinLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pinBuffer.write(digit);
      _statusMessage = null;
    });
    if (_pinBuffer.length == widget.pinLength) {
      _submitPin();
    }
  }

  void _backspace() {
    if (_verifying || _pinBuffer.isEmpty) return;
    final current = _pinBuffer.toString();
    _pinBuffer
      ..clear()
      ..write(current.substring(0, current.length - 1));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);

    return SpringValue(
      value: widget.aodProgress.clamp(0.0, 1.0),
      spring: LiquidSprings.layout,
      builder: (context, aod, _) {
        final t = aod.clamp(0.0, 1.0);
        final clockWeight = LockAodMath.robotoFlexWeightForAod(t);
        final isAod = t > 0.65;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(Colors.transparent, Colors.black, t * 0.92),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  Text(
                    widget.dateLabel,
                    style: TextStyle(
                      fontFamily: _kRobotoFlex,
                      package: _kSdkPackage,
                      fontSize: 15,
                      color: scheme.onSurface.withValues(alpha: 1.0 - t * 0.35),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Stacked variable RobotoFlex clock + optional foreground depth matte
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.hoursLabel,
                            style: TextStyle(
                              fontFamily: _kRobotoFlex,
                              package: _kSdkPackage,
                              fontSize: 108,
                              height: 0.9,
                              color: scheme.primaryFixedDim,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              fontVariations: [
                                FontVariation('wght', clockWeight),
                                const FontVariation(
                                  'wdth',
                                  LockAodMath.lockClockWidth,
                                ),
                                const FontVariation(
                                  'opsz',
                                  LockAodMath.lockClockOpsz,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            widget.minutesLabel,
                            style: TextStyle(
                              fontFamily: _kRobotoFlex,
                              package: _kSdkPackage,
                              fontSize: 108,
                              height: 0.9,
                              color: Colors.white,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              fontVariations: [
                                FontVariation('wght', clockWeight),
                                const FontVariation(
                                  'wdth',
                                  LockAodMath.lockClockWidth,
                                ),
                                const FontVariation(
                                  'opsz',
                                  LockAodMath.lockClockOpsz,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (widget.subjectDepthLayer != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: widget.subjectDepthLayer!,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Privacy-safe notification count pills (1 px hairlines in AOD)
                  if (widget.notificationCounts.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final entry in widget.notificationCounts.entries)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: isAod
                                  ? Colors.transparent
                                  : tokens.glassPillFill,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isAod
                                    ? scheme.onSurface.withValues(alpha: 0.45)
                                    : tokens.glassRimHairline,
                                width: 1.0,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.notifications_none_rounded,
                                    size: 14,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${entry.value}',
                                    style: TextStyle(
                                      fontFamily: _kRobotoFlex,
                                      package: _kSdkPackage,
                                      fontSize: 12,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),

                  // Frosted media pill (shown when not in deep AOD)
                  if (widget.media != null && !isAod && !_pinOpen) ...[
                    const SizedBox(height: 18),
                    GlassBox(
                      tier: GlassTier.pill,
                      radius: 24,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.media!.playing
                                ? Icons.equalizer_rounded
                                : Icons.music_note_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              '${widget.media!.title} · ${widget.media!.artist}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: _kRobotoFlex,
                                package: _kSdkPackage,
                                fontSize: 13,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const Spacer(),

                  // 3x4 72px circular -> 24px squircle GlassBox PIN pad
                  if (_pinOpen && !isAod) ...[
                    AnimatedBuilder(
                      animation: _shakeController,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(_shakeSpring.offsetX, 0),
                        child: child,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < widget.pinLength; i++)
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < _pinBuffer.length
                                    ? scheme.primary
                                    : scheme.onSurface.withValues(alpha: 0.25),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_statusMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(
                            fontFamily: _kRobotoFlex,
                            package: _kSdkPackage,
                            fontSize: 12,
                            color: scheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    _PinPadGrid(
                      onDigit: _appendDigit,
                      onBackspace: _backspace,
                      onSubmit: _submitPin,
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Fingerprint mark + PIN toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!isAod)
                        GlassSurfaceCard(
                          radius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          onTap: () => setState(() => _pinOpen = !_pinOpen),
                          child: Text(
                            _pinOpen ? 'Hide PIN' : 'PIN',
                            style: TextStyle(
                              fontFamily: _kRobotoFlex,
                              package: _kSdkPackage,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      if (!isAod) const SizedBox(width: 18),
                      Squash(
                        child: GestureDetector(
                          onTap: _requestBiometric,
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isAod
                                  ? Colors.transparent
                                  : tokens.glassTileFill,
                              border: Border.all(
                                color: scheme.primary.withValues(
                                  alpha: isAod ? 0.55 : 0.75,
                                ),
                                width: 1.25,
                              ),
                            ),
                            child: Icon(
                              Icons.fingerprint_rounded,
                              size: 32,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PinPadGrid extends StatelessWidget {
  const _PinPadGrid({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['back', '0', 'ok'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final key in row)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: _PinGlassKey(
                      keyId: key,
                      onTap: switch (key) {
                        'back' => onBackspace,
                        'ok' => onSubmit,
                        _ => () => onDigit(key),
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PinGlassKey extends StatefulWidget {
  const _PinGlassKey({required this.keyId, required this.onTap});

  final String keyId;
  final VoidCallback onTap;

  @override
  State<_PinGlassKey> createState() => _PinGlassKeyState();
}

class _PinGlassKeyState extends State<_PinGlassKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Squash(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: SpringValue(
          value: _pressed ? 1.0 : 0.0,
          spring: LiquidSprings.stretch,
          builder: (context, p, _) {
            final radius = LockAodMath.pinKeyRadius(p);
            return SizedBox(
              width: LockAodMath.pinKeySize,
              height: LockAodMath.pinKeySize,
              child: GlassBox(
                tier: GlassTier.pill,
                radius: radius,
                child: Center(
                  child: switch (widget.keyId) {
                    'back' => Icon(
                      Icons.backspace_outlined,
                      size: 22,
                      color: scheme.onSurface,
                    ),
                    'ok' => Icon(
                      Icons.check_rounded,
                      size: 24,
                      color: scheme.primary,
                    ),
                    _ => Text(
                      widget.keyId,
                      style: TextStyle(
                        fontFamily: _kRobotoFlex,
                        package: _kSdkPackage,
                        fontSize: 26,
                        fontWeight: FontWeight.w400,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

final class _PinShakeController extends LiquidMotionController {
  _PinShakeController(super.vsync, this._shake);

  final PinShakeSpring _shake;

  @override
  List<LiquidSpring> get springs => const [];

  @override
  bool advance(double dt) {
    _shake.step(dt);
    return _shake.resting;
  }

  @override
  void kick({required bool reduceMotion}) {
    if (reduceMotion) {
      _shake.settle();
    }
    super.kick(reduceMotion: reduceMotion);
  }
}
