part of 'lock_screen_layer.dart';

List<TextInputFormatter> _responseFormatters({
  required bool pin,
  required int pinLength,
}) => pin
    ? [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(pinLength > 0 ? pinLength : 12),
      ]
    : [LengthLimitingTextInputFormatter(1024)];

/// The lock's password, asked for as its PIN is. A wrong one asks again by
/// itself, and the field stays, so the keyboard does too.
class _MobileLockPasswordStage extends ConsumerStatefulWidget {
  const _MobileLockPasswordStage({
    super.key,
    required this.reveal,
    required this.interactive,
    required this.state,
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.onBegin,
    required this.onCancel,
    required this.onUsePin,
  });

  /// 0 hidden, 1 fully shown; already curved.
  final Animation<double> reveal;

  /// False while it fades out after a dismissal.
  final bool interactive;
  final AuthenticationState state;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;
  final VoidCallback onBegin;
  final VoidCallback onCancel;

  /// Offered when a PIN is set; this stage only ever asks for the password.
  final VoidCallback? onUsePin;

  @override
  ConsumerState<_MobileLockPasswordStage> createState() =>
      _MobileLockPasswordStageState();
}

class _MobileLockPasswordStageState
    extends ConsumerState<_MobileLockPasswordStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = MotionController(
    vsync: this,
    duration: Motion.scaled(_pinShakeDuration),
  );
  late final Animation<Offset> _shakeOffset = _shake.drive(
    const _PinShakeOffset(),
  );

  /// Something was sent for the attempt under way.
  bool _submitted = false;

  /// Why the last one was turned down, until the next is sent.
  String? _failure;

  late final Animation<Offset> _rise = widget.reveal.drive(
    Tween<Offset>(begin: const Offset(0, 28), end: Offset.zero),
  );

  @override
  void didUpdateWidget(covariant _MobileLockPasswordStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.interactive) {
      _submitted = false;
      _failure = null;
      return;
    }
    final state = widget.state;
    if (_submitted && oldWidget.state.busy && !state.busy && state.locked) {
      _submitted = false;
      if (state.resultIsError) {
        _failure = _reasonFor(state);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _rejectPin(
            context: context,
            haptics: ref.read(hapticsServiceProvider),
            shake: _shake,
            settle: () {},
          );
        });
      }
    }
    // Once the wait after too many tries is over, too.
    if (_failure != null &&
        state.locked &&
        state.available &&
        !state.busy &&
        !state.rateLimited) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.interactive) widget.onBegin();
      });
    }
  }

  /// PAM's own text says more only when it is not its stock refusal.
  String _reasonFor(AuthenticationState state) {
    final said = state.resultMessage?.trim() ?? '';
    return said.isEmpty || said == 'Authentication failure'
        ? context.l10n.userVerificationWrongPassword
        : said;
  }

  void _submit() {
    if (widget.controller.text.isEmpty) return;
    if (widget.state.prompt?.requiresResponse ?? false) {
      _submitted = true;
      if (_failure != null) setState(() => _failure = null);
    }
    widget.onSubmit();
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final prompt = state.prompt;
    final error =
        state.resultIsError || prompt?.style == AuthenticationPromptStyle.error;
    final canRespond =
        state.available && state.busy && (prompt?.requiresResponse ?? false);
    // PAM ends its prompts with a colon.
    final asked = (prompt?.message ?? '').trim().replaceFirst(
      RegExp(r'\s*:$'),
      '',
    );
    final cooldownSeconds = (state.cooldown.inMilliseconds / 1000).ceil().clamp(
      1,
      30,
    );
    final (message, messageColor) = state.rateLimited
        ? (
            l10n.lockRetryInSeconds(cooldownSeconds),
            ShellTelemetryColors.warning,
          )
        : !state.available
        ? (
            state.statusMessage ?? l10n.lockAuthenticationUnavailable,
            ShellMediaColors.lightForegroundSecondary,
          )
        : _failure != null
        ? (_failure, ShellTelemetryColors.danger)
        : (
            state.resultMessage ??
                state.statusMessage ??
                (error && asked.isNotEmpty ? asked : null) ??
                (!canRespond && state.busy
                    ? l10n.lockWaitingForAuthentication
                    : null),
            error
                ? ShellTelemetryColors.danger
                : ShellMediaColors.lightForegroundSecondary,
          );
    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(
              painter: _PinStageScrimPainter(
                reveal: widget.reveal,
                color: ShellMediaColors.darkness.withValues(alpha: 0.42),
              ),
            ),
          ),
          _PasswordStageFrame(
            key: const ValueKey<String>('mobile-lock-authentication-panel'),
            reveal: widget.reveal,
            rise: _rise,
            shake: _shakeOffset,
            interactive: widget.interactive,
            title: asked.isEmpty || error ? l10n.setupPassword : asked,
            message: message,
            messageColor: messageColor,
            onCancel: widget.onCancel,
            onUsePin: widget.onUsePin,
            child: canRespond || _submitted || _failure != null
                ? _PasswordField(
                    key: const ValueKey<String>('lock-authentication-field'),
                    controller: widget.controller,
                    focusNode: widget.focusNode,
                    secret: prompt?.obscure ?? true,
                    submitLabel: l10n.lockUnlock,
                    onSubmit: _submit,
                  )
                : Center(
                    child: _MobileLockPrimaryButton(
                      label: state.busy
                          ? l10n.lockAuthenticating
                          : state.rateLimited
                          ? l10n.lockPleaseWait
                          : l10n.lockTryAgain,
                      enabled:
                          state.available &&
                          state.locked &&
                          !state.busy &&
                          !state.rateLimited,
                      onPressed: widget.onBegin,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The password stage's layout, shared by the lock screen and the sheet an
/// app raises: what is asked for, the field and the ways out, over whatever
/// is dimmed behind. It rides above the keyboard.
class _PasswordStageFrame extends StatelessWidget {
  const _PasswordStageFrame({
    super.key,
    required this.reveal,
    required this.rise,
    required this.shake,
    required this.interactive,
    required this.title,
    required this.message,
    required this.messageColor,
    required this.onCancel,
    required this.onUsePin,
    required this.child,
  });

  final Animation<double> reveal;
  final Animation<Offset> rise;

  /// Moves the field alone.
  final Animation<Offset> shake;
  final bool interactive;
  final String title;
  final String? message;
  final Color messageColor;
  final VoidCallback onCancel;
  final VoidCallback? onUsePin;

  /// The field, or what stands in for it.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final message = this.message;
    return CompositedTranslation(
      translation: rise,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      child: IgnorePointer(
        ignoring: !interactive,
        child: KeyboardRide(
          clearance: math.max(MediaQuery.paddingOf(context).bottom, 32),
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: FadeTransition(
              opacity: reveal,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    child: FocusTraversalGroup(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lock_rounded,
                            size: 24,
                            color: ShellMediaColors.lightForegroundSecondary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: ShellText.base.copyWith(
                              color: ShellMediaColors.lightForeground,
                              fontSize: 24,
                              height: 1.2,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          if (message != null && message.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                message,
                                textAlign: TextAlign.center,
                                style: ShellText.base.copyWith(
                                  color: messageColor,
                                  fontSize: 15,
                                  height: 1.3,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          CompositedTranslation(
                            translation: shake,
                            devicePixelRatio: MediaQuery.devicePixelRatioOf(
                              context,
                            ),
                            child: SizedBox(
                              height: _PasswordField.height,
                              child: child,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _PinLink(
                                label: l10n.commonCancel,
                                onPressed: onCancel,
                                color:
                                    ShellMediaColors.lightForegroundSecondary,
                              ),
                              if (onUsePin case final onUsePin?)
                                _PinLink(
                                  label: l10n.lockUsePin,
                                  onPressed: onUsePin,
                                  color:
                                      ShellMediaColors.lightForegroundSecondary,
                                ),
                            ],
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

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.submitLabel,
    required this.onSubmit,
    this.secret = true,
    this.enabled = true,
    this.autofocus = false,
  });

  static const double height = 64;

  final TextEditingController controller;
  final FocusNode focusNode;
  final String submitLabel;
  final VoidCallback onSubmit;
  final bool secret;
  final bool enabled;
  final bool autofocus;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  /// The typed password is readable while the eye is on, and only for this
  /// attempt.
  bool _legible = false;

  void _submit() {
    if (_legible) setState(() => _legible = false);
    widget.onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tones = _PinInk.tonesOf(context);
    final obscure = widget.secret && !_legible;
    return TextFieldTapRegion(
      child: AnimatedBuilder(
        animation: widget.focusNode,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: tones.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(_PasswordField.height / 2),
            border: Border.all(
              width: 2,
              color: widget.focusNode.hasFocus
                  ? tones.primary
                  : tones.surfaceContainerHighest,
            ),
          ),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  label: widget.secret
                      ? l10n.lockPasswordObscured
                      : l10n.lockAuthenticationResponse,
                  textField: true,
                  obscured: obscure,
                  child: KeyboardOnTap(
                    focusNode: widget.focusNode,
                    child: EditableText(
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      autofocus: widget.autofocus,
                      readOnly: !widget.enabled,
                      style: context.shellTheme.text.base.copyWith(
                        color: tones.onSurface,
                        fontSize: 18,
                        letterSpacing: obscure ? 3 : 0,
                      ),
                      cursorColor: tones.primary,
                      backgroundCursorColor: tones.onSurfaceVariant,
                      selectionColor: tones.primary.withValues(alpha: 0.32),
                      obscureText: obscure,
                      obscuringCharacter: '•',
                      autocorrect: false,
                      enableSuggestions: false,
                      enableInteractiveSelection: false,
                      keyboardType: TextInputType.visiblePassword,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [LengthLimitingTextInputFormatter(1024)],
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                ),
              ),
              if (widget.secret)
                _MobileLockFieldButton(
                  icon: _legible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  label: _legible ? 'Hide password' : 'Show password',
                  color: tones.surfaceContainerHighest,
                  ink: tones.onSurfaceVariant,
                  onPressed: () => setState(() => _legible = !_legible),
                ),
              const SizedBox(width: 4),
              _MobileLockFieldButton(
                icon: Icons.arrow_forward_rounded,
                label: widget.submitLabel,
                color: tones.primary,
                ink: tones.onPrimary,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A key of the password field: it squares off under the finger, as the PIN
/// pad's do.
class _MobileLockFieldButton extends StatelessWidget {
  const _MobileLockFieldButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.ink,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color ink;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _PinKeyPress(
    size: 48,
    enabled: true,
    label: label,
    onPressed: onPressed,
    builder: (context, press, shape) => CustomPaint(
      painter: _PinKeyFillPainter(
        press: press,
        shape: shape,
        rest: color,
        pressed: Color.lerp(color, ink, 0.2)!,
      ),
      child: Center(child: Icon(icon, size: 22, color: ink)),
    ),
  );
}

class _MobileLockPrimaryButton extends StatelessWidget {
  const _MobileLockPrimaryButton({
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tones = _PinInk.tonesOf(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: enabled ? tones.primary : tones.surfaceContainerHighest,
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: ShellText.base.copyWith(
                color: enabled ? tones.onPrimary : tones.onSurfaceVariant,
                fontSize: 16,
                height: 1.25,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

BoxDecoration _desktopLockPanelDecoration({
  required ShellThemeData theme,
  required ShellAccentPalette accent,
}) {
  return BoxDecoration(
    color: theme.panelColor(theme.colors.panelBackground),
    borderRadius: BorderRadius.circular(theme.panelRadius),
    border: Border.all(color: accent.outline),
  );
}

/// Independent feedback also appears before the password panel is opened.
class _LockFingerprintFeedback extends StatelessWidget {
  const _LockFingerprintFeedback({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    final colors = context.shellColors;
    return Positioned(
      top: 76,
      left: 24,
      right: 24,
      child: SafeArea(
        bottom: false,
        child: IgnorePointer(
          child: Align(
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              child: visible
                  ? Semantics(
                      key: const ValueKey('fingerprint-rejected'),
                      liveRegion: true,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 420),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: context.shellTheme.borderRadius(16),
                          border: Border.all(
                            color: colors.performanceBad.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.fingerprint_rounded,
                                color: colors.performanceBad,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                context.l10n.lockFingerprintNotRecognized,
                                style: ShellText.base.copyWith(
                                  color: colors.textPrimary,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
