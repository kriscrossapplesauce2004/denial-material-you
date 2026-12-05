/// Plugin preferences as plain data, free of Flutter so it can be tested.
///
/// Covers the full `material-you.toml` schema (§2.2) while cleanly migrating
/// legacy `denial_material_you.json` keys.
library;

import 'color/scheme.dart';

/// Default whole-system Chameleon sync targets.
const List<String> defaultSyncTargets = [
  'portal',
  'gtk3',
  'gtk4',
  'qt',
  'kitty',
  'foot',
  'ghostty',
  'alacritty',
  'vscode',
  'neovim',
  'vesktop',
];

/// Default opt-in desktop glass widget identifiers.
const List<String> defaultActiveDesktopWidgets = ['glance', 'media'];

/// Default pinned applications for the Omnibox launcher.
const List<String> defaultPinnedApps = [
  'org.mozilla.firefox',
  'kitty',
  'org.gnome.Nautilus',
];

/// Valid tile layout identifiers for `[windowing].default_tile_layout`.
const Set<String> validTileLayouts = {'mosaic', 'master-stack', 'columns'};

final class MaterialYouPreferences {
  const MaterialYouPreferences({
    // [palette]
    this.colorStyle = ColorStyle.tonalSpot,
    this.contrast = ContrastMode.standard,
    this.seedOverride = '',
    this.themedIcons = false,
    // [glass]
    this.refractionScale = 1.0,
    this.rimTracking = true,
    this.tintStrength = 0.09,
    this.themeRevealRipple = true,
    // [bar]
    this.globalMenu = true,
    this.hoverWindowPreviews = true,
    this.showMediaWave = true,
    // [quick_settings]
    this.statusSubtitles = false,
    this.tintedMediaCard = false,
    this.phoneTwoStepPull = true,
    this.ddcExternalMonitors = true,
    this.nightLightEnabled = false,
    this.nightLightTempK = 4200,
    this.nightLightSchedule = false,
    // [omnibox]
    this.launcherFullScreen = false,
    this.pinnedApps = const [],
    this.enableCalculator = true,
    this.enableClipboard = true,
    this.enableFiles = true,
    this.enableEmoji = true,
    this.clipboardMaxItems = 500,
    this.clipboardRetentionDays = 30,
    // [desktop]
    this.widgetsEnabled = false,
    this.activeWidgets = defaultActiveDesktopWidgets,
    this.wallpaperContextMenu = true,
    this.wallpaperPreset = 'trails',
    // [windowing]
    this.dragEdgeSnapGhosts = true,
    this.defaultTileLayout = 'mosaic',
    this.minimizeToPill = true,
    // [sync]
    this.syncEnabled = true,
    this.syncTargets = defaultSyncTargets,
    // [cursor]
    this.accentCursor = true,
    this.pourAnimation = true,
    this.accentCursorThemeId,
    // Adaptive density
    this.touchDensity,
  });

  factory MaterialYouPreferences.fromJson(Map<String, Object?> json) {
    final palette = _mapOrEmpty(json['palette']);
    final glass = _mapOrEmpty(json['glass']);
    final bar = _mapOrEmpty(json['bar']);
    final qs = _mapOrEmpty(json['quick_settings']);
    final omnibox = _mapOrEmpty(json['omnibox']);
    final desktop = _mapOrEmpty(json['desktop']);
    final windowing = _mapOrEmpty(json['windowing']);
    final sync = _mapOrEmpty(json['sync']);
    final cursor = _mapOrEmpty(json['cursor']);

    final rawLayout =
        _stringOrNull(windowing['default_tile_layout']) ??
        _stringOrNull(json['defaultTileLayout']) ??
        'mosaic';
    final layout = validTileLayouts.contains(rawLayout) ? rawLayout : 'mosaic';

    return MaterialYouPreferences(
      // [palette]
      colorStyle: ColorStyle.parse(palette['style'] ?? json['colorStyle']),
      contrast: ContrastMode.parse(palette['contrast'] ?? json['contrast']),
      seedOverride: _sanitizeHexSeed(
        _stringOrNull(palette['seed_override']) ??
            _stringOrNull(json['seedOverride']) ??
            '',
      ),
      themedIcons:
          _boolOrNull(palette['themed_icons']) ??
          _boolOrNull(json['themedIcons']) ??
          false,
      // [glass]
      refractionScale: _doubleOr(
        glass['refraction_scale'] ?? json['refractionScale'],
        1.0,
        min: 0.0,
        max: 1.5,
      ),
      rimTracking:
          _boolOrNull(glass['rim_tracking']) ??
          _boolOrNull(json['rimTracking']) ??
          true,
      tintStrength: _doubleOr(
        glass['tint_strength'] ?? json['tintStrength'],
        0.09,
        min: 0.0,
        max: 0.4,
      ),
      themeRevealRipple:
          _boolOrNull(glass['theme_reveal_ripple']) ??
          _boolOrNull(json['themeRevealRipple']) ??
          true,
      // [bar]
      globalMenu:
          _boolOrNull(bar['global_menu']) ??
          _boolOrNull(json['globalMenu']) ??
          true,
      hoverWindowPreviews:
          _boolOrNull(bar['hover_window_previews']) ??
          _boolOrNull(json['hoverWindowPreviews']) ??
          true,
      showMediaWave:
          _boolOrNull(bar['show_media_wave']) ??
          _boolOrNull(json['showMediaWave']) ??
          true,
      // [quick_settings]
      statusSubtitles:
          _boolOrNull(qs['status_subtitles']) ??
          _boolOrNull(json['statusSubtitles']) ??
          false,
      tintedMediaCard:
          _boolOrNull(qs['tinted_media_card']) ??
          _boolOrNull(json['tintedMediaCard']) ??
          false,
      phoneTwoStepPull:
          _boolOrNull(qs['phone_two_step_pull']) ??
          _boolOrNull(json['phoneTwoStepPull']) ??
          true,
      ddcExternalMonitors:
          _boolOrNull(qs['ddc_external_monitors']) ??
          _boolOrNull(json['ddcExternalMonitors']) ??
          true,
      nightLightEnabled:
          _boolOrNull(qs['night_light_enabled']) ??
          _boolOrNull(json['nightLightEnabled']) ??
          false,
      nightLightTempK: _intOr(
        qs['night_light_temp_k'] ?? json['nightLightTempK'],
        4200,
        min: 2700,
        max: 6500,
      ),
      nightLightSchedule:
          _boolOrNull(qs['night_light_schedule']) ??
          _boolOrNull(json['nightLightSchedule']) ??
          false,
      // [omnibox]
      launcherFullScreen:
          omnibox['default_mode'] == 'full-screen' ||
          json['launcher'] == 'fullScreen',
      pinnedApps:
          _stringListOrNull(omnibox['pinned_apps']) ??
          _stringListOrNull(json['pinnedApps']) ??
          const [],
      enableCalculator:
          _boolOrNull(omnibox['enable_calculator']) ??
          _boolOrNull(json['enableCalculator']) ??
          true,
      enableClipboard:
          _boolOrNull(omnibox['enable_clipboard']) ??
          _boolOrNull(json['enableClipboard']) ??
          true,
      enableFiles:
          _boolOrNull(omnibox['enable_files']) ??
          _boolOrNull(json['enableFiles']) ??
          true,
      enableEmoji:
          _boolOrNull(omnibox['enable_emoji']) ??
          _boolOrNull(json['enableEmoji']) ??
          true,
      clipboardMaxItems: _intOr(
        omnibox['clipboard_max_items'] ?? json['clipboardMaxItems'],
        500,
        min: 10,
        max: 10000,
      ),
      clipboardRetentionDays: _intOr(
        omnibox['clipboard_retention_days'] ?? json['clipboardRetentionDays'],
        30,
        min: 1,
        max: 365,
      ),
      // [desktop]
      widgetsEnabled:
          _boolOrNull(desktop['widgets_enabled']) ??
          _boolOrNull(json['widgetsEnabled']) ??
          false,
      activeWidgets:
          _stringListOrNull(desktop['active_widgets']) ??
          _stringListOrNull(json['activeWidgets']) ??
          defaultActiveDesktopWidgets,
      wallpaperContextMenu:
          _boolOrNull(desktop['wallpaper_context_menu']) ??
          _boolOrNull(json['wallpaperContextMenu']) ??
          true,
      wallpaperPreset:
          _stringOrNull(desktop['wallpaper_preset']) ??
          _stringOrNull(json['wallpaperPreset']) ??
          'trails',
      // [windowing]
      dragEdgeSnapGhosts:
          _boolOrNull(windowing['drag_edge_snap_ghosts']) ??
          _boolOrNull(json['dragEdgeSnapGhosts']) ??
          true,
      defaultTileLayout: layout,
      minimizeToPill:
          _boolOrNull(windowing['minimize_to_pill']) ??
          _boolOrNull(json['minimizeToPill']) ??
          true,
      // [sync]
      syncEnabled:
          _boolOrNull(sync['enabled']) ??
          _boolOrNull(json['syncEnabled']) ??
          true,
      syncTargets:
          _stringListOrNull(sync['targets']) ??
          _stringListOrNull(json['syncTargets']) ??
          defaultSyncTargets,
      // [cursor]
      accentCursor:
          _boolOrNull(cursor['accent_cursor']) ??
          (json['accentCursor'] != false),
      pourAnimation:
          _boolOrNull(cursor['pour_animation']) ??
          _boolOrNull(json['pourAnimation']) ??
          true,
      accentCursorThemeId:
          _nonEmptyString(cursor['theme_id']) ??
          _nonEmptyString(json['accentCursorThemeId']),
      touchDensity: _boolOrNull(json['touchDensity']),
    );
  }

  /// Parses `$XDG_CONFIG_HOME/denial/material-you.toml` into preferences.
  factory MaterialYouPreferences.fromToml(String source) =>
      MaterialYouPreferences.fromJson(parseSimpleToml(source));

  // [palette]
  final ColorStyle colorStyle;
  final ContrastMode contrast;
  final String seedOverride;
  final bool themedIcons;

  // [glass]
  final double refractionScale;
  final bool rimTracking;
  final double tintStrength;
  final bool themeRevealRipple;

  // [bar]
  final bool globalMenu;
  final bool hoverWindowPreviews;
  final bool showMediaWave;

  // [quick_settings]
  final bool statusSubtitles;
  final bool tintedMediaCard;
  final bool phoneTwoStepPull;
  final bool ddcExternalMonitors;
  final bool nightLightEnabled;
  final int nightLightTempK;
  final bool nightLightSchedule;

  // [omnibox]
  final bool launcherFullScreen;
  final List<String> pinnedApps;
  final bool enableCalculator;
  final bool enableClipboard;
  final bool enableFiles;
  final bool enableEmoji;
  final int clipboardMaxItems;
  final int clipboardRetentionDays;

  // [desktop]
  final bool widgetsEnabled;
  final List<String> activeWidgets;
  final bool wallpaperContextMenu;
  final String wallpaperPreset;

  // [windowing]
  final bool dragEdgeSnapGhosts;
  final String defaultTileLayout;
  final bool minimizeToPill;

  // [sync]
  final bool syncEnabled;
  final List<String> syncTargets;

  // [cursor]
  final bool accentCursor;
  final bool pourAnimation;
  final String? accentCursorThemeId;

  /// Optional touch-density override (`null` adapts automatically).
  final bool? touchDensity;

  static const _keepTouchDensity = Object();
  static const _keepThemeId = Object();

  MaterialYouPreferences copyWith({
    ColorStyle? colorStyle,
    ContrastMode? contrast,
    String? seedOverride,
    bool? themedIcons,
    double? refractionScale,
    bool? rimTracking,
    double? tintStrength,
    bool? themeRevealRipple,
    bool? globalMenu,
    bool? hoverWindowPreviews,
    bool? showMediaWave,
    bool? statusSubtitles,
    bool? tintedMediaCard,
    bool? phoneTwoStepPull,
    bool? ddcExternalMonitors,
    bool? nightLightEnabled,
    int? nightLightTempK,
    bool? nightLightSchedule,
    bool? launcherFullScreen,
    List<String>? pinnedApps,
    bool? enableCalculator,
    bool? enableClipboard,
    bool? enableFiles,
    bool? enableEmoji,
    int? clipboardMaxItems,
    int? clipboardRetentionDays,
    bool? widgetsEnabled,
    List<String>? activeWidgets,
    bool? wallpaperContextMenu,
    String? wallpaperPreset,
    bool? dragEdgeSnapGhosts,
    String? defaultTileLayout,
    bool? minimizeToPill,
    bool? syncEnabled,
    List<String>? syncTargets,
    bool? accentCursor,
    bool? pourAnimation,
    Object? accentCursorThemeId = _keepThemeId,
    Object? touchDensity = _keepTouchDensity,
  }) => MaterialYouPreferences(
    colorStyle: colorStyle ?? this.colorStyle,
    contrast: contrast ?? this.contrast,
    seedOverride: seedOverride ?? this.seedOverride,
    themedIcons: themedIcons ?? this.themedIcons,
    refractionScale: refractionScale ?? this.refractionScale,
    rimTracking: rimTracking ?? this.rimTracking,
    tintStrength: tintStrength ?? this.tintStrength,
    themeRevealRipple: themeRevealRipple ?? this.themeRevealRipple,
    globalMenu: globalMenu ?? this.globalMenu,
    hoverWindowPreviews: hoverWindowPreviews ?? this.hoverWindowPreviews,
    showMediaWave: showMediaWave ?? this.showMediaWave,
    statusSubtitles: statusSubtitles ?? this.statusSubtitles,
    tintedMediaCard: tintedMediaCard ?? this.tintedMediaCard,
    phoneTwoStepPull: phoneTwoStepPull ?? this.phoneTwoStepPull,
    ddcExternalMonitors: ddcExternalMonitors ?? this.ddcExternalMonitors,
    nightLightEnabled: nightLightEnabled ?? this.nightLightEnabled,
    nightLightTempK: nightLightTempK ?? this.nightLightTempK,
    nightLightSchedule: nightLightSchedule ?? this.nightLightSchedule,
    launcherFullScreen: launcherFullScreen ?? this.launcherFullScreen,
    pinnedApps: pinnedApps ?? this.pinnedApps,
    enableCalculator: enableCalculator ?? this.enableCalculator,
    enableClipboard: enableClipboard ?? this.enableClipboard,
    enableFiles: enableFiles ?? this.enableFiles,
    enableEmoji: enableEmoji ?? this.enableEmoji,
    clipboardMaxItems: clipboardMaxItems ?? this.clipboardMaxItems,
    clipboardRetentionDays:
        clipboardRetentionDays ?? this.clipboardRetentionDays,
    widgetsEnabled: widgetsEnabled ?? this.widgetsEnabled,
    activeWidgets: activeWidgets ?? this.activeWidgets,
    wallpaperContextMenu: wallpaperContextMenu ?? this.wallpaperContextMenu,
    wallpaperPreset: wallpaperPreset ?? this.wallpaperPreset,
    dragEdgeSnapGhosts: dragEdgeSnapGhosts ?? this.dragEdgeSnapGhosts,
    defaultTileLayout: defaultTileLayout ?? this.defaultTileLayout,
    minimizeToPill: minimizeToPill ?? this.minimizeToPill,
    syncEnabled: syncEnabled ?? this.syncEnabled,
    syncTargets: syncTargets ?? this.syncTargets,
    accentCursor: accentCursor ?? this.accentCursor,
    pourAnimation: pourAnimation ?? this.pourAnimation,
    accentCursorThemeId: identical(accentCursorThemeId, _keepThemeId)
        ? this.accentCursorThemeId
        : accentCursorThemeId as String?,
    touchDensity: identical(touchDensity, _keepTouchDensity)
        ? this.touchDensity
        : touchDensity as bool?,
  );

  /// Writes these values into [existing], keeping unknown keys and purging the
  /// obsolete `hubDocked` key.
  Map<String, Object?> mergeInto(Map<String, Object?> existing) {
    final cleaned = Map<String, Object?>.of(existing)..remove('hubDocked');
    return {
      ...cleaned,
      'schema': 1,
      'colorStyle': colorStyle.key,
      'contrast': contrast.key,
      'launcher': launcherFullScreen ? 'fullScreen' : 'panel',
      'pinnedApps': pinnedApps,
      if (touchDensity != null) 'touchDensity': touchDensity,
      'accentCursor': accentCursor,
      if (accentCursorThemeId != null)
        'accentCursorThemeId': accentCursorThemeId,
      'palette': {
        'style': _toKebabStyle(colorStyle.key),
        'contrast': contrast.key,
        'seed_override': seedOverride,
        'themed_icons': themedIcons,
      },
      'glass': {
        'refraction_scale': refractionScale,
        'rim_tracking': rimTracking,
        'tint_strength': tintStrength,
        'theme_reveal_ripple': themeRevealRipple,
      },
      'bar': {
        'global_menu': globalMenu,
        'hover_window_previews': hoverWindowPreviews,
        'show_media_wave': showMediaWave,
      },
      'quick_settings': {
        'status_subtitles': statusSubtitles,
        'tinted_media_card': tintedMediaCard,
        'phone_two_step_pull': phoneTwoStepPull,
        'ddc_external_monitors': ddcExternalMonitors,
        'night_light_enabled': nightLightEnabled,
        'night_light_temp_k': nightLightTempK,
        'night_light_schedule': nightLightSchedule,
      },
      'omnibox': {
        'default_mode': launcherFullScreen ? 'full-screen' : 'panel',
        'pinned_apps': pinnedApps,
        'enable_calculator': enableCalculator,
        'enable_clipboard': enableClipboard,
        'enable_files': enableFiles,
        'enable_emoji': enableEmoji,
        'clipboard_max_items': clipboardMaxItems,
        'clipboard_retention_days': clipboardRetentionDays,
      },
      'desktop': {
        'widgets_enabled': widgetsEnabled,
        'active_widgets': activeWidgets,
        'wallpaper_context_menu': wallpaperContextMenu,
        'wallpaper_preset': wallpaperPreset,
      },
      'windowing': {
        'drag_edge_snap_ghosts': dragEdgeSnapGhosts,
        'default_tile_layout': defaultTileLayout,
        'minimize_to_pill': minimizeToPill,
      },
      'sync': {'enabled': syncEnabled, 'targets': syncTargets},
      'cursor': {
        'accent_cursor': accentCursor,
        'pour_animation': pourAnimation,
        if (accentCursorThemeId != null) 'theme_id': accentCursorThemeId,
      },
    };
  }

  /// Serializes preferences into the declarative `material-you.toml` format.
  String toToml() {
    final buf = StringBuffer()
      ..writeln('schema = 1')
      ..writeln()
      ..writeln('[palette]')
      ..writeln('style = ${_tomlString(_toKebabStyle(colorStyle.key))}')
      ..writeln('contrast = ${_tomlString(contrast.key)}')
      ..writeln('seed_override = ${_tomlString(seedOverride)}')
      ..writeln('themed_icons = $themedIcons')
      ..writeln()
      ..writeln('[glass]')
      ..writeln('refraction_scale = ${refractionScale.toStringAsFixed(2)}')
      ..writeln('rim_tracking = $rimTracking')
      ..writeln('tint_strength = ${tintStrength.toStringAsFixed(3)}')
      ..writeln('theme_reveal_ripple = $themeRevealRipple')
      ..writeln()
      ..writeln('[bar]')
      ..writeln('global_menu = $globalMenu')
      ..writeln('hover_window_previews = $hoverWindowPreviews')
      ..writeln('show_media_wave = $showMediaWave')
      ..writeln()
      ..writeln('[quick_settings]')
      ..writeln('status_subtitles = $statusSubtitles')
      ..writeln('tinted_media_card = $tintedMediaCard')
      ..writeln('phone_two_step_pull = $phoneTwoStepPull')
      ..writeln('ddc_external_monitors = $ddcExternalMonitors')
      ..writeln('night_light_enabled = $nightLightEnabled')
      ..writeln('night_light_temp_k = $nightLightTempK')
      ..writeln('night_light_schedule = $nightLightSchedule')
      ..writeln()
      ..writeln('[omnibox]')
      ..writeln(
        'default_mode = ${_tomlString(launcherFullScreen ? 'full-screen' : 'panel')}',
      )
      ..writeln('pinned_apps = ${_tomlStringList(pinnedApps)}')
      ..writeln('enable_calculator = $enableCalculator')
      ..writeln('enable_clipboard = $enableClipboard')
      ..writeln('enable_files = $enableFiles')
      ..writeln('enable_emoji = $enableEmoji')
      ..writeln('clipboard_max_items = $clipboardMaxItems')
      ..writeln('clipboard_retention_days = $clipboardRetentionDays')
      ..writeln()
      ..writeln('[desktop]')
      ..writeln('widgets_enabled = $widgetsEnabled')
      ..writeln('active_widgets = ${_tomlStringList(activeWidgets)}')
      ..writeln('wallpaper_context_menu = $wallpaperContextMenu')
      ..writeln('wallpaper_preset = ${_tomlString(wallpaperPreset)}')
      ..writeln()
      ..writeln('[windowing]')
      ..writeln('drag_edge_snap_ghosts = $dragEdgeSnapGhosts')
      ..writeln('default_tile_layout = ${_tomlString(defaultTileLayout)}')
      ..writeln('minimize_to_pill = $minimizeToPill')
      ..writeln()
      ..writeln('[sync]')
      ..writeln('enabled = $syncEnabled')
      ..writeln('targets = ${_tomlStringList(syncTargets)}')
      ..writeln()
      ..writeln('[cursor]')
      ..writeln('accent_cursor = $accentCursor')
      ..writeln('pour_animation = $pourAnimation');
    if (accentCursorThemeId != null) {
      buf.writeln('theme_id = ${_tomlString(accentCursorThemeId!)}');
    }
    if (touchDensity != null) {
      buf.writeln('touch_density = $touchDensity');
    }
    return buf.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is MaterialYouPreferences &&
      other.colorStyle == colorStyle &&
      other.contrast == contrast &&
      other.seedOverride == seedOverride &&
      other.themedIcons == themedIcons &&
      other.refractionScale == refractionScale &&
      other.rimTracking == rimTracking &&
      other.tintStrength == tintStrength &&
      other.themeRevealRipple == themeRevealRipple &&
      other.globalMenu == globalMenu &&
      other.hoverWindowPreviews == hoverWindowPreviews &&
      other.showMediaWave == showMediaWave &&
      other.statusSubtitles == statusSubtitles &&
      other.tintedMediaCard == tintedMediaCard &&
      other.phoneTwoStepPull == phoneTwoStepPull &&
      other.ddcExternalMonitors == ddcExternalMonitors &&
      other.nightLightEnabled == nightLightEnabled &&
      other.nightLightTempK == nightLightTempK &&
      other.nightLightSchedule == nightLightSchedule &&
      other.launcherFullScreen == launcherFullScreen &&
      _sameList(other.pinnedApps, pinnedApps) &&
      other.enableCalculator == enableCalculator &&
      other.enableClipboard == enableClipboard &&
      other.enableFiles == enableFiles &&
      other.enableEmoji == enableEmoji &&
      other.clipboardMaxItems == clipboardMaxItems &&
      other.clipboardRetentionDays == clipboardRetentionDays &&
      other.widgetsEnabled == widgetsEnabled &&
      _sameList(other.activeWidgets, activeWidgets) &&
      other.wallpaperContextMenu == wallpaperContextMenu &&
      other.wallpaperPreset == wallpaperPreset &&
      other.dragEdgeSnapGhosts == dragEdgeSnapGhosts &&
      other.defaultTileLayout == defaultTileLayout &&
      other.minimizeToPill == minimizeToPill &&
      other.syncEnabled == syncEnabled &&
      _sameList(other.syncTargets, syncTargets) &&
      other.accentCursor == accentCursor &&
      other.pourAnimation == pourAnimation &&
      other.accentCursorThemeId == accentCursorThemeId &&
      other.touchDensity == touchDensity;

  @override
  int get hashCode => Object.hashAll([
    colorStyle,
    contrast,
    seedOverride,
    themedIcons,
    refractionScale,
    rimTracking,
    tintStrength,
    themeRevealRipple,
    globalMenu,
    hoverWindowPreviews,
    showMediaWave,
    statusSubtitles,
    tintedMediaCard,
    phoneTwoStepPull,
    ddcExternalMonitors,
    nightLightEnabled,
    nightLightTempK,
    nightLightSchedule,
    launcherFullScreen,
    Object.hashAll(pinnedApps),
    enableCalculator,
    enableClipboard,
    enableFiles,
    enableEmoji,
    clipboardMaxItems,
    clipboardRetentionDays,
    widgetsEnabled,
    Object.hashAll(activeWidgets),
    wallpaperContextMenu,
    wallpaperPreset,
    dragEdgeSnapGhosts,
    defaultTileLayout,
    minimizeToPill,
    syncEnabled,
    Object.hashAll(syncTargets),
    accentCursor,
    pourAnimation,
    accentCursorThemeId,
    touchDensity,
  ]);
}

// ---------------------------------------------------------------------------
// Pure-Dart TOML parser & value helpers.

/// Parses flat + `[section]` TOML documents (strings, booleans, ints, floats,
/// single-line and multi-line string arrays, `#` comments) into a JSON-like
/// nested map.
Map<String, Object?> parseSimpleToml(String source) {
  final root = <String, Object?>{};
  Map<String, Object?> current = root;
  final lines = source.split('\n');
  var i = 0;

  while (i < lines.length) {
    final raw = _stripTomlComment(lines[i]).trim();
    i++;
    if (raw.isEmpty) continue;

    if (raw.startsWith('[') && raw.endsWith(']')) {
      final section = raw.substring(1, raw.length - 1).trim();
      if (section.isNotEmpty) {
        final next = root.putIfAbsent(section, () => <String, Object?>{});
        if (next is Map<String, Object?>) current = next;
      }
      continue;
    }

    final eq = raw.indexOf('=');
    if (eq <= 0) continue;
    final key = raw.substring(0, eq).trim();
    var valueText = raw.substring(eq + 1).trim();
    if (key.isEmpty) continue;

    // Collect multi-line arrays (`targets = [\n ... \n]`).
    if (valueText.startsWith('[') && !_hasClosingBracket(valueText)) {
      final buf = StringBuffer(valueText);
      while (i < lines.length) {
        final nextLine = _stripTomlComment(lines[i]).trim();
        i++;
        if (nextLine.isEmpty) continue;
        buf.write(' ');
        buf.write(nextLine);
        if (_hasClosingBracket(buf.toString())) break;
      }
      valueText = buf.toString();
    }

    final parsed = _parseTomlValue(valueText);
    if (key == 'touch_density' && parsed is bool) {
      root['touchDensity'] = parsed;
    } else if (key == 'style' && parsed is String) {
      current[key] = _fromKebabStyle(parsed);
    } else {
      current[key] = parsed;
    }
  }
  return root;
}

String _stripTomlComment(String line) {
  var inQuote = false;
  var escaped = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (escaped) {
      escaped = false;
      continue;
    }
    if (ch == r'\' && inQuote) {
      escaped = true;
      continue;
    }
    if (ch == '"') {
      inQuote = !inQuote;
      continue;
    }
    if (ch == '#' && !inQuote) {
      return line.substring(0, i);
    }
  }
  return line;
}

bool _hasClosingBracket(String text) {
  var inQuote = false;
  var escaped = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (escaped) {
      escaped = false;
      continue;
    }
    if (ch == r'\' && inQuote) {
      escaped = true;
      continue;
    }
    if (ch == '"') {
      inQuote = !inQuote;
      continue;
    }
    if (ch == ']' && !inQuote) return true;
  }
  return false;
}

Object? _parseTomlValue(String raw) {
  if (raw == 'true') return true;
  if (raw == 'false') return false;
  if (raw.startsWith('"') && raw.endsWith('"') && raw.length >= 2) {
    return raw
        .substring(1, raw.length - 1)
        .replaceAll(r'\"', '"')
        .replaceAll(r'\\', r'\');
  }
  if (raw.startsWith('[') && raw.endsWith(']')) {
    final inner = raw.substring(1, raw.length - 1).trim();
    if (inner.isEmpty) return <String>[];
    final items = <Object?>[];
    final buf = StringBuffer();
    var inQuote = false;
    var escaped = false;
    for (var i = 0; i < inner.length; i++) {
      final ch = inner[i];
      if (escaped) {
        buf.write(ch);
        escaped = false;
        continue;
      }
      if (ch == r'\' && inQuote) {
        buf.write(ch);
        escaped = true;
        continue;
      }
      if (ch == '"') {
        inQuote = !inQuote;
        buf.write(ch);
        continue;
      }
      if (ch == ',' && !inQuote) {
        final piece = buf.toString().trim();
        if (piece.isNotEmpty) items.add(_parseTomlValue(piece));
        buf.clear();
        continue;
      }
      buf.write(ch);
    }
    final tail = buf.toString().trim();
    if (tail.isNotEmpty) items.add(_parseTomlValue(tail));
    return items;
  }
  final asInt = int.tryParse(raw);
  if (asInt != null) return asInt;
  final asDouble = double.tryParse(raw);
  if (asDouble != null) return asDouble;
  return raw;
}

String _toKebabStyle(String key) => switch (key) {
  'tonalSpot' => 'tonal-spot',
  'fruitSalad' => 'fruit-salad',
  _ => key,
};

String _fromKebabStyle(String key) => switch (key.trim().toLowerCase()) {
  'tonal-spot' => 'tonalSpot',
  'fruit-salad' => 'fruitSalad',
  final other => other,
};

String _tomlString(String value) {
  final escaped = value.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  return '"$escaped"';
}

String _tomlStringList(List<String> values) =>
    '[${values.map(_tomlString).join(', ')}]';

String _sanitizeHexSeed(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final hex = trimmed.startsWith('#') ? trimmed.substring(1) : trimmed;
  if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) {
    return '#${hex.toUpperCase()}';
  }
  return '';
}

Map<String, Object?> _mapOrEmpty(Object? value) =>
    value is Map<String, Object?> ? value : const {};

bool? _boolOrNull(Object? value) => value is bool ? value : null;

String? _stringOrNull(Object? value) => value is String ? value : null;

String? _nonEmptyString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

double _doubleOr(
  Object? value,
  double fallback, {
  required double min,
  required double max,
}) {
  final num? n = value is num ? value : null;
  if (n == null || n.isNaN || n.isInfinite) return fallback;
  return n.toDouble().clamp(min, max).toDouble();
}

int _intOr(Object? value, int fallback, {required int min, required int max}) {
  final int? n = value is int
      ? value
      : value is num
      ? value.round()
      : null;
  if (n == null) return fallback;
  return n.clamp(min, max);
}

List<String>? _stringListOrNull(Object? value) {
  if (value is! List<Object?>) return null;
  return [
    for (final item in value)
      if (item is String && item.trim().isNotEmpty) item.trim(),
  ];
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
