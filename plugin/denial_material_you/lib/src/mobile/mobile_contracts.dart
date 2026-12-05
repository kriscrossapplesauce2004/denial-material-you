/// Stock-SDK-compatible standalone contracts mirroring upstream PR 5
/// (`ShellMobileShade`, `ShellMobileHome`, `ShellHomeWidget`,
/// `ShellRecentsCardChrome`, `ShellLockFace`, `VirtualTrackpadController`).
///
/// Defining these interfaces locally lets `plugin/denial_material_you` compile
/// 100% cleanly against stock `/usr/lib/denial/plugin-build-kit` (`0.6.10+`)
/// while remaining structurally isomorphic to the upstream PR 5 extension
/// points in `packages/denial_flutter_sdk/lib/mobile.dart`.
library;

import 'package:flutter/widgets.dart';

import 'mobile_math.dart';

export 'mobile_math.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Domain Models Shared Across Phone Surfaces
// ─────────────────────────────────────────────────────────────────────────────

/// One notification item displayed in the Left Glass Notifications sheet or
/// summarized as a privacy-safe count pill on the Lock / AOD face.
@immutable
final class MobileNotificationItem {
  const MobileNotificationItem({
    required this.id,
    required this.appId,
    required this.appName,
    required this.title,
    required this.body,
    required this.timestampLabel,
    this.icon,
    this.actions = const <String>[],
    this.supportsInlineReply = false,
  });

  final String id;
  final String appId;
  final String appName;
  final String title;
  final String body;
  final String timestampLabel;
  final IconData? icon;
  final List<String> actions;
  final bool supportsInlineReply;
}

/// One toggle tile in the Converged Liquid Control Centre `3×2` grid.
@immutable
final class MobileQuickToggleItem {
  const MobileQuickToggleItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.active,
    this.subtitle,
  });

  final String id;
  final String label;
  final IconData icon;
  final bool active;
  final String? subtitle;
}

/// Current media playback state shown in Quick Settings and Lock/AOD pills.
@immutable
final class MobileMediaState {
  const MobileMediaState({
    required this.title,
    required this.artist,
    required this.playing,
    this.progress = 0.0,
  });

  final String title;
  final String artist;
  final bool playing;
  final double progress;
}

/// At-a-Glance summary shown unboxed at the top-left of Phone Home.
@immutable
final class MobileGlanceData {
  const MobileGlanceData({
    required this.dayDateLabel,
    this.nextEventTitle,
    this.nextEventTiming,
    this.weatherSummary,
  });

  final String dayDateLabel;
  final String? nextEventTitle;
  final String? nextEventTiming;
  final String? weatherSummary;
}

/// An application entry on Phone Home, Dock, or Rising Liquid Glass App Drawer.
@immutable
final class MobileAppItem {
  const MobileAppItem({
    required this.appId,
    required this.label,
    required this.icon,
    this.running = false,
    this.pinned = false,
  });

  final String appId;
  final String label;
  final IconData icon;
  final bool running;
  final bool pinned;
}

/// A spring-opening glass folder on Phone Home.
@immutable
final class MobileAppFolder {
  const MobileAppFolder({
    required this.id,
    required this.name,
    required this.apps,
  });

  final String id;
  final String name;
  final List<MobileAppItem> apps;
}

/// A live application task card in the `0.63×` Recents deck.
@immutable
final class MobileRecentsTask {
  const MobileRecentsTask({
    required this.windowId,
    required this.appId,
    required this.title,
    required this.icon,
    this.previewBuilder,
  });

  final int windowId;
  final String appId;
  final String title;
  final IconData icon;
  final WidgetBuilder? previewBuilder;
}

/// Extended external display descriptor combining physical geometry and
/// display capability flags.
@immutable
final class ExternalDisplayInfo {
  const ExternalDisplayInfo({
    required this.geometry,
    this.supportsDesktopSession = true,
  });

  final ExternalDisplayGeometry geometry;
  final bool supportsDesktopSession;

  String get id => geometry.id;
  String get name => geometry.name;
  String get summary => geometry.summary;
}

// ─────────────────────────────────────────────────────────────────────────────
// Security-Preserving Lock Verification Contract (Owned by Denial Core)
// ─────────────────────────────────────────────────────────────────────────────

/// Verification method submitted by `ShellLockFace` to Denial core.
enum LockVerificationKind { pin, biometric }

/// Request forwarded to Denial core's secure verification service.
@immutable
final class LockVerificationRequest {
  const LockVerificationRequest.pin(this.pin) : kind = LockVerificationKind.pin;

  const LockVerificationRequest.biometric()
    : kind = LockVerificationKind.biometric,
      pin = null;

  final LockVerificationKind kind;
  final String? pin;
}

/// Outcome returned by Denial core's PAM / polkit / fingerprint verifier.
@immutable
final class LockVerificationResult {
  const LockVerificationResult({required this.accepted, this.errorMessage});

  static const success = LockVerificationResult(accepted: true);

  final bool accepted;
  final String? errorMessage;
}

/// Core-owned verification callback injected into `PhoneLockScreen`.
///
/// `PhoneLockScreen` skins presentation ONLY and never checks credentials
/// itself or weakens lock-screen security.
typedef LockVerificationCallback = Future<LockVerificationResult> Function(
  LockVerificationRequest request,
);

// ─────────────────────────────────────────────────────────────────────────────
// Stock-SDK Contract Interfaces (Mirroring Upstream PR 5)
// ─────────────────────────────────────────────────────────────────────────────

/// Mirrors upstream PR 5 `ShellMobileShade`.
abstract interface class MobileShadeDelegate {
  Widget buildNotificationsSheet(
    BuildContext context, {
    required MobileViewportGeometry viewport,
    required List<MobileNotificationItem> notifications,
    required bool doNotDisturb,
  });

  Widget buildControlsSheet(
    BuildContext context, {
    required MobileViewportGeometry viewport,
    required double expansion,
  });
}

/// Mirrors upstream PR 5 `ShellHomeWidget`.
abstract interface class MobileHomeWidgetSpec {
  String get id;
  String get title;
  HomeWidgetSpan get span;
  Widget build(BuildContext context, Size size);
}

/// Mirrors upstream PR 5 `ShellMobileHome`.
abstract interface class MobileHomeDelegate {
  Widget buildHome(
    BuildContext context, {
    required MobileViewportGeometry viewport,
    required List<MobileHomeWidgetSpec> widgets,
    required bool themedIcons,
  });
}

/// Mirrors upstream PR 5 `ShellRecentsCardChrome`.
abstract interface class RecentsCardChromeDelegate {
  Widget buildCardHeader(
    BuildContext context, {
    required MobileRecentsTask task,
    required ExternalDisplayInfo? externalDisplay,
    VoidCallback? onMoveToMonitor,
  });
}

/// Mirrors upstream PR 5 `ShellLockFace`.
abstract interface class LockFaceDelegate {
  Widget buildLockFace(
    BuildContext context, {
    required double aodProgress,
    required LockVerificationCallback verify,
  });
}

/// Mirrors upstream PR 5 `VirtualTrackpadController` on `ShellServices`.
///
/// Guarded capability allowing the phone's `inputOnly` glass trackpad to drive
/// relative pointer motion, clicks, smooth scroll axes, 3-finger workspace
/// gestures, and remote Omnibox text input on an attached external desktop
/// `DisplayOutput`.
abstract interface class VirtualTrackpadSink {
  void sendRelativeMotion(double dx, double dy);
  void sendPrimaryClick();
  void sendSecondaryClick();
  void sendScroll(double dx, double dy);
  void sendThreeFingerGesture(ThreeFingerGesture gesture);
  void openRemoteOmnibox();
  void sendRemoteText(String text);
  void showDesktop();
  void pullActiveAppToPhone();
}
