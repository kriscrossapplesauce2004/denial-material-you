/// Pure-Dart geometry, formatting, and state helpers for Quick Settings so the
/// layout math and user-facing state transitions can be tested without an
/// engine.
library;

import '../color/scheme.dart' show ColorStyle;

/// Exact geometry tokens matching `design/converge.html` (`desk-qs.png`).
abstract final class QsLayoutMetrics {
  /// Floating Quick Settings panel width on desktop.
  static const double panelWidth = 392.0;

  /// Floating Quick Settings panel outer corner radius.
  static const double panelRadius = 28.0;

  /// Horizontal inner padding inside the glass sheet.
  static const double horizontalPadding = 16.0;

  /// Inner content width (`392 - 2 * 16 = 360`).
  static const double contentWidth = panelWidth - horizontalPadding * 2;

  /// Shared spacing across hero columns, stacked pills, and 3x2 toggle grid.
  static const double gap = 10.0;

  /// Height of each stacked connectivity split pill (Wi-Fi / Bluetooth).
  static const double heroTileHeight = 74.0;

  /// Fixed shared height of the 60/40 hero split (`74 * 2 + 10 = 158`).
  static const double heroHeight = heroTileHeight * 2 + gap;

  /// Width of each vertical liquid pill slider (Brightness / Volume).
  static const double heroSliderWidth = 64.0;

  /// Combined width of the two right-hand vertical sliders plus their gap.
  static const double heroSlidersColumnWidth = heroSliderWidth * 2 + gap;

  /// Left connectivity column width inside the 360 px content area (`212 px`,
  /// ~59% of content width).
  static const double heroConnectivityWidth =
      contentWidth - heroSlidersColumnWidth - gap;

  /// Resting corner radius of an inactive connectivity pill.
  static const double heroTileOffRadius = 24.0;

  /// Tightened corner radius of an active connectivity pill.
  static const double heroTileOnRadius = 20.0;

  /// Outer corner radius of the vertical liquid sliders.
  static const double sliderRadius = 24.0;

  /// Height of each tile in the 3x2 Quick Toggle grid.
  static const double gridTileHeight = 84.0;

  /// Corner radius of each Quick Toggle tile.
  static const double gridTileRadius = 20.0;

  /// Columns in the Quick Toggle grid.
  static const int gridColumns = 3;

  /// Rows in the Quick Toggle grid.
  static const int gridRows = 2;

  /// Total tiles in the 3x2 Quick Toggle grid.
  static const int gridTileCount = gridColumns * gridRows;

  /// Corner radius of the embedded media card.
  static const double mediaCardRadius = 20.0;

  /// Size of the rounded-squircle album artwork inside the media card.
  static const double mediaArtSize = 56.0;

  /// Corner radius of the rounded-squircle album artwork.
  static const double mediaArtRadius = 12.0;

  /// Fraction of [contentWidth] occupied by the left connectivity column.
  static double get heroConnectivityRatio =>
      heroConnectivityWidth / contentWidth;

  /// Fraction of [contentWidth] occupied by the two right sliders (with gap).
  static double get heroSlidersRatio => heroSlidersColumnWidth / contentWidth;
}

/// Top-left header readout (battery percentage or desktop power profile).
final class QsHeaderStatus {
  const QsHeaderStatus({
    required this.headline,
    required this.subtitle,
    required this.isLowBattery,
    required this.hasBattery,
  });

  final String headline;
  final String subtitle;
  final bool isLowBattery;
  final bool hasBattery;

  @override
  bool operator ==(Object other) =>
      other is QsHeaderStatus &&
      other.headline == headline &&
      other.subtitle == subtitle &&
      other.isLowBattery == isLowBattery &&
      other.hasBattery == hasBattery;

  @override
  int get hashCode => Object.hash(headline, subtitle, isLowBattery, hasBattery);
}

/// Formats the Quick Settings header readout from real battery and power
/// profile telemetry, falling back cleanly on desktops without a battery.
QsHeaderStatus formatQsHeaderStatus({
  required int? batteryCapacity,
  required bool batteryCharging,
  String? powerProfile,
  int? chargeWatts,
  String percentSign = '%',
}) {
  if (batteryCapacity != null) {
    final pct = batteryCapacity.clamp(0, 100);
    final isLow = !batteryCharging && pct < 15;
    final String subtitle;
    if (isLow) {
      subtitle = 'Low battery';
    } else if (batteryCharging) {
      subtitle = chargeWatts != null && chargeWatts > 0
          ? 'Charging · $chargeWatts W'
          : 'Charging';
    } else if (pct >= 99) {
      subtitle = 'Plugged in';
    } else if (powerProfile == 'power-save') {
      subtitle = 'Battery saver';
    } else if (powerProfile == 'performance') {
      subtitle = 'Performance mode';
    } else {
      subtitle = 'On battery';
    }
    return QsHeaderStatus(
      headline: '$pct$percentSign',
      subtitle: subtitle,
      isLowBattery: isLow,
      hasBattery: true,
    );
  }

  final profileLabel = switch (powerProfile) {
    'power-save' => 'Power saver',
    'performance' => 'Performance',
    'balanced' => 'Balanced',
    _ => 'Plugged in',
  };
  return QsHeaderStatus(
    headline: 'Desktop',
    subtitle: profileLabel,
    isLowBattery: false,
    hasBattery: false,
  );
}

/// Formats the subtitle for the hero Wi-Fi split pill.
String formatWifiSubtitle({
  required bool deviceAvailable,
  required bool wirelessEnabled,
  String? connectedSsid,
  bool busy = false,
}) {
  if (busy) return 'Working…';
  if (!deviceAvailable) return 'Unavailable';
  if (!wirelessEnabled) return 'Off';
  final ssid = connectedSsid?.trim() ?? '';
  return ssid.isEmpty ? 'Not connected' : ssid;
}

/// Formats the subtitle for the hero Bluetooth split pill.
String formatBluetoothSubtitle({
  required bool available,
  required bool powered,
  List<String> connectedNames = const [],
  bool busy = false,
}) {
  if (busy) return 'Working…';
  if (!available) return 'Unavailable';
  if (!powered) return 'Off';
  final names = [
    for (final name in connectedNames)
      if (name.trim().isNotEmpty) name.trim(),
  ];
  if (names.isEmpty) return 'On';
  if (names.length == 1) return names.first;
  return '${names.first} +${names.length - 1}';
}

/// Remembers the last non-zero volume level so tapping the bottom volume icon
/// cleanly toggles mute and restores the prior listening level.
final class QsVolumeMuteMemory {
  QsVolumeMuteMemory({double fallback = 0.5})
    : _lastNonZero = fallback.clamp(0.1, 1.0).toDouble();

  static const double muteThreshold = 0.01;
  double _lastNonZero;

  double get remembered => _lastNonZero;

  /// Records any live non-zero volume changes from dragging or hardware keys.
  void observe(double volume) {
    if (volume > muteThreshold) {
      _lastNonZero = volume.clamp(0.1, 1.0).toDouble();
    }
  }

  /// Returns the target volume for a mute-button tap.
  double toggleTarget(double currentVolume) {
    if (currentVolume > muteThreshold) {
      _lastNonZero = currentVolume.clamp(0.1, 1.0).toDouble();
      return 0.0;
    }
    return _lastNonZero;
  }
}

/// Inline power bar actions shown when the header Power button expands.
enum QsPowerChoice {
  lock('Lock', false),
  logout('Log out', true),
  suspend('Suspend', false),
  reboot('Restart', true),
  powerOff('Shut down', true);

  const QsPowerChoice(this.label, this.alwaysConfirm);

  final String label;

  /// Destructive actions always present an inline `ButtonM3E` confirmation
  /// step so a single tap never abruptly restarts or powers off the desktop.
  final bool alwaysConfirm;

  String get confirmPrompt => switch (this) {
    lock => 'Lock screen now?',
    logout => 'Log out now? Open apps will close.',
    suspend => 'Suspend this device now?',
    reboot => 'Restart now? Open apps will close.',
    powerOff => 'Shut down now? Open apps will close.',
  };
}

/// Concise 1-line labels for the inline Quick Settings style picker chips.
String qsColorStyleLabel(ColorStyle style) => switch (style) {
  ColorStyle.tonalSpot => 'Tonal Spot',
  ColorStyle.vibrant => 'Vibrant',
  ColorStyle.expressive => 'Expressive',
  ColorStyle.content => 'Content',
  ColorStyle.fidelity => 'Fidelity',
  ColorStyle.monochrome => 'Monochrome',
  ColorStyle.neutral => 'Muted',
  ColorStyle.rainbow => 'Rainbow',
  ColorStyle.fruitSalad => 'Fruit Salad',
};

/// Ordered style list for the inline Quick Settings appearance picker,
/// placing the 6 core Converge variants first.
const List<ColorStyle> qsOrderedColorStyles = [
  ColorStyle.tonalSpot,
  ColorStyle.vibrant,
  ColorStyle.expressive,
  ColorStyle.content,
  ColorStyle.fidelity,
  ColorStyle.monochrome,
  ColorStyle.neutral,
  ColorStyle.rainbow,
  ColorStyle.fruitSalad,
];

/// Normalizes media playback progress into `[0.0, 1.0]`.
double normalizeMediaProgress(Duration position, Duration length) {
  if (length <= Duration.zero) return 0.0;
  return (position.inMilliseconds / length.inMilliseconds)
      .clamp(0.0, 1.0)
      .toDouble();
}

/// Pure-Dart geometry snapshot for the converged Phone Two-Step Accordion
/// (`E` in `0.0..1.0`), guaranteeing zero vertical overlap between Hero,
/// 3x2 Toggle Grid, and Media Card and zero `< 0.86` squashing at every `E`.
final class QsTwoStepLayout {
  const QsTwoStepLayout({
    required this.expansion,
    required this.heroTop,
    required this.heroHeight,
    required this.togglesTop,
    required this.togglesHeight,
    required this.togglesScale,
    required this.mediaTop,
    required this.mediaHeight,
    required this.totalHeight,
  });

  final double expansion;
  final double heroTop;
  final double heroHeight;
  final double togglesTop;
  final double togglesHeight;
  final double togglesScale;
  final double mediaTop;
  final double mediaHeight;
  final double totalHeight;

  double get heroBottom => heroTop + heroHeight;
  double get togglesBottom => togglesTop + togglesHeight;
  double get mediaBottom => mediaTop + mediaHeight;

  /// True when every section sits strictly below the previous section.
  bool get hasZeroOverlap =>
      togglesTop >= heroBottom - 0.001 && mediaTop >= togglesBottom - 0.001;
}

/// Computes exact vertical rects and toggle scale for the Phone Two-Step
/// Accordion at expansion [e] (`0.0` compact -> `1.0` expanded).
QsTwoStepLayout computeTwoStepAccordionLayout(
  double e, {
  double headerHeight = 56.0,
  double mediaHeight = 112.0,
  double gap = QsLayoutMetrics.gap,
}) {
  final t = e.clamp(0.0, 1.0).toDouble();
  final heroTop = headerHeight + gap;
  // Compact hero sits at 90% height and expands smoothly to 100%.
  final heroHeight = QsLayoutMetrics.heroHeight * (0.90 + 0.10 * t);

  const fullTogglesHeight =
      QsLayoutMetrics.gridTileHeight * QsLayoutMetrics.gridRows +
      QsLayoutMetrics.gap;
  final togglesTop = heroTop + heroHeight + (t > 0.01 ? gap * t : 0.0);
  final togglesHeight = fullTogglesHeight * t;
  // Never squashes below 0.86 per ROADMAP §7.1 / §8.1.
  final togglesScale = 0.86 + 0.14 * t;

  final mediaTop = togglesTop + togglesHeight + gap;
  final totalHeight =
      mediaTop + mediaHeight + QsLayoutMetrics.horizontalPadding;

  return QsTwoStepLayout(
    expansion: t,
    heroTop: heroTop,
    heroHeight: heroHeight,
    togglesTop: togglesTop,
    togglesHeight: togglesHeight,
    togglesScale: togglesScale,
    mediaTop: mediaTop,
    mediaHeight: mediaHeight,
    totalHeight: totalHeight,
  );
}

/// Pure-Dart `12 Hz` rate-limiting coalescer for hardware DDC/CI brightness
/// drags so the vertical `LiquidSlider` stays butter-smooth at 120/144 Hz.
final class DdcBrightnessCoalescer {
  DdcBrightnessCoalescer({this.minInterval = const Duration(milliseconds: 83)});

  final Duration minInterval;
  DateTime? _lastSentAt;
  double? _pendingLevel;

  double? get pendingLevel => _pendingLevel;

  /// Records a drag update at [now]. Returns the brightness level to dispatch
  /// immediately if the `12 Hz` window elapsed, or `null` if coalesced.
  double? submit(double level, DateTime now) {
    final clamped = level.clamp(0.0, 1.0).toDouble();
    final last = _lastSentAt;
    if (last == null || now.difference(last) >= minInterval) {
      _lastSentAt = now;
      _pendingLevel = null;
      return clamped;
    }
    _pendingLevel = clamped;
    return null;
  }

  /// Flushes any trailing coalesced value (on drag end or timer tick).
  double? flush(DateTime now) {
    final value = _pendingLevel;
    if (value == null) return null;
    _lastSentAt = now;
    _pendingLevel = null;
    return value;
  }
}
