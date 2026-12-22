/// Plugin preferences as plain data, free of Flutter so it can be tested.
///
/// Covers the full `material-you.toml` schema (§2.2) while cleanly migrating
/// legacy `denial_material_you.json` keys.
library;

import 'bar/shelf_components_math.dart';
import 'color/scheme.dart';

export 'bar/shelf_components_math.dart'
    show
        ShelfZone,
        ShelfZones,
        allShelfComponentIds,
        defaultZoneForComponent,
        deriveShelfZonesFromLegacy,
        insertShelfComponentInZone,
        moveShelfComponent,
        removeShelfComponentInZone,
        repeatableShelfComponents,
        sanitizeShelfZones,
        shelfZonePresets;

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

/// Denial's own quick settings tiles, under the IDs its stock shell saves.
/// `qs_test.dart` compares this list with the installed stock shell.
abstract final class DenialQuickTiles {
  static const wifi = 'builtin:wifi';
  static const bluetooth = 'builtin:bluetooth';
  static const mobileData = 'builtin:mobile_data';
  static const powerProfile = 'builtin:power_profile';
  static const dnd = 'builtin:dnd';
  static const autoRotate = 'builtin:auto_rotate';
  static const screenRecording = 'builtin:screen_recording';
  static const airplaneMode = 'builtin:airplane_mode';
  static const flashlight = 'builtin:flashlight';
  static const media = 'builtin:media';

  /// The tiles of the grid, in stock order.
  static const grid = [
    wifi,
    bluetooth,
    mobileData,
    powerProfile,
    dnd,
    autoRotate,
    screenRecording,
    airplaneMode,
    flashlight,
    media,
  ];

  /// Always in the panel, above the grid.
  static const fixed = {'builtin:brightness', 'builtin:volume'};

  /// Not offered. Desktop view, trigger points and saturation use state only
  /// the stock shell can reach.
  static const notOffered = {
    'builtin:desktop_mode',
    'builtin:trigger_points',
    'builtin:saturation',
  };
}

/// Tile keys from before the grid used Denial's IDs. Null ones are gone.
const _oldTileKeys = <String, String?>{
  'dnd': DenialQuickTiles.dnd,
  'power': DenialQuickTiles.powerProfile,
  'record': DenialQuickTiles.screenRecording,
  'screenshot': null,
  'touch': null,
  'sound': null,
  'appearance': null,
  'desktop': null,
  'search': null,
  'lock': null,
  'dark': null,
};

List<String> _readTiles(Object? input) => List.unmodifiable({
  for (final key in _stringListOrNull(input) ?? const <String>[])
    if (_oldTileKeys.containsKey(key)) ?_oldTileKeys[key] else key,
});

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
    this.shelfAlignment = 'center',
    this.shelfIconSize = 'default',
    this.shelfShowPhone = true,
    this.shelfShowWorkspaces = true,
    this.shelfIconSpacing = 'normal',
    this.shelfIconShape = 'circle',
    this.shelfIndicatorStyle = 'dash',
    this.shelfLauncherStyle = 'pill',
    this.shelfShowLauncher = true,
    this.shelfShowDivider = true,
    this.shelfShowLabels = false,
    this.shelfShowBadges = true,
    this.shelfShowClock = false,
    this.shelfShowDesktop = false,
    this.shelfAutoHide = 'never',
    this.shelfHoverEffect = 'scale',
    this.shelfLaunchAnimation = 'bounce',
    this.shelfMotionPreset = 'fluid',
    this.shelfClickAction = 'toggle',
    this.shelfScrollAction = 'cycle',
    this.shelfLeft = const <String>[],
    this.shelfCenter = ShelfZones.defaultShelfCenterItems,
    this.shelfRight = const <String>[],
    // [quick_settings]
    this.quickTiles = const [],
    this.compactTiles = const [],
    this.hiddenTiles = const [],
    this.hiddenPills = const [],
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
    // [assistant]
    this.assistant = 'off',
    this.assistantModel = '',
    this.assistantUrl = '',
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
    final assistant = _mapOrEmpty(json['assistant']);
    final desktop = _mapOrEmpty(json['desktop']);
    final windowing = _mapOrEmpty(json['windowing']);
    final sync = _mapOrEmpty(json['sync']);
    final cursor = _mapOrEmpty(json['cursor']);

    final rawLayout =
        _stringOrNull(windowing['default_tile_layout']) ??
        _stringOrNull(json['defaultTileLayout']) ??
        'mosaic';
    final layout = validTileLayouts.contains(rawLayout) ? rawLayout : 'mosaic';

    final alignment = _oneOf(
      _stringOrNull(bar['shelf_alignment']) ??
          _stringOrNull(json['shelfAlignment']),
      shelfAlignments,
    );
    final showLauncher =
        _boolOrNull(bar['shelf_show_launcher']) ??
        _boolOrNull(json['shelfShowLauncher']) ??
        true;
    final showPhone =
        _boolOrNull(bar['shelf_show_phone']) ??
        _boolOrNull(json['shelfShowPhone']) ??
        true;
    final showWorkspaces =
        _boolOrNull(bar['shelf_show_workspaces']) ??
        _boolOrNull(json['shelfShowWorkspaces']) ??
        true;
    final showClock =
        _boolOrNull(bar['shelf_show_clock']) ??
        _boolOrNull(json['shelfShowClock']) ??
        false;
    final showDesktop =
        _boolOrNull(bar['shelf_show_desktop']) ??
        _boolOrNull(json['shelfShowDesktop']) ??
        false;

    final rawLeft =
        _stringListOrNull(bar['shelf_left']) ??
        _stringListOrNull(json['shelfLeft']);
    final rawCenter =
        _stringListOrNull(bar['shelf_center']) ??
        _stringListOrNull(json['shelfCenter']);
    final rawRight =
        _stringListOrNull(bar['shelf_right']) ??
        _stringListOrNull(json['shelfRight']);
    final hasExplicitZones =
        rawLeft != null || rawCenter != null || rawRight != null;
    final zones = hasExplicitZones
        ? sanitizeShelfZones(
            left: rawLeft ?? const [],
            center: rawCenter ?? const [],
            right: rawRight ?? const [],
          )
        : deriveShelfZonesFromLegacy(
            alignment: alignment,
            showLauncher: showLauncher,
            showPhone: showPhone,
            showWorkspaces: showWorkspaces,
            showClock: showClock,
            showDesktop: showDesktop,
          );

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
      shelfAlignment: alignment,
      shelfIconSize: _oneOf(
        _stringOrNull(bar['shelf_icon_size']) ??
            _stringOrNull(json['shelfIconSize']),
        shelfIconSizes,
      ),
      shelfShowPhone: showPhone,
      shelfShowWorkspaces: showWorkspaces,
      shelfIconSpacing: _oneOf(
        _stringOrNull(bar['shelf_icon_spacing']) ??
            _stringOrNull(json['shelfIconSpacing']),
        shelfIconSpacings,
      ),
      shelfIconShape: _oneOf(
        _stringOrNull(bar['shelf_icon_shape']) ??
            _stringOrNull(json['shelfIconShape']),
        shelfIconShapes,
      ),
      shelfIndicatorStyle: _oneOf(
        _stringOrNull(bar['shelf_indicator_style']) ??
            _stringOrNull(json['shelfIndicatorStyle']),
        shelfIndicatorStyles,
      ),
      shelfLauncherStyle: _oneOf(
        _stringOrNull(bar['shelf_launcher_style']) ??
            _stringOrNull(json['shelfLauncherStyle']),
        shelfLauncherStyles,
      ),
      shelfShowLauncher: showLauncher,
      shelfShowDivider:
          _boolOrNull(bar['shelf_show_divider']) ??
          _boolOrNull(json['shelfShowDivider']) ??
          true,
      shelfShowLabels:
          _boolOrNull(bar['shelf_show_labels']) ??
          _boolOrNull(json['shelfShowLabels']) ??
          false,
      shelfShowBadges:
          _boolOrNull(bar['shelf_show_badges']) ??
          _boolOrNull(json['shelfShowBadges']) ??
          true,
      shelfShowClock: showClock,
      shelfShowDesktop: showDesktop,
      shelfAutoHide: _oneOf(
        _stringOrNull(bar['shelf_auto_hide']) ??
            _stringOrNull(json['shelfAutoHide']),
        shelfAutoHideModes,
      ),
      shelfHoverEffect: _oneOf(
        _stringOrNull(bar['shelf_hover_effect']) ??
            _stringOrNull(json['shelfHoverEffect']),
        shelfHoverEffects,
      ),
      shelfLaunchAnimation: _oneOf(
        _stringOrNull(bar['shelf_launch_animation']) ??
            _stringOrNull(json['shelfLaunchAnimation']),
        shelfLaunchAnimations,
      ),
      shelfMotionPreset: _oneOf(
        _stringOrNull(bar['shelf_motion_preset']) ??
            _stringOrNull(json['shelfMotionPreset']),
        shelfMotionPresets,
      ),
      shelfClickAction: _oneOf(
        _stringOrNull(bar['shelf_click_action']) ??
            _stringOrNull(json['shelfClickAction']),
        shelfClickActions,
      ),
      shelfScrollAction: _oneOf(
        _stringOrNull(bar['shelf_scroll_action']) ??
            _stringOrNull(json['shelfScrollAction']),
        shelfScrollActions,
      ),
      shelfLeft: zones.left,
      shelfCenter: zones.center,
      shelfRight: zones.right,
      // [quick_settings]
      quickTiles: _readTiles(qs['tiles']),
      compactTiles: _readTiles(qs['compact_tiles']),
      hiddenTiles: _readTiles(qs['hidden_tiles']),
      hiddenPills: _stringListOrNull(bar['hidden_pills']) ?? const [],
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
      // [assistant]
      assistant: _oneOf(
        _stringOrNull(assistant['provider']),
        assistantProviders,
      ),
      assistantModel: _stringOrNull(assistant['model']) ?? '',
      assistantUrl: _stringOrNull(assistant['url']) ?? '',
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

  /// `center`, `start`, or `end`.
  final String shelfAlignment;

  /// `compact`, `small`, `default`, `large`, or `xlarge`.
  final String shelfIconSize;

  /// The phone button after the launcher button.
  final bool shelfShowPhone;
  final bool shelfShowWorkspaces;

  /// `tight`, `normal`, `relaxed`, or `airy`.
  final String shelfIconSpacing;

  /// `circle`, `squircle`, `rounded`, `bare`, or `tinted`.
  final String shelfIconShape;

  /// `dash`, `dot`, `pill`, `halo`, or `none`.
  final String shelfIndicatorStyle;

  /// `pill`, `circle`, or `icon`.
  final String shelfLauncherStyle;

  final bool shelfShowLauncher;
  final bool shelfShowDivider;
  final bool shelfShowLabels;
  final bool shelfShowBadges;
  final bool shelfShowClock;
  final bool shelfShowDesktop;

  /// `never`, `auto`, or `intellihide`.
  final String shelfAutoHide;

  /// `scale`, `magnify`, `lift`, `glow`, `tilt`, or `none`.
  final String shelfHoverEffect;

  /// `bounce`, `pulse`, `wiggle`, or `none`.
  final String shelfLaunchAnimation;

  /// `fluid`, `snappy`, `bouncy`, or `reduced`.
  final String shelfMotionPreset;

  /// `toggle`, `cycle`, or `preview`.
  final String shelfClickAction;

  /// `cycle`, `workspace`, or `none`.
  final String shelfScrollAction;

  /// Ordered modular components placed in the left, centre, and right zones of
  /// the edge-to-edge taskbar.
  final List<String> shelfLeft;
  final List<String> shelfCenter;
  final List<String> shelfRight;

  ShelfZones get shelfZones => sanitizeShelfZones(
    left: shelfLeft,
    center: shelfCenter,
    right: shelfRight,
  );

  // [quick_settings]
  /// Tiles in the user's order. Available tiles in neither this list nor
  /// [hiddenTiles] follow it, so new Denial and plugin tiles show up.
  final List<String> quickTiles;
  final List<String> compactTiles;

  final List<String> hiddenTiles;

  /// Kinds of live pills the top bar leaves out, by `LiveKind` name.
  final List<String> hiddenPills;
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

  // [assistant]
  /// Who answers: one of [assistantProviders].
  final String assistant;

  /// The model to ask for, or empty for the usual one.
  final String assistantModel;

  /// Where the local model server is, or empty for Ollama's place.
  final String assistantUrl;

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
    String? shelfAlignment,
    String? shelfIconSize,
    bool? shelfShowPhone,
    bool? shelfShowWorkspaces,
    String? shelfIconSpacing,
    String? shelfIconShape,
    String? shelfIndicatorStyle,
    String? shelfLauncherStyle,
    bool? shelfShowLauncher,
    bool? shelfShowDivider,
    bool? shelfShowLabels,
    bool? shelfShowBadges,
    bool? shelfShowClock,
    bool? shelfShowDesktop,
    String? shelfAutoHide,
    String? shelfHoverEffect,
    String? shelfLaunchAnimation,
    String? shelfMotionPreset,
    String? shelfClickAction,
    String? shelfScrollAction,
    List<String>? shelfLeft,
    List<String>? shelfCenter,
    List<String>? shelfRight,
    ShelfZones? shelfZones,
    List<String>? quickTiles,
    List<String>? compactTiles,
    List<String>? hiddenTiles,
    List<String>? hiddenPills,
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
    String? assistant,
    String? assistantModel,
    String? assistantUrl,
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
    shelfAlignment: shelfAlignment ?? this.shelfAlignment,
    shelfIconSize: shelfIconSize ?? this.shelfIconSize,
    shelfShowPhone: shelfShowPhone ?? this.shelfShowPhone,
    shelfShowWorkspaces: shelfShowWorkspaces ?? this.shelfShowWorkspaces,
    shelfIconSpacing: shelfIconSpacing ?? this.shelfIconSpacing,
    shelfIconShape: shelfIconShape ?? this.shelfIconShape,
    shelfIndicatorStyle: shelfIndicatorStyle ?? this.shelfIndicatorStyle,
    shelfLauncherStyle: shelfLauncherStyle ?? this.shelfLauncherStyle,
    shelfShowLauncher: shelfShowLauncher ?? this.shelfShowLauncher,
    shelfShowDivider: shelfShowDivider ?? this.shelfShowDivider,
    shelfShowLabels: shelfShowLabels ?? this.shelfShowLabels,
    shelfShowBadges: shelfShowBadges ?? this.shelfShowBadges,
    shelfShowClock: shelfShowClock ?? this.shelfShowClock,
    shelfShowDesktop: shelfShowDesktop ?? this.shelfShowDesktop,
    shelfAutoHide: shelfAutoHide ?? this.shelfAutoHide,
    shelfHoverEffect: shelfHoverEffect ?? this.shelfHoverEffect,
    shelfLaunchAnimation: shelfLaunchAnimation ?? this.shelfLaunchAnimation,
    shelfMotionPreset: shelfMotionPreset ?? this.shelfMotionPreset,
    shelfClickAction: shelfClickAction ?? this.shelfClickAction,
    shelfScrollAction: shelfScrollAction ?? this.shelfScrollAction,
    shelfLeft: shelfZones?.left ?? shelfLeft ?? this.shelfLeft,
    shelfCenter: shelfZones?.center ?? shelfCenter ?? this.shelfCenter,
    shelfRight: shelfZones?.right ?? shelfRight ?? this.shelfRight,
    quickTiles: quickTiles ?? this.quickTiles,
    compactTiles: compactTiles ?? this.compactTiles,
    hiddenTiles: hiddenTiles ?? this.hiddenTiles,
    hiddenPills: hiddenPills ?? this.hiddenPills,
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
    assistant: assistant ?? this.assistant,
    assistantModel: assistantModel ?? this.assistantModel,
    assistantUrl: assistantUrl ?? this.assistantUrl,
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
        'shelf_alignment': shelfAlignment,
        'shelf_icon_size': shelfIconSize,
        'shelf_show_phone': shelfShowPhone,
        'shelf_show_workspaces': shelfShowWorkspaces,
        'shelf_icon_spacing': shelfIconSpacing,
        'shelf_icon_shape': shelfIconShape,
        'shelf_indicator_style': shelfIndicatorStyle,
        'shelf_launcher_style': shelfLauncherStyle,
        'shelf_show_launcher': shelfShowLauncher,
        'shelf_show_divider': shelfShowDivider,
        'shelf_show_labels': shelfShowLabels,
        'shelf_show_badges': shelfShowBadges,
        'shelf_show_clock': shelfShowClock,
        'hidden_pills': hiddenPills,
        'shelf_show_desktop': shelfShowDesktop,
        'shelf_auto_hide': shelfAutoHide,
        'shelf_hover_effect': shelfHoverEffect,
        'shelf_launch_animation': shelfLaunchAnimation,
        'shelf_motion_preset': shelfMotionPreset,
        'shelf_click_action': shelfClickAction,
        'shelf_scroll_action': shelfScrollAction,
        'shelf_left': shelfLeft,
        'shelf_center': shelfCenter,
        'shelf_right': shelfRight,
      },
      'quick_settings': {
        'tiles': quickTiles,
        'compact_tiles': compactTiles,
        'hidden_tiles': hiddenTiles,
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
      'assistant': {
        'provider': assistant,
        'model': assistantModel,
        'url': assistantUrl,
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
      ..writeln('shelf_alignment = "$shelfAlignment"')
      ..writeln('shelf_icon_size = "$shelfIconSize"')
      ..writeln('shelf_show_phone = $shelfShowPhone')
      ..writeln('shelf_show_workspaces = $shelfShowWorkspaces')
      ..writeln('shelf_icon_spacing = "$shelfIconSpacing"')
      ..writeln('shelf_icon_shape = "$shelfIconShape"')
      ..writeln('shelf_indicator_style = "$shelfIndicatorStyle"')
      ..writeln('shelf_launcher_style = "$shelfLauncherStyle"')
      ..writeln('shelf_show_launcher = $shelfShowLauncher')
      ..writeln('shelf_show_divider = $shelfShowDivider')
      ..writeln('shelf_show_labels = $shelfShowLabels')
      ..writeln('shelf_show_badges = $shelfShowBadges')
      ..writeln('shelf_show_clock = $shelfShowClock')
      ..writeln('hidden_pills = ${_tomlStringList(hiddenPills)}')
      ..writeln('shelf_show_desktop = $shelfShowDesktop')
      ..writeln('shelf_auto_hide = "$shelfAutoHide"')
      ..writeln('shelf_hover_effect = "$shelfHoverEffect"')
      ..writeln('shelf_launch_animation = "$shelfLaunchAnimation"')
      ..writeln('shelf_motion_preset = "$shelfMotionPreset"')
      ..writeln('shelf_click_action = "$shelfClickAction"')
      ..writeln('shelf_scroll_action = "$shelfScrollAction"')
      ..writeln('shelf_left = ${_tomlStringList(shelfLeft)}')
      ..writeln('shelf_center = ${_tomlStringList(shelfCenter)}')
      ..writeln('shelf_right = ${_tomlStringList(shelfRight)}')
      ..writeln()
      ..writeln('[quick_settings]')
      ..writeln('tiles = ${_tomlStringList(quickTiles)}')
      ..writeln('compact_tiles = ${_tomlStringList(compactTiles)}')
      ..writeln('hidden_tiles = ${_tomlStringList(hiddenTiles)}')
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
      ..writeln('[assistant]')
      ..writeln('provider = ${_tomlString(assistant)}')
      ..writeln('model = ${_tomlString(assistantModel)}')
      ..writeln('url = ${_tomlString(assistantUrl)}')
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
      other.shelfAlignment == shelfAlignment &&
      other.shelfIconSize == shelfIconSize &&
      other.shelfShowPhone == shelfShowPhone &&
      other.shelfShowWorkspaces == shelfShowWorkspaces &&
      other.shelfIconSpacing == shelfIconSpacing &&
      other.shelfIconShape == shelfIconShape &&
      other.shelfIndicatorStyle == shelfIndicatorStyle &&
      other.shelfLauncherStyle == shelfLauncherStyle &&
      other.shelfShowLauncher == shelfShowLauncher &&
      other.shelfShowDivider == shelfShowDivider &&
      other.shelfShowLabels == shelfShowLabels &&
      other.shelfShowBadges == shelfShowBadges &&
      other.shelfShowClock == shelfShowClock &&
      other.shelfShowDesktop == shelfShowDesktop &&
      other.shelfAutoHide == shelfAutoHide &&
      other.shelfHoverEffect == shelfHoverEffect &&
      other.shelfLaunchAnimation == shelfLaunchAnimation &&
      other.shelfMotionPreset == shelfMotionPreset &&
      other.shelfClickAction == shelfClickAction &&
      other.shelfScrollAction == shelfScrollAction &&
      _sameList(other.shelfLeft, shelfLeft) &&
      _sameList(other.shelfCenter, shelfCenter) &&
      _sameList(other.shelfRight, shelfRight) &&
      _sameList(other.quickTiles, quickTiles) &&
      _sameList(other.compactTiles, compactTiles) &&
      _sameList(other.hiddenTiles, hiddenTiles) &&
      _sameList(other.hiddenPills, hiddenPills) &&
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
      other.assistant == assistant &&
      other.assistantModel == assistantModel &&
      other.assistantUrl == assistantUrl &&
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
    shelfAlignment,
    shelfIconSize,
    shelfShowPhone,
    shelfShowWorkspaces,
    shelfIconSpacing,
    shelfIconShape,
    shelfIndicatorStyle,
    shelfLauncherStyle,
    shelfShowLauncher,
    shelfShowDivider,
    shelfShowLabels,
    shelfShowBadges,
    shelfShowClock,
    shelfShowDesktop,
    shelfAutoHide,
    shelfHoverEffect,
    shelfLaunchAnimation,
    shelfMotionPreset,
    shelfClickAction,
    shelfScrollAction,
    Object.hashAll(shelfLeft),
    Object.hashAll(shelfCenter),
    Object.hashAll(shelfRight),
    Object.hashAll(quickTiles),
    Object.hashAll(compactTiles),
    Object.hashAll(hiddenTiles),
    Object.hashAll(hiddenPills),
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
    assistant,
    assistantModel,
    assistantUrl,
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

/// Allowed `[bar] shelf_alignment` values; the first is the default.
const shelfAlignments = <String>['center', 'start', 'end'];

/// Allowed `[bar] shelf_icon_size` values; the first is the default.
const shelfIconSizes = <String>[
  'default',
  'compact',
  'small',
  'large',
  'xlarge',
];

/// Allowed `[bar] shelf_icon_spacing` values; the first is the default.
const shelfIconSpacings = <String>['normal', 'tight', 'relaxed', 'airy'];

/// Allowed `[bar] shelf_icon_shape` values; the first is the default.
const shelfIconShapes = <String>[
  'circle',
  'squircle',
  'rounded',
  'bare',
  'tinted',
];

/// Allowed `[bar] shelf_indicator_style` values; the first is the default.
const shelfIndicatorStyles = <String>['dash', 'dot', 'pill', 'halo', 'none'];

/// Allowed `[bar] shelf_launcher_style` values; the first is the default.
const shelfLauncherStyles = <String>['pill', 'circle', 'icon'];

/// Allowed `[bar] shelf_auto_hide` values; the first is the default.
const shelfAutoHideModes = <String>['never', 'auto', 'intellihide'];

/// Allowed `[bar] shelf_hover_effect` values; the first is the default.
const shelfHoverEffects = <String>[
  'scale',
  'magnify',
  'lift',
  'glow',
  'tilt',
  'none',
];

/// Allowed `[bar] shelf_launch_animation` values; the first is the default.
const shelfLaunchAnimations = <String>['bounce', 'pulse', 'wiggle', 'none'];

/// Allowed `[bar] shelf_motion_preset` values; the first is the default.
const shelfMotionPresets = <String>['fluid', 'snappy', 'bouncy', 'reduced'];

/// Allowed `[bar] shelf_click_action` values; the first is the default.
const shelfClickActions = <String>['toggle', 'cycle', 'preview'];

/// Allowed `[bar] shelf_scroll_action` values; the first is the default.
const shelfScrollActions = <String>['cycle', 'workspace', 'none'];
const assistantProviders = <String>['off', 'claude-code', 'claude', 'local'];

String _oneOf(String? value, List<String> allowed) =>
    allowed.contains(value) ? value! : allowed.first;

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
