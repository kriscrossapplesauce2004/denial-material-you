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

  static const double sliderRadius = 12;
  static const double gridTileHeight = 60;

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

/// The sizes a tile can have, in cells of the grid.
enum QsTileSize {
  /// Only an icon: a press switches it.
  small(1, 1),

  /// The icon switches, the name opens the page.
  wide(2, 1),

  /// Only for what is a widget by itself, such as the player.
  large(2, 2);

  const QsTileSize(this.columns, this.rows);

  final int columns;
  final int rows;

  /// The size a switch goes to from this one; it has only the first two.
  QsTileSize get other => this == small ? wide : small;
}

typedef QsTilePlace = ({String key, int column, int row, QsTileSize size});

/// Puts tiles in a grid of [QsLayoutMetrics.gridColumns] columns, each in the
/// first gap it fits, so small ones fill up the space beside a large one.
List<QsTilePlace> placeQsTiles(
  List<String> keys,
  QsTileSize Function(String key) sizeOf,
) {
  final used = <(int, int)>{};
  final places = <QsTilePlace>[];
  for (final key in keys) {
    final size = sizeOf(key);
    for (var cell = 0; ; cell++) {
      final row = cell ~/ QsLayoutMetrics.gridColumns;
      final column = cell % QsLayoutMetrics.gridColumns;
      if (column + size.columns > QsLayoutMetrics.gridColumns) continue;
      final cells = [
        for (var r = 0; r < size.rows; r++)
          for (var c = 0; c < size.columns; c++) (column + c, row + r),
      ];
      if (cells.any(used.contains)) continue;
      used.addAll(cells);
      places.add((key: key, column: column, row: row, size: size));
      break;
    }
  }
  return places;
}

/// The height of the grid [places] take.
double qsGridHeight(List<QsTilePlace> places) {
  var rows = 0;
  for (final place in places) {
    final end = place.row + place.size.rows;
    if (end > rows) rows = end;
  }
  return rows == 0 ? 0 : qsTileExtent(rows);
}

/// The height of a tile of [rows] cells.
double qsTileExtent(int rows) =>
    rows * QsLayoutMetrics.gridTileHeight +
    (rows - 1) * QsLayoutMetrics.gridGap;

/// How long the computer has been on: `3 days`, `4 h 20 min`.
String qsUptimeLabel(Duration on) {
  if (on.inDays > 1) return '${on.inDays} days';
  if (on.inHours > 0) {
    final minutes = on.inMinutes % 60;
    return '${on.inHours} h${minutes > 0 ? ' $minutes min' : ''}';
  }
  return '${on.inMinutes} min';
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

/// What the power page offers.
enum QsPowerChoice {
  lock('Lock', false),
  suspend('Sleep', false),
  hibernate('Hibernate', false),
  logout('Sign out', true),
  restartDenial('Restart Denial', true),
  reboot('Restart', true),
  powerOff('Shut down', true);

  const QsPowerChoice(this.label, this.alwaysConfirm);

  final String label;

  /// What ends the session asks first.
  final bool alwaysConfirm;

  String get confirmPrompt => '$label now?';

  /// The word on the button that does it.
  String get verb => this == restartDenial ? 'Restart' : label;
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
    [
      DenialQuickTiles.wifi,
      DenialQuickTiles.bluetooth,
      DenialQuickTiles.mobileData,
      DenialQuickTiles.airplaneMode,
    ],
  ),
  (
    'Utilities',
    [
      DenialQuickTiles.dnd,
      DenialQuickTiles.powerProfile,
      DenialQuickTiles.screenRecording,
      DenialQuickTiles.flashlight,
      DenialQuickTiles.autoRotate,
      DenialQuickTiles.media,
    ],
  ),
];

/// The user's tiles completed with the [available] ones they have not placed
/// or hidden yet. Saved tiles that are unavailable now keep their place in
/// [order]. New tiles start small at the end, except the connections: they are
/// wide, and Wi-Fi and Bluetooth come first. The player follows those. It and
/// the [cards] of plugins are always two by two.
({List<String> order, Map<String, QsTileSize> sizes}) resolveQsTiles({
  required List<String> saved,
  required List<String> compact,
  required List<String> hidden,
  required List<String> available,
  Set<String> cards = const {},
}) {
  const leading = {DenialQuickTiles.wifi, DenialQuickTiles.bluetooth};
  const player = DenialQuickTiles.media;
  final added = [
    for (final id in available)
      if (!saved.contains(id) && !hidden.contains(id)) id,
  ];
  final order = [
    ...added.where(leading.contains),
    for (final id in saved)
      if (!hidden.contains(id)) id,
    ...added.where((id) => !leading.contains(id) && id != player),
  ];
  if (added.contains(player)) {
    order.insert(order.lastIndexWhere(leading.contains) + 1, player);
  }
  return (
    order: order,
    sizes: {
      for (final id in order)
        id: id == player || cards.contains(id)
            ? QsTileSize.large
            : compact.contains(id) ||
                  added.contains(id) &&
                      !leading.contains(id) &&
                      id != DenialQuickTiles.mobileData
            ? QsTileSize.small
            : QsTileSize.wide,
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
