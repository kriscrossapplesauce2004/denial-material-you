/// Plugin preferences as plain data, free of Flutter so it can be tested.
library;

import 'color/scheme.dart';

final class MaterialYouPreferences {
  const MaterialYouPreferences({
    this.colorStyle = ColorStyle.tonalSpot,
    this.launcherFullScreen = false,
    this.pinnedApps = const [],
  });

  factory MaterialYouPreferences.fromJson(Map<String, Object?> json) =>
      MaterialYouPreferences(
        colorStyle: ColorStyle.parse(json['colorStyle']),
        launcherFullScreen: json['launcher'] == 'fullScreen',
        pinnedApps: [
          if (json['pinnedApps'] case final List<Object?> list)
            for (final id in list)
              if (id is String && id.isNotEmpty) id,
        ],
      );

  final ColorStyle colorStyle;

  /// Open the launcher as a full-screen grid instead of the panel.
  final bool launcherFullScreen;

  /// Launcher apps pinned above the grid, by id, in pin order.
  final List<String> pinnedApps;

  MaterialYouPreferences copyWith({
    ColorStyle? colorStyle,
    bool? launcherFullScreen,
    List<String>? pinnedApps,
  }) => MaterialYouPreferences(
    colorStyle: colorStyle ?? this.colorStyle,
    launcherFullScreen: launcherFullScreen ?? this.launcherFullScreen,
    pinnedApps: pinnedApps ?? this.pinnedApps,
  );

  /// Writes these values into [existing], keeping keys this version does not
  /// know about.
  Map<String, Object?> mergeInto(Map<String, Object?> existing) => {
    ...existing,
    'colorStyle': colorStyle.key,
    'launcher': launcherFullScreen ? 'fullScreen' : 'panel',
    'pinnedApps': pinnedApps,
  };

  @override
  bool operator ==(Object other) =>
      other is MaterialYouPreferences &&
      other.colorStyle == colorStyle &&
      other.launcherFullScreen == launcherFullScreen &&
      _sameList(other.pinnedApps, pinnedApps);

  @override
  int get hashCode =>
      Object.hash(colorStyle, launcherFullScreen, Object.hashAll(pinnedApps));
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
