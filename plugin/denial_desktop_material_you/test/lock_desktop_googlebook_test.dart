import 'package:denial_desktop_material_you/src/state/phone_desk.dart';
import 'package:denial_desktop_material_you/src/state/reference_shell_profile.dart';
import 'package:denial_desktop_material_you/src/widgets/lock/lock_screen_layer.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/platform.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart'
    show mediaPlaybackProvider;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthController extends AuthenticationController {
  _FakeAuthController(this._initial);

  final AuthenticationState _initial;
  final List<String> responses = <String>[];
  int beginCount = 0;
  int cancelCount = 0;

  @override
  AuthenticationState build() => _initial;

  @override
  void begin({bool password = false}) {
    beginCount++;
    state = state.copyWith(
      busy: true,
      attemptId: state.attemptId + 1,
      prompt: AuthenticationPrompt(
        attemptId: state.attemptId + 1,
        sequence: (state.prompt?.sequence ?? 0) + 1,
        style: AuthenticationPromptStyle.echoOff,
        message: 'Password',
      ),
    );
  }

  @override
  void respond(String response) {
    responses.add(response);
  }

  @override
  void cancel() {
    cancelCount++;
    state = state.copyWith(busy: false, clearPrompt: true);
  }

  @override
  void offerFingerprint(bool offered) {}
}

Widget _buildLockHost({
  required _FakeAuthController auth,
  Size size = const Size(1280, 720),
}) {
  return ProviderScope(
    overrides: [
      effectiveShellPresentationProvider.overrideWithValue(
        ReferenceShellProfile.desktop,
      ),
      authenticationProvider.overrideWith(() => auth),
      clockProvider.overrideWith(
        (ref) => Stream<DateTime>.value(DateTime(2026, 12, 23, 17, 10)),
      ),
      mediaPlaybackProvider.overrideWith(
        (ref) => const Stream<MprisPlaybackState>.empty(),
      ),
    ],
    child: MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: true),
      child: DenialLocalizationScope(
        child: const ShellTheme(
          data: ShellThemeData(),
          child: LockScreenLayer(
            unlockProgress: kAlwaysDismissedAnimation,
            animateDesktopEntrance: false,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'desktop lock screen opens unlock sheet on tap without ParentData cast error',
    (tester) async {
      final auth = _FakeAuthController(
        const AuthenticationState(
          synchronized: true,
          locked: true,
          available: true,
          busy: false,
          attemptId: 0,
          cooldown: Duration.zero,
          statusMessage: null,
          prompt: null,
          resultMessage: null,
          resultIsError: false,
        ),
      );

      await tester.pumpWidget(_buildLockHost(auth: auth));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Press any key to unlock'), findsOneWidget);

      await tester.tap(find.text('Press any key to unlock'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(auth.beginCount, 1);
      expect(
        find.byKey(const ValueKey<String>('desktop-lock-authentication-panel')),
        findsOneWidget,
      );
      expect(find.byType(EditableText), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'secret');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(auth.responses, <String>['secret']);
    },
  );

  testWidgets(
    'desktop lock screen mounts unlock sheet immediately when busy on wake',
    (tester) async {
      final auth = _FakeAuthController(
        const AuthenticationState(
          synchronized: true,
          locked: true,
          available: true,
          busy: true,
          attemptId: 1,
          cooldown: Duration.zero,
          statusMessage: null,
          prompt: AuthenticationPrompt(
            attemptId: 1,
            sequence: 1,
            style: AuthenticationPromptStyle.echoOff,
            message: 'Password',
          ),
          resultMessage: null,
          resultIsError: false,
        ),
      );

      await tester.pumpWidget(_buildLockHost(auth: auth));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('desktop-lock-authentication-panel')),
        findsOneWidget,
      );
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);

      // Escape cancels the active authentication attempt.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(auth.cancelCount, 1);
    },
  );

  testWidgets('desktop lock screen handles short viewports without overflow', (
    tester,
  ) async {
    final auth = _FakeAuthController(
      const AuthenticationState(
        synchronized: true,
        locked: true,
        available: true,
        busy: true,
        attemptId: 1,
        cooldown: Duration.zero,
        statusMessage: null,
        prompt: AuthenticationPrompt(
          attemptId: 1,
          sequence: 1,
          style: AuthenticationPromptStyle.echoOff,
          message: 'Password',
        ),
        resultMessage: null,
        resultIsError: false,
      ),
    );

    await tester.pumpWidget(
      _buildLockHost(auth: auth, size: const Size(800, 420)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('desktop-lock-authentication-panel')),
      findsOneWidget,
    );
  });
}
