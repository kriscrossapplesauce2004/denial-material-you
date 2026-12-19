/// Pure-Dart geometry, formatting, and state helpers for Quick Settings so the
/// layout math and user-facing state transitions can be tested without an
/// engine.
library;

import '../color/scheme.dart' show ColorStyle;
import '../preferences_model.dart' show DenialQuickTiles;

/// Geometry measured from the reference desktop's Quick Settings panel: a
/// solid 408 px sheet, two level rows, the paired radio tiles and a strict
/// 4-column grid of pill tiles. Tiles never change shape when switched on.
abstract final class QsLayoutMetrics {
  /// Floating Quick Settings panel width on desktop.
  static const double panelWidth = 408.0;

  /// Floating Quick Settings panel outer corner radius.
  static const double panelRadius = 32.0;

  /// Horizontal inner padding.
  static const double horizontalPadding = 18.0;

  /// Inner content width (`408 - 2 * 18 = 372`).
  static const double contentWidth = panelWidth - horizontalPadding * 2;

  /// Gap between tiles, in both directions.
  static const double gap = 9;
  static const double sectionGap = 14;
  static const double gridGap = gap;

  /// Height of the header row (edit, settings, power).
  static const double headerHeight = 40;

  /// A level row: a 34 px track with a 42 px thumb standing clear of it.
  static const double sliderHeight = 44;
  static const double sliderTrackHeight = 34;
  static const double sliderRowGap = 8;

  /// The round button beside each level row (theme, sound output).
  static const double roundButtonSize = sliderTrackHeight;

  static const double heroTileHeight = 60;
  static const double heroHeight =
      2 * sliderHeight + sliderRowGap + sectionGap + heroTileHeight;
  static const double sliderRadius = 12;
  static const double gridTileHeight = 60;
  static const double compactTileHeight = gridTileHeight;

  /// Icon container inside a wide tile: a circle while off, a rounded square
  /// while on.
  static const double iconChipSize = 44;
  static const double iconChipOnRadius = 14;

  /// Radius for expanded controls and detail cards.
  static const double gridTileRadius = 18.0;

  /// Columns in the tile grid; compact tiles span 1 and wide tiles span 2.
  static const int gridColumns = 4;

  /// Corner radius of the embedded media card.
  static const double mediaCardRadius = 20.0;

  /// Size of the rounded-squircle album artwork inside the media card.
  static const double mediaArtSize = 48.0;

  /// Corner radius of the rounded-squircle album artwork.
  static const double mediaArtRadius = 12.0;
}

/// A single placed tile inside a Quick Settings row.
final class QsTilePlacement {
  const QsTilePlacement({required this.key, required this.span});

  final String key;

  /// Columns taken in the 4-column grid (`1` compact, `2` wide).
  final int span;

  @override
  bool operator ==(Object other) =>
      other is QsTilePlacement && other.key == key && other.span == span;

  @override
  int get hashCode => Object.hash(key, span);
}

/// A row produced by [packQsTileRows].
final class QsPackedRow {
  const QsPackedRow({required this.tiles, required this.allCompact});

  final List<QsTilePlacement> tiles;
  final bool allCompact;

  int get totalSpan => tiles.fold(0, (sum, tile) => sum + tile.span);

  /// Compact tiles are always icon-only, whatever else shares the row.
  bool get renderCompact => allCompact;
}

/// Packs ordered tile keys into rows of [QsLayoutMetrics.gridColumns]
/// columns. Wide tiles take two columns, compact tiles one. Rows fill left to
/// right in order; a short last row stays left-aligned on the same grid
/// (cells never stretch to fill it).
List<QsPackedRow> packQsTileRows(
  List<String> keys,
  Iterable<String> compactKeys,
) {
  final compact = compactKeys is Set<String>
      ? compactKeys
      : compactKeys.toSet();
  final rows = <List<QsTilePlacement>>[];
  var current = <QsTilePlacement>[];
  var used = 0;

  for (final key in keys) {
    final span = compact.contains(key) ? 1 : 2;
    if (current.isNotEmpty && used + span > QsLayoutMetrics.gridColumns) {
      rows.add(current);
      current = <QsTilePlacement>[];
      used = 0;
    }
    current.add(QsTilePlacement(key: key, span: span));
    used += span;
  }
  if (current.isNotEmpty) rows.add(current);

  return [
    for (final row in rows)
      QsPackedRow(
        tiles: List.unmodifiable(row),
        allCompact: row.every((t) => t.span == 1),
      ),
  ];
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
  logout('Sign out', true),
  suspend('Sleep', false),
  reboot('Restart', true),
  powerOff('Shut down', true);

  const QsPowerChoice(this.label, this.alwaysConfirm);

  final String label;

  /// Actions that end the session take a second click in the power menu.
  final bool alwaysConfirm;

  String get confirmPrompt => switch (this) {
    lock => 'Lock screen now?',
    logout => 'Sign out now? Open apps will close.',
    suspend => 'Sleep now?',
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
/// 2x2 Toggle Grid, and Media Card and zero `< 0.86` squashing at every `E`.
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
  List<String> tiles = const [],
  List<String> compact = const [],
  double gap = QsLayoutMetrics.gap,
}) {
  final t = e.clamp(0.0, 1.0).toDouble();
  final heroTop = headerHeight + gap;
  // Compact hero sits at 90% height and expands smoothly to 100%.
  final heroHeight = QsLayoutMetrics.heroHeight * (0.90 + 0.10 * t);

  // Match the balanced row packer so layout height always equals rendered rows.
  final rows = packQsTileRows(tiles, compact);
  final fullTogglesHeight = rows.isEmpty
      ? 0.0
      : rows.fold<double>(
              0.0,
              (sum, row) =>
                  sum +
                  (row.renderCompact
                      ? QsLayoutMetrics.compactTileHeight
                      : QsLayoutMetrics.gridTileHeight),
            ) +
            QsLayoutMetrics.gridGap * (rows.length - 1);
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

/// Headings of the Edit tiles page for Denial's own tiles, in order. Tiles
/// from plugins follow under their own heading.
const qsTileSections = <(String, List<String>)>[
  (
    'Connectivity',
    [DenialQuickTiles.mobileData, DenialQuickTiles.airplaneMode],
  ),
  (
    'Utilities',
    [
      DenialQuickTiles.dnd,
      DenialQuickTiles.powerProfile,
      DenialQuickTiles.screenRecording,
      DenialQuickTiles.flashlight,
      DenialQuickTiles.autoRotate,
    ],
  ),
];

/// The user's tiles completed with the [available] ones they have not placed
/// or hidden yet. Saved tiles that are unavailable now keep their place in
/// [order]. New tiles start compact, except mobile data, which is wide in
/// Denial too.
({List<String> order, Set<String> compact}) resolveQsTiles({
  required List<String> saved,
  required List<String> compact,
  required List<String> hidden,
  required List<String> available,
}) {
  final added = [
    for (final id in available)
      if (!saved.contains(id) && !hidden.contains(id)) id,
  ];
  return (
    order: [
      for (final id in saved)
        if (!hidden.contains(id)) id,
      ...added,
    ],
    compact: {
      ...compact,
      for (final id in added)
        if (id != DenialQuickTiles.mobileData) id,
    },
  );
}

/// Moves [key] onto [target]'s place in [order]: dropped on a later tile it
/// lands after it, on an earlier tile before it. Unknown keys leave the
/// order as it was.
List<String> moveQsTile(List<String> order, String key, String target) {
  final from = order.indexOf(key);
  final to = order.indexOf(target);
  if (from < 0 || to < 0 || from == to) return List.of(order);
  return List.of(order)
    ..removeAt(from)
    ..insert(to, key);
}
