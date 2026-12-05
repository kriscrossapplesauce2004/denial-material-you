/// Plugin preferences as plain data, free of Flutter so it can be tested.
library;

import 'color/scheme.dart';

final class MaterialYouPreferences {
  const MaterialYouPreferences({
    this.colorStyle = ColorStyle.tonalSpot,
    this.contrast = ContrastMode.standard,
    this.launcherFullScreen = false,
    this.pinnedApps = const [],
    this.touchDensity,
    this.hubDocked = false,
    this.accentCursor = true,
    this.accentCursorThemeId,
  });

  factory MaterialYouPreferences.fromJson(Map<String, Object?> json) =>
      MaterialYouPreferences(
        colorStyle: ColorStyle.parse(json['colorStyle']),
        contrast: ContrastMode.parse(json['contrast']),
        launcherFullScreen: json['launcher'] == 'fullScreen',
        pinnedApps: [
          if (json['pinnedApps'] case final List<Object?> list)
            for (final id in list)
              if (id is String && id.isNotEmpty) id,
        ],
        touchDensity: json['touchDensity'] is bool
            ? json['touchDensity']! as bool
            : null,
        hubDocked: json['hubDocked'] == true,
        accentCursor: json['accentCursor'] != false,
        accentCursorThemeId: switch (json['accentCursorThemeId']) {
          final String id when id.isNotEmpty => id,
          _ => null,
        },
      );

  final ColorStyle colorStyle;

  /// Contrast strength for the generated Material 3 scheme.
  final ContrastMode contrast;

  /// Open the launcher as a full-screen grid instead of the panel.
  final bool launcherFullScreen;

  /// Launcher apps pinned above the grid, by id, in pin order.
  final List<String> pinnedApps;

  /// Optional touch-density override (`null` adapts automatically).
  final bool? touchDensity;

  /// Whether the desktop Hub sheet stays pinned beside windows.
  final bool hubDocked;

  /// The pointer is Bibata Modern in the scheme's colours, redrawn whenever
  /// they change. Picking another cursor in Denial Settings turns this off;
  /// picking "Material You" there turns it back on.
  final bool accentCursor;

  /// The cursor theme this plugin last chose, to tell it from the user's.
  final String? accentCursorThemeId;

  static const _keepTouchDensity = Object();
  static const _keepThemeId = Object();

  MaterialYouPreferences copyWith({
    ColorStyle? colorStyle,
    ContrastMode? contrast,
    bool? launcherFullScreen,
    List<String>? pinnedApps,
    Object? touchDensity = _keepTouchDensity,
    bool? hubDocked,
    bool? accentCursor,
    Object? accentCursorThemeId = _keepThemeId,
  }) => MaterialYouPreferences(
    colorStyle: colorStyle ?? this.colorStyle,
    contrast: contrast ?? this.contrast,
    launcherFullScreen: launcherFullScreen ?? this.launcherFullScreen,
    pinnedApps: pinnedApps ?? this.pinnedApps,
    touchDensity: identical(touchDensity, _keepTouchDensity)
        ? this.touchDensity
        : touchDensity as bool?,
    hubDocked: hubDocked ?? this.hubDocked,
    accentCursor: accentCursor ?? this.accentCursor,
    accentCursorThemeId: identical(accentCursorThemeId, _keepThemeId)
        ? this.accentCursorThemeId
        : accentCursorThemeId as String?,
  );

  /// Writes these values into [existing], keeping keys this version does not
  /// know about.
  Map<String, Object?> mergeInto(Map<String, Object?> existing) => {
    ...existing,
    'colorStyle': colorStyle.key,
    'contrast': contrast.key,
    'launcher': launcherFullScreen ? 'fullScreen' : 'panel',
    'pinnedApps': pinnedApps,
    if (touchDensity != null) 'touchDensity': touchDensity else ...const {},
    'hubDocked': hubDocked,
    'accentCursor': accentCursor,
    if (accentCursorThemeId != null)
      'accentCursorThemeId': accentCursorThemeId
    else
      ...const {},
  };

  @override
  bool operator ==(Object other) =>
      other is MaterialYouPreferences &&
      other.colorStyle == colorStyle &&
      other.contrast == contrast &&
      other.launcherFullScreen == launcherFullScreen &&
      other.touchDensity == touchDensity &&
      other.hubDocked == hubDocked &&
      other.accentCursor == accentCursor &&
      other.accentCursorThemeId == accentCursorThemeId &&
      _sameList(other.pinnedApps, pinnedApps);

  @override
  int get hashCode => Object.hash(
    colorStyle,
    contrast,
    launcherFullScreen,
    touchDensity,
    hubDocked,
    accentCursor,
    accentCursorThemeId,
    Object.hashAll(pinnedApps),
  );
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
