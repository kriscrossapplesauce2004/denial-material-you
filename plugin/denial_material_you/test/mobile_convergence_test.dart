import 'package:denial_material_you/src/mobile/mobile_math.dart';
import 'package:test/test.dart';

void main() {
  group('Trackpad velocity acceleration curve', () {
    test('matches acc = 2.0 + min(3.2, v * 0.12)', () {
      expect(TrackpadMath.accelerationForVelocity(0), closeTo(2.0, 1e-9));
      expect(TrackpadMath.accelerationForVelocity(10), closeTo(3.2, 1e-9));
      expect(TrackpadMath.accelerationForVelocity(20), closeTo(4.4, 1e-9));
      expect(TrackpadMath.accelerationForVelocity(50), closeTo(5.2, 1e-9));
      expect(TrackpadMath.accelerationForVelocity(900), closeTo(5.2, 1e-9));
      expect(TrackpadMath.accelerationForVelocity(-10), closeTo(3.2, 1e-9));
    });

    test('accelerateDelta scales dx/dy by velocity-driven acceleration', () {
      final slow = TrackpadMath.accelerateDelta(
        dx: 0.1,
        dy: 0,
        dtSeconds: 0.01,
      );
      // v = 10 px/s -> acc = 3.2
      expect(slow.acceleration, closeTo(3.2, 1e-9));
      expect(slow.dx, closeTo(0.32, 1e-9));
      expect(slow.dy, closeTo(0.0, 1e-9));
    });
  });

  group('3-finger gesture threshold recognizer', () {
    test('recognizes workspace left/right, overview up, show desktop down', () {
      expect(
        TrackpadMath.recognizeThreeFingerGesture(totalDx: 20, totalDy: 10),
        ThreeFingerGesture.none,
      );
      expect(
        TrackpadMath.recognizeThreeFingerGesture(totalDx: -64, totalDy: 8),
        ThreeFingerGesture.workspaceLeft,
      );
      expect(
        TrackpadMath.recognizeThreeFingerGesture(totalDx: 64, totalDy: -12),
        ThreeFingerGesture.workspaceRight,
      );
      expect(
        TrackpadMath.recognizeThreeFingerGesture(totalDx: 10, totalDy: -70),
        ThreeFingerGesture.overviewUp,
      );
      expect(
        TrackpadMath.recognizeThreeFingerGesture(totalDx: -6, totalDy: 70),
        ThreeFingerGesture.showDesktopDown,
      );
    });
  });

  group(
    '4 deg directional throw clamp & dual-output handoff state machine',
    () {
      test('clamps lean angle strictly to +/- 4 deg', () {
        final rightThrow = RecentsMetrics.computeWindowThrowVector(
          side: ExternalDisplaySide.right,
          requestedLeanDegrees: 18.0,
        );
        expect(rightThrow.vx, greaterThan(0));
        expect(rightThrow.leanDegrees, closeTo(4.0, 1e-9));

        final leftThrow = RecentsMetrics.computeWindowThrowVector(
          side: ExternalDisplaySide.left,
          requestedLeanDegrees: 9.0,
        );
        expect(leftThrow.vx, lessThan(0));
        expect(leftThrow.leanDegrees, closeTo(-4.0, 1e-9));

        final topThrow = RecentsMetrics.computeWindowThrowVector(
          side: ExternalDisplaySide.top,
        );
        expect(topThrow.vx, 0.0);
        expect(topThrow.vy, lessThan(0));
        expect(topThrow.leanDegrees, 0.0);
      });

      test(
        'handles connect -> throw -> trackpad -> pull back -> disconnect',
        () {
          final machine = ConvergenceHandoffMachine();
          final display = MobileViewportGeometry.dualOutput.externalDisplay!;

          expect(machine.state.hasExternalDisplay, isFalse);
          expect(machine.enterTrackpad(), isFalse);
          expect(machine.throwAppToExternal('org.mozilla.firefox'), isNull);

          machine.setActivePhoneApp('org.mozilla.firefox');
          machine.onDisplayConnected(display);
          expect(machine.state.hasExternalDisplay, isTrue);
          expect(machine.state.displaySheetVisible, isTrue);
          expect(machine.state.showMoveActiveAppPill, isTrue);

          final vec = machine.throwAppToExternal('org.mozilla.firefox');
          expect(vec, isNotNull);
          expect(vec!.leanDegrees.abs(), lessThanOrEqualTo(4.0));
          expect(machine.state.externalAppIds, contains('org.mozilla.firefox'));
          expect(machine.state.activePhoneAppId, isNull);
          expect(machine.state.showMoveActiveAppPill, isFalse);

          expect(machine.enterTrackpad(), isTrue);
          expect(machine.state.trackpadActive, isTrue);

          final pulled = machine.pullAppBackToPhone();
          expect(pulled, 'org.mozilla.firefox');
          expect(machine.state.activePhoneAppId, 'org.mozilla.firefox');
          expect(machine.state.externalAppIds, isEmpty);
          expect(machine.state.trackpadActive, isFalse);

          machine.throwAppToExternal('org.mozilla.firefox');
          machine.onDisplayDisconnected();
          expect(machine.state.hasExternalDisplay, isFalse);
          expect(machine.state.trackpadActive, isFalse);
          expect(machine.state.activePhoneAppId, 'org.mozilla.firefox');
        },
      );
    },
  );
}
