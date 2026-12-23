part of 'lock_screen_layer.dart';

const String _kLockFont = 'GoogleSansFlex';
const String _kLockFontPackage = 'denial_desktop_material_you';
const List<String> _kLockFontFallback = <String>[
  ShellText.variableFontFamily,
  ...ShellText.fallbackFontFamilies,
];

const List<Shadow> _kLockScrimShadows = <Shadow>[
  Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 1)),
  Shadow(color: Color(0x38000000), blurRadius: 16, offset: Offset(0, 2)),
];

const List<Shadow> _kLockClockShadows = <Shadow>[
  Shadow(color: Color(0x30000000), blurRadius: 6, offset: Offset(0, 2)),
  Shadow(color: Color(0x28000000), blurRadius: 24, offset: Offset(0, 6)),
];

const List<String> _kShortWeekdays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _kShortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

TextStyle _lockTextStyle({
  required double fontSize,
  double? height,
  double? letterSpacing,
  FontWeight fontWeight = FontWeight.w500,
  Color color = Colors.white,
  List<Shadow>? shadows,
  List<FontFeature>? fontFeatures,
  List<FontVariation>? fontVariations,
}) {
  return TextStyle(
    fontFamily: _kLockFont,
    package: _kLockFontPackage,
    fontFamilyFallback: _kLockFontFallback,
    fontSize: fontSize,
    height: height,
    letterSpacing: letterSpacing,
    fontWeight: fontWeight,
    color: color,
    shadows: shadows,
    fontFeatures: fontFeatures,
    fontVariations: fontVariations,
    decoration: TextDecoration.none,
  );
}

ColorScheme _lockColorScheme(BuildContext context) {
  final theme = ShellTheme.of(context);
  return ColorScheme.fromSeed(
    seedColor: theme.accent,
    brightness: theme.colors.brightness,
  );
}

String _formatLockShortDate(DateTime dt) {
  final day = _kShortWeekdays[(dt.weekday - 1).clamp(0, 6)];
  final month = _kShortMonths[(dt.month - 1).clamp(0, 11)];
  return '$day, $month ${dt.day}';
}

String _formatLockBarTime(DateTime dt, {required bool twentyFourHour}) {
  final mm = dt.minute.toString().padLeft(2, '0');
  if (twentyFourHour) {
    final hh = dt.hour.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
  final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  return '$h12:$mm';
}

(String, String) _formatStackedClockParts(
  DateTime dt, {
  required bool twentyFourHour,
}) {
  final mm = dt.minute.toString().padLeft(2, '0');
  if (twentyFourHour) {
    return (dt.hour.toString().padLeft(2, '0'), mm);
  }
  final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  return (h12.toString().padLeft(2, '0'), mm);
}

/// Cached local account display name and avatar file path for the lock sheet.
@immutable
class _LockUserProfile {
  const _LockUserProfile({required this.displayName, this.avatarPath});

  final String displayName;
  final String? avatarPath;

  String get initial {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  static Future<_LockUserProfile>? _cached;

  static Future<_LockUserProfile> load() => _cached ??= _resolve();

  static Future<_LockUserProfile> _resolve() async {
    final user = (Platform.environment['USER'] ?? '').trim();
    final home = (Platform.environment['HOME'] ?? '').trim();
    var displayName = user.isNotEmpty ? user : 'User';

    if (user.isNotEmpty) {
      try {
        final passwd = File('/etc/passwd');
        if (await passwd.exists()) {
          final lines = await passwd.readAsLines();
          for (final line in lines) {
            if (!line.startsWith('$user:')) continue;
            final parts = line.split(':');
            if (parts.length >= 5) {
              final gecos = parts[4].split(',').first.trim();
              if (gecos.isNotEmpty) {
                displayName = gecos;
              }
            }
            break;
          }
        }
      } on Object {
        // Fall back to $USER.
      }
    }

    String? avatarPath;
    final candidates = <String>[
      if (user.isNotEmpty) '/var/lib/AccountsService/icons/$user',
      if (home.isNotEmpty) '$home/.face',
      if (home.isNotEmpty) '$home/.face.icon',
    ];
    for (final path in candidates) {
      try {
        final file = File(path);
        if (await file.exists() && await file.length() > 0) {
          avatarPath = path;
          break;
        }
      } on Object {
        // Skip unreadable paths.
      }
    }

    return _LockUserProfile(displayName: displayName, avatarPath: avatarPath);
  }
}

/// Unlocks KWallet (`ksecretd`) and/or GNOME Keyring after PAM confirms the
/// lockscreen password, passing the verified secret strictly over stdin to
/// `denial-unlock-wallets` (never argv or environment variables).
Future<void> _unlockSessionWallets(String password) async {
  if (password.isEmpty) return;
  final home = (Platform.environment['HOME'] ?? '').trim();
  final candidates = <String>[
    if (home.isNotEmpty) '$home/.local/bin/denial-unlock-wallets',
    '/usr/local/bin/denial-unlock-wallets',
    '/usr/bin/denial-unlock-wallets',
  ];
  String? helper;
  for (final path in candidates) {
    try {
      if (await File(path).exists()) {
        helper = path;
        break;
      }
    } on Object {
      // Skip unreadable paths.
    }
  }
  if (helper == null) return;
  try {
    final process = await Process.start(helper, const <String>[]);
    process.stdin.add(utf8.encode(password));
    await process.stdin.flush();
    await process.stdin.close();
  } on Object {
    // Best effort; never interfere with session unlock.
  }
}

/// Complete Googlebook OS desktop lock screen experience:
/// - Edge-to-edge transparent top status bar (`10:04  Wed, Oct 14` on the left;
///   tonal `Sign out` pill + Wi-Fi + battery fuel capsule on the right).
/// - Crisp full-bleed wallpaper with centered luminous stacked two-line clock
///   and date at rest, plus bottom `Press any key to unlock` cue.
/// - Pressing any key or clicking smoothly frosts the wallpaper and reveals
///   a centered translucent Material 3 unlock card with circular avatar, name
///   pill, pill password/PIN field, and bottom-right Sleep / Power / Cancel
///   actions.
class _GooglebookDesktopLockPane extends ConsumerStatefulWidget {
  const _GooglebookDesktopLockPane({
    required this.authenticationEnabled,
    required this.sheetVisible,
    required this.authentication,
    required this.controller,
    required this.focusNode,
    required this.onShowAuthentication,
    required this.onSubmit,
    required this.onBegin,
    required this.onCancel,
    required this.onSwitchCredential,
    required this.usingPin,
    required this.clockScale,
    required this.showSystemStatus,
  });

  final bool authenticationEnabled;
  final bool sheetVisible;
  final AuthenticationState authentication;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onShowAuthentication;
  final VoidCallback onSubmit;
  final VoidCallback onBegin;
  final VoidCallback onCancel;
  final VoidCallback? onSwitchCredential;
  final bool usingPin;
  final double clockScale;
  final bool showSystemStatus;

  @override
  ConsumerState<_GooglebookDesktopLockPane> createState() =>
      _GooglebookDesktopLockPaneState();
}

class _GooglebookDesktopLockPaneState
    extends ConsumerState<_GooglebookDesktopLockPane>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheetReveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    reverseDuration: const Duration(milliseconds: 220),
    value: widget.sheetVisible ? 1.0 : 0.0,
  );
  _LockUserProfile _profile = _LockUserProfile(
    displayName: (Platform.environment['USER'] ?? '').trim().isNotEmpty
        ? Platform.environment['USER']!.trim()
        : 'User',
  );

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  Future<void> _loadProfile() async {
    final loaded = await _LockUserProfile.load();
    if (mounted) {
      setState(() => _profile = loaded);
    }
  }

  @override
  void didUpdateWidget(covariant _GooglebookDesktopLockPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sheetVisible != widget.sheetVisible) {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      if (disableAnimations) {
        _sheetReveal.value = widget.sheetVisible ? 1.0 : 0.0;
      } else if (widget.sheetVisible) {
        _sheetReveal.forward();
      } else {
        _sheetReveal.reverse();
      }
    }
  }

  @override
  void dispose() {
    _sheetReveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = _lockColorScheme(context);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final twentyFourHour = ref.watch(
      shellSettingsProvider.select(
        (settings) => settings.localization.twentyFourHourClock,
      ),
    );
    final media = ref.watch(mediaPlaybackProvider).value;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Subtle top and bottom readability scrims so the wallpaper stays
        // crisp and luminous at rest while keeping white glyphs legible.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.14, 0.78, 1.0],
                colors: [
                  Color(0x52000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x42000000),
                ],
              ),
            ),
          ),
        ),

        // Animated backdrop blur + soft dim that activates only while the
        // frosted unlock sheet is open. Clicking the blurred backdrop outside
        // the card returns cleanly to the clock face.
        AnimatedBuilder(
          animation: _sheetReveal,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_sheetReveal.value);
            if (t <= 0.001) return const SizedBox.shrink();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.sheetVisible ? widget.onCancel : null,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 18.0 * t,
                  sigmaY: 18.0 * t,
                  tileMode: TileMode.clamp,
                ),
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.22 * t),
                ),
              ),
            );
          },
        ),

        // Idle lock face: centered stacked clock + date + optional media pill
        // + bottom unlock cue. Smoothly recedes when the unlock sheet opens.
        AnimatedBuilder(
          animation: _sheetReveal,
          builder: (context, child) {
            final t = Curves.easeOutCubic.transform(_sheetReveal.value);
            final opacity = (1.0 - t * 1.35).clamp(0.0, 1.0);
            if (opacity <= 0.001) return const SizedBox.shrink();
            final scale = 1.0 - 0.05 * t;
            return IgnorePointer(
              ignoring: widget.sheetVisible,
              child: Opacity(
                opacity: opacity,
                child: Transform.scale(scale: scale, child: child),
              ),
            );
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              _GooglebookLockClockFace(
                now: now,
                twentyFourHour: twentyFourHour,
                scheme: scheme,
                clockScale: widget.clockScale,
                media: media,
              ),
              if (widget.authenticationEnabled)
                const _LockPluginWidgets(phone: false),
              if (widget.authenticationEnabled)
                _GooglebookUnlockCue(onTap: widget.onShowAuthentication),
            ],
          ),
        ),

        // Centered Googlebook OS frosted unlock card.
        if (widget.authenticationEnabled)
          AnimatedBuilder(
            animation: _sheetReveal,
            builder: (context, child) {
              final t = Curves.easeOutCubic.transform(_sheetReveal.value);
              if (!widget.sheetVisible && t <= 0.001) {
                return const SizedBox.shrink();
              }
              return IgnorePointer(
                ignoring: !widget.sheetVisible,
                child: Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: 0.94 + 0.06 * t,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1.0 - t)),
                      child: child,
                    ),
                  ),
                ),
              );
            },
            child: _GooglebookUnlockSheet(
              profile: _profile,
              scheme: scheme,
              state: widget.authentication,
              controller: widget.controller,
              focusNode: widget.focusNode,
              onSubmit: widget.onSubmit,
              onBegin: widget.onBegin,
              onCancel: widget.onCancel,
              onSwitchCredential: widget.onSwitchCredential,
              usingPin: widget.usingPin,
            ),
          ),

        // Top status bar: sits above everything so time, Sign out, Wi-Fi,
        // and battery remain accessible in both idle and unlock states.
        _GooglebookLockTopBar(
          now: now,
          twentyFourHour: twentyFourHour,
          scheme: scheme,
          showSignOut: widget.authenticationEnabled,
          showStatusIcons: widget.showSystemStatus,
        ),

        if (widget.authenticationEnabled)
          _LockFingerprintFeedback(
            visible: widget.authentication.fingerprintRejected,
          ),
      ],
    );
  }
}

/// Feather-light Googlebook OS lock top bar:
/// - Left: `10:04  Wed, Oct 14`
/// - Right: tonal `Sign out` pill + Wi-Fi signal glyph + battery fuel capsule.
class _GooglebookLockTopBar extends ConsumerWidget {
  const _GooglebookLockTopBar({
    required this.now,
    required this.twentyFourHour,
    required this.scheme,
    required this.showSignOut,
    required this.showStatusIcons,
  });

  final DateTime now;
  final bool twentyFourHour;
  final ColorScheme scheme;
  final bool showSignOut;
  final bool showStatusIcons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final wifi = ref.watch(
      networkConnectivityProvider.select(
        (state) => state.snapshot.connectedNetwork,
      ),
    );
    final battery = ref.watch(batteryProvider);
    final time = _formatLockBarTime(now, twentyFourHour: twentyFourHour);
    final date = _formatLockShortDate(now);

    return Positioned(
      top: topPadding + 6,
      left: 16,
      right: 16,
      height: 34,
      child: Row(
        children: [
          // Top-left time + short date (mirrors DateTimePill).
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time,
                style: _lockTextStyle(
                  fontSize: 13.0,
                  height: 1.1,
                  letterSpacing: -0.1,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  shadows: _kLockScrimShadows,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontVariations: const [FontVariation('wght', 580)],
                ),
              ),
              const SizedBox(width: 7),
              Text(
                date,
                style: _lockTextStyle(
                  fontSize: 13.0,
                  height: 1.1,
                  letterSpacing: 0.05,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.92),
                  shadows: _kLockScrimShadows,
                  fontVariations: const [FontVariation('wght', 500)],
                ),
              ),
            ],
          ),
          const Spacer(),
          if (showSignOut) ...[
            _SignOutPillButton(scheme: scheme),
            if (showStatusIcons) const SizedBox(width: 12),
          ],
          if (showStatusIcons) ...[
            _LockWifiGlyph(
              connected: wifi != null,
              strength: wifi?.strength ?? 0,
            ),
            if (battery.capacity != null) ...[
              const SizedBox(width: 8),
              _LockBatteryCapsule(
                capacity: battery.capacity!,
                charging: battery.charging,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Primary-tinted `Sign out` pill button in the top-right bar.
/// First click arms an inline confirmation pill (auto-cancels after 5 s) so a
/// stray click never ends the session unexpectedly.
class _SignOutPillButton extends ConsumerStatefulWidget {
  const _SignOutPillButton({required this.scheme});

  final ColorScheme scheme;

  @override
  ConsumerState<_SignOutPillButton> createState() => _SignOutPillButtonState();
}

class _SignOutPillButtonState extends ConsumerState<_SignOutPillButton> {
  bool _hovered = false;
  bool _confirming = false;
  bool _signingOut = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _armConfirm() {
    _resetTimer?.cancel();
    setState(() => _confirming = true);
    _resetTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _confirming = false);
    });
  }

  void _cancelConfirm() {
    _resetTimer?.cancel();
    setState(() => _confirming = false);
  }

  void _executeSignOut() {
    _resetTimer?.cancel();
    setState(() {
      _confirming = false;
      _signingOut = true;
    });
    final accepted = ref.read(denialBridgeProvider).requestLogout();
    if (!accepted && mounted) {
      setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = widget.scheme;
    final dark = scheme.brightness == Brightness.dark;
    final basePill = dark
        ? Color.lerp(scheme.primaryContainer, scheme.primary, 0.28)!
        : scheme.primary;
    final pillFill = _confirming
        ? scheme.error
        : basePill.withValues(alpha: _hovered ? 0.98 : 0.90);
    final pillInk = _confirming
        ? scheme.onError
        : (basePill.computeLuminance() > 0.45
              ? scheme.onPrimary
              : Colors.white);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _signingOut
                ? null
                : (_confirming ? _executeSignOut : _armConfirm),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: pillFill,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: _hovered ? 0.28 : 0.16),
                  width: 0.75,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x36000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_signingOut)
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: pillInk,
                      ),
                    )
                  else
                    Icon(Symbols.logout, size: 14, color: pillInk),
                  const SizedBox(width: 5.5),
                  Text(
                    _signingOut
                        ? 'Signing out…'
                        : _confirming
                        ? 'Confirm sign out'
                        : 'Sign out',
                    style: _lockTextStyle(
                      fontSize: 12.0,
                      height: 1.0,
                      fontWeight: FontWeight.w600,
                      color: pillInk,
                      fontVariations: const [FontVariation('wght', 600)],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_confirming && !_signingOut) ...[
          const SizedBox(width: 5),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _cancelConfirm,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                    width: 0.75,
                  ),
                ),
                child: const Icon(
                  Symbols.close,
                  size: 13.5,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LockWifiGlyph extends StatelessWidget {
  const _LockWifiGlyph({required this.connected, required this.strength});

  final bool connected;
  final int strength;

  @override
  Widget build(BuildContext context) {
    final glyphColor = Colors.white.withValues(alpha: connected ? 0.96 : 0.62);
    if (!connected) {
      return Icon(
        Symbols.wifiOff,
        size: 15.0,
        color: glyphColor,
        shadows: _kLockScrimShadows,
      );
    }
    final bars = (strength.clamp(0, 100) / 25).ceil();
    final icon = switch (bars) {
      >= 4 => Symbols.signalWifi4Bar,
      3 => Symbols.networkWifi3Bar,
      2 => Symbols.networkWifi2Bar,
      1 => Symbols.networkWifi1Bar,
      _ => Symbols.signalWifi0Bar,
    };
    return Icon(
      icon,
      size: 16.5,
      color: glyphColor,
      shadows: _kLockScrimShadows,
    );
  }
}

/// Compact Googlebook / M3E horizontal battery capsule matching the desktop
/// top bar (`StatusPill`).
class _LockBatteryCapsule extends StatelessWidget {
  const _LockBatteryCapsule({required this.capacity, required this.charging});

  final int capacity;
  final bool charging;

  static const Color _chargingFill = Color(0xFF34DE62);
  static const Color _chargingInk = Color(0xFF052E16);
  static const Color _chargingTrack = Color(0xBD0A2A14);
  static const Color _chargingTrackInk = Color(0xFFD2F8DC);
  static const Color _lowFill = Color(0xFFD93025);
  static const Color _normalFill = Color(0xF5FFFFFF);
  static const Color _normalInk = Color(0xFF10151A);
  static const Color _normalTrack = Color(0x6E0F141A);

  @override
  Widget build(BuildContext context) {
    final pct = capacity.clamp(0, 100);
    final low = pct < 15 && !charging;
    final fraction = pct / 100.0;
    const height = 16.5;
    final radius = BorderRadius.circular(5.5);
    final textStyle = _lockTextStyle(
      fontSize: 10.5,
      height: 1.0,
      letterSpacing: -0.25,
      fontWeight: FontWeight.w800,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontVariations: const [FontVariation('wght', 760)],
    );

    final Color trackColor;
    final Color fillColor;
    final Color trackInk;
    final Color fillInk;
    final Border? rim;

    if (charging) {
      trackColor = _chargingTrack;
      fillColor = _chargingFill;
      trackInk = _chargingTrackInk;
      fillInk = _chargingInk;
      rim = pct < 100
          ? Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.5)
          : null;
    } else if (low) {
      trackColor = _lowFill;
      fillColor = _lowFill;
      trackInk = Colors.white;
      fillInk = Colors.white;
      rim = Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.6);
    } else {
      trackColor = _normalTrack;
      fillColor = _normalFill;
      trackInk = Colors.white;
      fillInk = _normalInk;
      rim = Border.all(
        color: Colors.white.withValues(alpha: 0.72),
        width: 0.75,
      );
    }

    Widget labelWith(Color color) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: Center(
        widthFactor: 1.0,
        child: Text('$pct', style: textStyle.copyWith(color: color)),
      ),
    );

    final capsule = DecoratedBox(
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x38000000),
            blurRadius: 3.0,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              labelWith(trackInk),
              Positioned.fill(
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: low ? 1.0 : fraction,
                    child: ColoredBox(
                      color: fillColor,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: low ? 1.0 : fraction,
                  child: labelWith(fillInk),
                ),
              ),
              if (rim != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: rim,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        capsule,
        if (charging) ...[
          const SizedBox(width: 1.5),
          const Icon(
            Symbols.boltFilled,
            size: 13.5,
            color: Colors.white,
            shadows: _kLockScrimShadows,
          ),
        ] else ...[
          const SizedBox(width: 1.5),
          Container(
            width: 2.0,
            height: 6.0,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(1.5),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Centered Googlebook OS two-line stacked clock (`10 / 04`) + date underneath.
class _GooglebookLockClockFace extends StatelessWidget {
  const _GooglebookLockClockFace({
    required this.now,
    required this.twentyFourHour,
    required this.scheme,
    required this.clockScale,
    this.media,
  });

  final DateTime now;
  final bool twentyFourHour;
  final ColorScheme scheme;
  final double clockScale;
  final MprisPlaybackState? media;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final baseDigitSize = (size.height * 0.145).clamp(84.0, 148.0);
    final scale = clockScale.clamp(0.75, 1.35);
    final (hours, minutes) = _formatStackedClockParts(
      now,
      twentyFourHour: twentyFourHour,
    );
    final date = _formatLockShortDate(now);
    final digitColor = Color.lerp(Colors.white, scheme.primaryFixed, 0.68)!;

    final digitStyle = _lockTextStyle(
      fontSize: baseDigitSize,
      height: 0.88,
      letterSpacing: -3.2,
      fontWeight: FontWeight.w400,
      color: digitColor,
      shadows: _kLockClockShadows,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontVariations: const [
        FontVariation('wght', 430),
        FontVariation('ROND', 80),
      ],
    );

    final hasMedia =
        media != null &&
        media!.available &&
        media!.title.trim().isNotEmpty &&
        (media!.status == MprisPlaybackStatus.playing ||
            media!.status == MprisPlaybackStatus.paused);

    return Align(
      alignment: const Alignment(0, -0.04),
      child: Transform.scale(
        scale: scale,
        child: RepaintBoundary(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(hours, style: digitStyle, textAlign: TextAlign.center),
              Text(minutes, style: digitStyle, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(
                date,
                style: _lockTextStyle(
                  fontSize: 15.5,
                  height: 1.2,
                  letterSpacing: 0.1,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.96),
                  shadows: _kLockScrimShadows,
                  fontVariations: const [FontVariation('wght', 520)],
                ),
              ),
              if (hasMedia) ...[
                const SizedBox(height: 18),
                _GooglebookLockMediaPill(media: media!, scheme: scheme),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GooglebookLockMediaPill extends StatelessWidget {
  const _GooglebookLockMediaPill({required this.media, required this.scheme});

  final MprisPlaybackState media;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final title = media.title.trim();
    final artist = media.artists
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .join(', ');
    final label = artist.isNotEmpty ? '$title · $artist' : title;
    final playing = media.status == MprisPlaybackStatus.playing;

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 16,
          sigmaY: 16,
          tileMode: TileMode.clamp,
        ),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 0.75,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                playing ? Symbols.graphicEq : Symbols.musicNote,
                size: 15,
                color: scheme.primaryFixed,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _lockTextStyle(
                    fontSize: 12.5,
                    height: 1.15,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.94),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom-center lock glyph and `Press any key to unlock` hint.
class _GooglebookUnlockCue extends StatefulWidget {
  const _GooglebookUnlockCue({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_GooglebookUnlockCue> createState() => _GooglebookUnlockCueState();
}

class _GooglebookUnlockCueState extends State<_GooglebookUnlockCue> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 40,
      child: Center(
        child: Semantics(
          button: true,
          label: 'Press any key to unlock',
          onTap: widget.onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: AnimatedScale(
                scale: _hovered ? 1.04 : 1.0,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Symbols.lock,
                        size: 22,
                        color: Colors.white,
                        shadows: _kLockScrimShadows,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Press any key to unlock',
                        style: _lockTextStyle(
                          fontSize: 13.0,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(
                            alpha: _hovered ? 1.0 : 0.92,
                          ),
                          shadows: _kLockScrimShadows,
                          fontVariations: const [FontVariation('wght', 520)],
                        ),
                      ),
                    ],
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

/// Centered Googlebook OS translucent frosted unlock sheet.
class _GooglebookUnlockSheet extends ConsumerStatefulWidget {
  const _GooglebookUnlockSheet({
    required this.profile,
    required this.scheme,
    required this.state,
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.onBegin,
    required this.onCancel,
    required this.onSwitchCredential,
    required this.usingPin,
  });

  final _LockUserProfile profile;
  final ColorScheme scheme;
  final AuthenticationState state;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;
  final VoidCallback onBegin;
  final VoidCallback onCancel;
  final VoidCallback? onSwitchCredential;
  final bool usingPin;

  @override
  ConsumerState<_GooglebookUnlockSheet> createState() =>
      _GooglebookUnlockSheetState();
}

class _GooglebookUnlockSheetState extends ConsumerState<_GooglebookUnlockSheet>
    with SingleTickerProviderStateMixin {
  bool _obscureText = true;
  bool _powerMenuOpen = false;
  SessionPowerAction? _pendingPowerConfirm;
  late final AnimationController _shakeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChanged);
    widget.controller.addListener(_onTextChanged);
    if (widget.state.available &&
        widget.state.busy &&
        (widget.state.prompt?.requiresResponse ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.focusNode.hasFocus) {
          widget.focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant _GooglebookUnlockSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChanged);
      widget.focusNode.addListener(_onFocusChanged);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    final becameError =
        (widget.state.resultIsError && !oldWidget.state.resultIsError) ||
        (widget.state.resultMessage != null &&
            widget.state.resultIsError &&
            widget.state.resultMessage != oldWidget.state.resultMessage);
    if (becameError && !(MediaQuery.disableAnimationsOf(context))) {
      _shakeController.forward(from: 0.0);
    }
    if (widget.usingPin != oldWidget.usingPin) {
      _obscureText = true;
    }
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChanged);
    widget.controller.removeListener(_onTextChanged);
    _shakeController.dispose();
    super.dispose();
  }

  double _shakeOffset(double t) {
    if (t <= 0.0 || t >= 1.0) return 0.0;
    return math.sin(t * math.pi * 5.0) * (1.0 - t) * 11.0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = widget.scheme;
    final dark = scheme.brightness == Brightness.dark;
    final state = widget.state;
    final prompt = state.prompt;
    final pin = prompt?.isPin ?? widget.usingPin;
    final error =
        state.resultIsError || prompt?.style == AuthenticationPromptStyle.error;
    final canRespond =
        state.available && state.busy && (prompt?.requiresResponse ?? false);
    final canBegin =
        state.available && state.locked && !state.busy && !state.rateLimited;
    final cooldownSeconds = (state.cooldown.inMilliseconds / 1000).ceil().clamp(
      1,
      30,
    );
    final statusText =
        state.resultMessage ??
        state.statusMessage ??
        (!state.available ? l10n.lockAuthenticationUnavailable : null);
    final capsLockOn =
        !pin &&
        HardwareKeyboard.instance.lockModesEnabled.contains(
          KeyboardLockMode.capsLock,
        );

    final size = MediaQuery.sizeOf(context);
    final cardWidth = math.min(600.0, math.max(340.0, size.width - 56.0));
    final cardFill = dark
        ? scheme.surfaceContainerHigh.withValues(alpha: 0.78)
        : scheme.surfaceContainerLowest.withValues(alpha: 0.84);
    final cardBorder = dark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.62);
    final pillSurface = dark
        ? scheme.surfaceContainerHighest.withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.92);
    final inputSurface = dark
        ? scheme.surfaceContainerLowest.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.94);

    final powerState = ref.watch(sessionPowerProvider);
    final canSuspend = powerState
        .availabilityFor(SessionPowerAction.suspend)
        .enabled;
    final canReboot = powerState
        .availabilityFor(SessionPowerAction.reboot)
        .enabled;
    final canPowerOff = powerState
        .availabilityFor(SessionPowerAction.powerOff)
        .enabled;

    final maxHeight = math.max(320.0, size.height * 0.82);

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(24, 52, 24, 24),
      child: Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_powerMenuOpen || _pendingPowerConfirm != null) {
              setState(() {
                _powerMenuOpen = false;
                _pendingPowerConfirm = null;
              });
            }
            if (canRespond) {
              widget.focusNode.requestFocus();
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 30,
                sigmaY: 30,
                tileMode: TileMode.clamp,
              ),
              child: Container(
                key: const ValueKey<String>(
                  'desktop-lock-authentication-panel',
                ),
                width: cardWidth,
                constraints: BoxConstraints(
                  minHeight: math.min(376.0, maxHeight),
                  maxHeight: maxHeight,
                ),
                decoration: BoxDecoration(
                  color: cardFill,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: cardBorder, width: 1.0),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x42000000),
                      blurRadius: 48,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                child: FocusTraversalGroup(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 36, 28, 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Circular user avatar.
                          _UserAvatarDisc(
                            profile: widget.profile,
                            scheme: scheme,
                            size: 96,
                          ),
                          const SizedBox(height: 14),

                          // Rounded name pill directly below avatar.
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: pillSurface,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x14000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              widget.profile.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _lockTextStyle(
                                fontSize: 14.5,
                                height: 1.15,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                                fontVariations: const [
                                  FontVariation('wght', 580),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Pill password / PIN input with shake on error.
                          AnimatedBuilder(
                            animation: _shakeController,
                            builder: (context, child) => Transform.translate(
                              offset: Offset(
                                _shakeOffset(_shakeController.value),
                                0,
                              ),
                              child: child,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Semantics(
                                label: pin
                                    ? l10n.lockPinObscured
                                    : (prompt?.obscure ?? true)
                                    ? l10n.lockPasswordObscured
                                    : l10n.lockAuthenticationResponse,
                                textField: true,
                                obscured:
                                    (prompt?.obscure ?? true) && _obscureText,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  height: 48,
                                  padding: const EdgeInsets.only(
                                    left: 18,
                                    right: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: inputSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: error
                                          ? scheme.error
                                          : widget.focusNode.hasFocus
                                          ? scheme.primary
                                          : scheme.outlineVariant.withValues(
                                              alpha: 0.65,
                                            ),
                                      width: widget.focusNode.hasFocus || error
                                          ? 1.75
                                          : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: canRespond
                                            ? Stack(
                                                alignment: Alignment.centerLeft,
                                                children: [
                                                  if (widget
                                                      .controller
                                                      .text
                                                      .isEmpty)
                                                    IgnorePointer(
                                                      child: Text(
                                                        pin
                                                            ? l10n.lockEnterPin
                                                            : (prompt?.message
                                                                      .trim()
                                                                      .isNotEmpty ??
                                                                  false)
                                                            ? prompt!.message
                                                                  .trim()
                                                            : 'Enter password',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: _lockTextStyle(
                                                          fontSize: 14.5,
                                                          fontWeight:
                                                              FontWeight.w400,
                                                          color: scheme
                                                              .onSurfaceVariant
                                                              .withValues(
                                                                alpha: 0.72,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                  KeyboardOnTap(
                                                    focusNode: widget.focusNode,
                                                    child: EditableText(
                                                      controller:
                                                          widget.controller,
                                                      focusNode:
                                                          widget.focusNode,
                                                      style: _lockTextStyle(
                                                        fontSize: 15.5,
                                                        letterSpacing: pin
                                                            ? 5.0
                                                            : ((prompt?.obscure ??
                                                                      true) &&
                                                                  _obscureText)
                                                            ? 2.2
                                                            : 0.0,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: scheme.onSurface,
                                                      ),
                                                      cursorColor:
                                                          scheme.primary,
                                                      backgroundCursorColor:
                                                          scheme
                                                              .onSurfaceVariant,
                                                      selectionColor: scheme
                                                          .primary
                                                          .withValues(
                                                            alpha: 0.25,
                                                          ),
                                                      obscureText:
                                                          (prompt?.obscure ??
                                                              true) &&
                                                          _obscureText,
                                                      obscuringCharacter: '•',
                                                      autocorrect: false,
                                                      enableSuggestions: false,
                                                      enableInteractiveSelection:
                                                          false,
                                                      keyboardType: pin
                                                          ? TextInputType.number
                                                          : TextInputType
                                                                .visiblePassword,
                                                      textInputAction:
                                                          TextInputAction.done,
                                                      inputFormatters:
                                                          _responseFormatters(
                                                            pin: pin,
                                                            pinLength:
                                                                state.pinLength,
                                                          ),
                                                      onChanged: pin
                                                          ? (text) {
                                                              if (text.length ==
                                                                  state
                                                                      .pinLength) {
                                                                widget
                                                                    .onSubmit();
                                                              }
                                                            }
                                                          : null,
                                                      onSubmitted: (_) =>
                                                          widget.onSubmit(),
                                                    ),
                                                  ),
                                                ],
                                              )
                                            : Text(
                                                state.rateLimited
                                                    ? l10n.lockRetryInSeconds(
                                                        cooldownSeconds,
                                                      )
                                                    : state.busy
                                                    ? l10n.lockWaitingForAuthentication
                                                    : canBegin
                                                    ? 'Press Enter to try again'
                                                    : l10n.lockAuthenticationUnavailable,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: _lockTextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w400,
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                              ),
                                      ),
                                      if (canRespond &&
                                          !pin &&
                                          (prompt?.obscure ?? false))
                                        MouseRegion(
                                          cursor: SystemMouseCursors.click,
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () => setState(
                                              () =>
                                                  _obscureText = !_obscureText,
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                  ),
                                              child: Icon(
                                                _obscureText
                                                    ? Symbols.visibility
                                                    : Symbols.visibilityOff,
                                                size: 18,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(width: 4),
                                      _UnlockSubmitCircle(
                                        scheme: scheme,
                                        loading: state.busy && !canRespond,
                                        enabled: canRespond || canBegin,
                                        onPressed: canRespond
                                            ? widget.onSubmit
                                            : widget.onBegin,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Feedback / Caps Lock / Credential switcher slot.
                          const SizedBox(height: 12),
                          if (statusText != null && statusText.isNotEmpty)
                            Semantics(
                              liveRegion: true,
                              label: statusText,
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 340,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: error
                                      ? scheme.errorContainer.withValues(
                                          alpha: 0.9,
                                        )
                                      : scheme.secondaryContainer.withValues(
                                          alpha: 0.72,
                                        ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  statusText,
                                  textAlign: TextAlign.center,
                                  style: _lockTextStyle(
                                    fontSize: 12.5,
                                    height: 1.25,
                                    fontWeight: FontWeight.w500,
                                    color: error
                                        ? scheme.onErrorContainer
                                        : scheme.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            )
                          else if (capsLockOn)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Symbols.keyboardCapslock,
                                  size: 15,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Caps Lock is on',
                                  style: _lockTextStyle(
                                    fontSize: 12.0,
                                    fontWeight: FontWeight.w500,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            )
                          else if (state.fingerprintAvailable)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Symbols.fingerprint,
                                  size: 17,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Or touch fingerprint sensor',
                                  style: _lockTextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            )
                          else
                            const SizedBox(height: 20),

                          if (widget.onSwitchCredential case final onSwitch?)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: _SheetActionPill(
                                label: widget.usingPin
                                    ? l10n.lockUsePassword
                                    : l10n.lockUsePin,
                                scheme: scheme,
                                fill: Colors.transparent,
                                foreground: scheme.primary,
                                onPressed: onSwitch,
                              ),
                            ),

                          const SizedBox(height: 24),

                          // Bottom-right utility pill cluster (mirrors the
                          // Googlebook OS sheet footer layout).
                          Align(
                            alignment: Alignment.centerRight,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (_pendingPowerConfirm != null) ...[
                                  _SheetActionPill(
                                    icon:
                                        _pendingPowerConfirm ==
                                            SessionPowerAction.reboot
                                        ? Symbols.restartAlt
                                        : Symbols.powerSettingsNew,
                                    label:
                                        _pendingPowerConfirm ==
                                            SessionPowerAction.reboot
                                        ? 'Confirm restart'
                                        : 'Confirm shut down',
                                    scheme: scheme,
                                    fill: scheme.error,
                                    foreground: scheme.onError,
                                    onPressed: () {
                                      final action = _pendingPowerConfirm!;
                                      setState(() {
                                        _pendingPowerConfirm = null;
                                        _powerMenuOpen = false;
                                      });
                                      unawaited(() async {
                                        final ctl = ref.read(
                                          sessionPowerProvider.notifier,
                                        );
                                        await ctl.request(action);
                                        await ctl.confirm();
                                      }());
                                    },
                                  ),
                                  _SheetActionPill(
                                    label: l10n.commonCancel,
                                    scheme: scheme,
                                    fill: pillSurface,
                                    foreground: scheme.onSurface,
                                    onPressed: () => setState(
                                      () => _pendingPowerConfirm = null,
                                    ),
                                  ),
                                ] else if (_powerMenuOpen) ...[
                                  if (canReboot)
                                    _SheetActionPill(
                                      icon: Symbols.restartAlt,
                                      label: 'Restart',
                                      scheme: scheme,
                                      fill: pillSurface,
                                      foreground: scheme.onSurface,
                                      onPressed: () => setState(
                                        () => _pendingPowerConfirm =
                                            SessionPowerAction.reboot,
                                      ),
                                    ),
                                  if (canPowerOff)
                                    _SheetActionPill(
                                      icon: Symbols.powerSettingsNew,
                                      label: 'Shut down',
                                      scheme: scheme,
                                      fill: pillSurface,
                                      foreground: scheme.onSurface,
                                      onPressed: () => setState(
                                        () => _pendingPowerConfirm =
                                            SessionPowerAction.powerOff,
                                      ),
                                    ),
                                  _SheetActionPill(
                                    icon: Symbols.close,
                                    scheme: scheme,
                                    fill: pillSurface,
                                    foreground: scheme.onSurface,
                                    onPressed: () =>
                                        setState(() => _powerMenuOpen = false),
                                  ),
                                ] else ...[
                                  if (canSuspend)
                                    _SheetActionPill(
                                      icon: Symbols.bedtime,
                                      label: 'Sleep',
                                      scheme: scheme,
                                      fill: pillSurface,
                                      foreground: scheme.onSurface,
                                      onPressed: () => unawaited(
                                        ref
                                            .read(sessionPowerProvider.notifier)
                                            .request(
                                              SessionPowerAction.suspend,
                                            ),
                                      ),
                                    ),
                                  if (canReboot || canPowerOff)
                                    _SheetActionPill(
                                      icon: Symbols.powerSettingsNew,
                                      label: 'Power',
                                      scheme: scheme,
                                      fill: pillSurface,
                                      foreground: scheme.onSurface,
                                      onPressed: () =>
                                          setState(() => _powerMenuOpen = true),
                                    ),
                                  _SheetActionPill(
                                    label: l10n.commonCancel,
                                    scheme: scheme,
                                    fill: pillSurface,
                                    foreground: scheme.onSurface,
                                    onPressed: widget.onCancel,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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

class _UserAvatarDisc extends StatelessWidget {
  const _UserAvatarDisc({
    required this.profile,
    required this.scheme,
    required this.size,
  });

  final _LockUserProfile profile;
  final ColorScheme scheme;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatarPath = profile.avatarPath;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: scheme.primaryContainer,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.45),
          width: 2.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarPath != null
          ? Image.file(
              File(avatarPath),
              fit: BoxFit.cover,
              width: size,
              height: size,
              errorBuilder: (_, _, _) => _fallback(),
            )
          : _fallback(),
    );
  }

  Widget _fallback() {
    return Center(
      child: Text(
        profile.initial,
        style: _lockTextStyle(
          fontSize: size * 0.42,
          height: 1.0,
          fontWeight: FontWeight.w600,
          color: scheme.onPrimaryContainer,
          fontVariations: const [FontVariation('wght', 600)],
        ),
      ),
    );
  }
}

class _UnlockSubmitCircle extends StatefulWidget {
  const _UnlockSubmitCircle({
    required this.scheme,
    required this.loading,
    required this.enabled,
    required this.onPressed,
  });

  final ColorScheme scheme;
  final bool loading;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_UnlockSubmitCircle> createState() => _UnlockSubmitCircleState();
}

class _UnlockSubmitCircleState extends State<_UnlockSubmitCircle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = widget.scheme;
    final active = widget.enabled && !widget.loading;
    return MouseRegion(
      cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active ? widget.onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? scheme.primary.withValues(alpha: _hovered ? 0.92 : 1.0)
                : scheme.surfaceContainerHighest,
          ),
          child: Center(
            child: widget.loading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.0,
                      color: scheme.primary,
                    ),
                  )
                : Icon(
                    Symbols.arrowForward,
                    size: 18,
                    color: active
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SheetActionPill extends StatefulWidget {
  const _SheetActionPill({
    this.icon,
    this.label,
    required this.scheme,
    required this.fill,
    required this.foreground,
    required this.onPressed,
  });

  final IconData? icon;
  final String? label;
  final ColorScheme scheme;
  final Color fill;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  State<_SheetActionPill> createState() => _SheetActionPillState();
}

class _SheetActionPillState extends State<_SheetActionPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final iconOnly = widget.label == null;
    final bg = _hovered
        ? Color.alphaBlend(
            widget.foreground.withValues(alpha: 0.08),
            widget.fill,
          )
        : widget.fill;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 36,
          constraints: BoxConstraints(minWidth: iconOnly ? 36 : 0),
          padding: EdgeInsets.symmetric(horizontal: iconOnly ? 0 : 15),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            boxShadow: widget.fill.a > 0.1
                ? const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null)
                Icon(widget.icon, size: 16.5, color: widget.foreground),
              if (widget.icon != null && widget.label != null)
                const SizedBox(width: 6),
              if (widget.label != null)
                Text(
                  widget.label!,
                  style: _lockTextStyle(
                    fontSize: 13.0,
                    height: 1.0,
                    fontWeight: FontWeight.w500,
                    color: widget.foreground,
                    fontVariations: const [FontVariation('wght', 520)],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
