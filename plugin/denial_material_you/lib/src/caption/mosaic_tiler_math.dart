/// Pure-Dart geometry engine for the 1-click & `Super+T` Workspace Mosaic Tiler.
///
/// Free of `dart:ui` so all layout invariants (zero overlap, exact `8px` inner
/// and outer gaps, full containment inside workArea) are unit-tested directly.
library;

/// Supported workspace auto-tiling layouts.
enum MosaicLayout { smartMosaic, masterStack, equalColumns }

/// Pure-Dart axis-aligned rectangle in logical pixels or normalized `[0..1]`.
final class MosaicRect {
  const MosaicRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;

  /// Converts this pixel rectangle inside [workArea] into normalized `[0..1]`
  /// coordinates for `DenialWindowPlace.area(...)`.
  MosaicRect normalizeWithin(MosaicRect workArea) {
    final w = workArea.width <= 0 ? 1.0 : workArea.width;
    final h = workArea.height <= 0 ? 1.0 : workArea.height;
    return MosaicRect(
      ((left - workArea.left) / w).clamp(0.0, 1.0),
      ((top - workArea.top) / h).clamp(0.0, 1.0),
      (width / w).clamp(0.0, 1.0),
      (height / h).clamp(0.0, 1.0),
    );
  }
}

/// Computes non-overlapping tiled rectangles for [count] windows inside
/// [workArea] with `8px` inner gaps and `8px` outer breathing room.
///
/// - [MosaicLayout.smartMosaic]:
///   - `1`: padded fill
///   - `2`: 50 / 50 split
///   - `3`: 55% master left + 2 stacked 45% right
///   - `4`: 2×2 grid
///   - `5+`: Fibonacci / BSP spiral alternating vertical & horizontal splits
/// - [MosaicLayout.masterStack]: 55% master left + `(N-1)` stacked right
/// - [MosaicLayout.equalColumns]: `N` equal vertical columns
List<MosaicRect> computeMosaicLayout({
  required int count,
  required MosaicRect workArea,
  MosaicLayout layout = MosaicLayout.smartMosaic,
  double innerGap = 8.0,
  double outerGap = 8.0,
}) {
  if (count <= 0) return const <MosaicRect>[];

  final usableLeft = workArea.left + outerGap;
  final usableTop = workArea.top + outerGap;
  final usableW = (workArea.width - outerGap * 2).clamp(1.0, double.infinity);
  final usableH = (workArea.height - outerGap * 2).clamp(1.0, double.infinity);
  final full = MosaicRect(usableLeft, usableTop, usableW, usableH);

  if (count == 1) return <MosaicRect>[full];

  switch (layout) {
    case MosaicLayout.equalColumns:
      return _equalColumns(full, count, innerGap);
    case MosaicLayout.masterStack:
      return _masterStack(full, count, innerGap, masterRatio: 0.55);
    case MosaicLayout.smartMosaic:
      if (count == 2) {
        return _equalColumns(full, 2, innerGap);
      }
      if (count == 3) {
        return _masterStack(full, 3, innerGap, masterRatio: 0.55);
      }
      if (count == 4) {
        return _quadGrid(full, innerGap);
      }
      return _spiralBsp(full, count, innerGap);
  }
}

List<MosaicRect> _equalColumns(MosaicRect area, int count, double gap) {
  final colW = (area.width - gap * (count - 1)) / count;
  return <MosaicRect>[
    for (var i = 0; i < count; i++)
      MosaicRect(area.left + i * (colW + gap), area.top, colW, area.height),
  ];
}

List<MosaicRect> _masterStack(
  MosaicRect area,
  int count,
  double gap, {
  required double masterRatio,
}) {
  final masterW = (area.width - gap) * masterRatio;
  final stackW = area.width - gap - masterW;
  final stackLeft = area.left + masterW + gap;
  final stackCount = count - 1;
  final stackH = (area.height - gap * (stackCount - 1)) / stackCount;

  return <MosaicRect>[
    MosaicRect(area.left, area.top, masterW, area.height),
    for (var i = 0; i < stackCount; i++)
      MosaicRect(stackLeft, area.top + i * (stackH + gap), stackW, stackH),
  ];
}

List<MosaicRect> _quadGrid(MosaicRect area, double gap) {
  final halfW = (area.width - gap) / 2;
  final halfH = (area.height - gap) / 2;
  return <MosaicRect>[
    MosaicRect(area.left, area.top, halfW, halfH),
    MosaicRect(area.left + halfW + gap, area.top, halfW, halfH),
    MosaicRect(area.left, area.top + halfH + gap, halfW, halfH),
    MosaicRect(area.left + halfW + gap, area.top + halfH + gap, halfW, halfH),
  ];
}

/// Binary-space-partitioning spiral for 5+ windows: carves each window from
/// the remaining region alternating vertical (55/45 first, then 50/50) and
/// horizontal splits with exact [gap] spacing.
List<MosaicRect> _spiralBsp(MosaicRect area, int count, double gap) {
  final result = <MosaicRect>[];
  var rem = area;
  for (var i = 0; i < count; i++) {
    if (i == count - 1) {
      result.add(rem);
      break;
    }
    final splitVertical = i.isEven;
    final ratio = i == 0 ? 0.55 : 0.50;
    if (splitVertical) {
      final w1 = (rem.width - gap) * ratio;
      final w2 = rem.width - gap - w1;
      result.add(MosaicRect(rem.left, rem.top, w1, rem.height));
      rem = MosaicRect(rem.left + w1 + gap, rem.top, w2, rem.height);
    } else {
      final h1 = (rem.height - gap) * ratio;
      final h2 = rem.height - gap - h1;
      result.add(MosaicRect(rem.left, rem.top, rem.width, h1));
      rem = MosaicRect(rem.left, rem.top + h1 + gap, rem.width, h2);
    }
  }
  return result;
}
