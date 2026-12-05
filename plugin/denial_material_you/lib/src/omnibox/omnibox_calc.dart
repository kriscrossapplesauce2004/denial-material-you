/// Pure-Dart deterministic calculator, unit & currency converter, hex/colour
/// inspector (RGB + OKLCH + nearest M3 token), and timezone / unix timestamp
/// evaluator for the Omnibox Top Answer Card.
library;

import 'dart:math' as math;

import 'omnibox_models.dart';

/// Evaluates [rawQuery] if it is a math expression, unit/currency conversion,
/// colour literal (`0xff8f7fd8`, `#8f7fd8`, `rgb(...)`), timezone conversion
/// (`17:00 pst in tokyo`), or unix timestamp (`unix 1796428800`).
///
/// When [explicit] is `true` (user typed `=` prefix), looser expressions like
/// single numbers or hex conversions are also evaluated.
OmniboxCalcAnswer? evaluateOmniboxCalc(
  String rawQuery, {
  bool explicit = false,
  Map<String, int>? m3TokenPalette,
  Map<String, double>? currencyRatesFromUsd,
  DateTime? now,
}) {
  final trimmed = rawQuery.trim();
  if (trimmed.isEmpty) return null;

  // 1. Colour inspector (`0xff8f7fd8`, `#8f7fd8`, `rgb(143, 127, 216)`).
  final colorAnswer = _tryEvaluateColor(
    trimmed,
    m3TokenPalette: m3TokenPalette,
  );
  if (colorAnswer != null) return colorAnswer;

  // 2. Unix timestamp (`unix 1796428800`, `epoch 1796428800`, `unix now`).
  final unixAnswer = _tryEvaluateUnix(trimmed, now: now);
  if (unixAnswer != null) return unixAnswer;

  // 3. Timezone conversion (`17:00 pst in tokyo`, `now in utc`).
  final tzAnswer = _tryEvaluateTimezone(trimmed, now: now);
  if (tzAnswer != null) return tzAnswer;

  // 4. Unit or currency conversion (`256 MiB in MB`, `145 usd to eur`).
  final unitAnswer = _tryEvaluateConversion(
    trimmed,
    currencyRatesFromUsd: currencyRatesFromUsd,
  );
  if (unitAnswer != null) return unitAnswer;

  // 5. Hex / binary base literal (`0x1a` when explicit, or `0x10 + 0x20`).
  // Handled inside the arithmetic parser as well!
  final mathAnswer = _tryEvaluateMath(trimmed, explicit: explicit);
  if (mathAnswer != null) return mathAnswer;

  return null;
}

// ---------------------------------------------------------------------------
// 1. Colour Inspector (HEX / RGB -> Swatch + RGB + OKLCH + Nearest M3 Token)
// ---------------------------------------------------------------------------

final _hexColorPattern = RegExp(
  r'^(?:0x([0-9a-fA-F]{8})|#([0-9a-fA-F]{6}|[0-9a-fA-F]{8}|[0-9a-fA-F]{3}))$',
);
final _rgbColorPattern = RegExp(
  r'^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$',
  caseSensitive: false,
);

/// Default dark-scheme Material 3 token reference colours when no live scheme
/// map is supplied.
const Map<String, int> _defaultM3Tokens = <String, int>{
  'primary': 0xFFD0BCFF,
  'primaryContainer': 0xFF4F378B,
  'secondary': 0xFFCCC2DC,
  'secondaryContainer': 0xFF4A4458,
  'tertiary': 0xFFEFB8C8,
  'tertiaryContainer': 0xFF633B48,
  'surface': 0xFF141218,
  'surfaceContainer': 0xFF211F26,
  'surfaceContainerHigh': 0xFF2B2930,
  'error': 0xFFF2B8B5,
};

OmniboxCalcAnswer? _tryEvaluateColor(
  String input, {
  Map<String, int>? m3TokenPalette,
}) {
  int? argb;
  final hexMatch = _hexColorPattern.firstMatch(input);
  if (hexMatch != null) {
    final g1 = hexMatch.group(1);
    final g2 = hexMatch.group(2);
    if (g1 != null) {
      argb = int.parse(g1, radix: 16);
    } else if (g2 != null) {
      if (g2.length == 3) {
        final r = g2[0] * 2;
        final g = g2[1] * 2;
        final b = g2[2] * 2;
        argb = int.parse('FF$r$g$b', radix: 16);
      } else if (g2.length == 6) {
        argb = int.parse('FF$g2', radix: 16);
      } else {
        argb = int.parse(g2, radix: 16);
      }
    }
  } else {
    final rgbMatch = _rgbColorPattern.firstMatch(input);
    if (rgbMatch != null) {
      final r = int.parse(rgbMatch.group(1)!).clamp(0, 255);
      final g = int.parse(rgbMatch.group(2)!).clamp(0, 255);
      final b = int.parse(rgbMatch.group(3)!).clamp(0, 255);
      argb = 0xFF000000 | (r << 16) | (g << 8) | b;
    }
  }
  if (argb == null) return null;

  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  final hexStr =
      '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}'
          .toUpperCase();
  final rgbStr = 'rgb($r, $g, $b)';
  final oklch = rgbToOklch(r, g, b);
  final oklchStr =
      'oklch(${(oklch.l * 100).toStringAsFixed(1)}% ${oklch.c.toStringAsFixed(3)} ${oklch.h.toStringAsFixed(1)}°)';

  final tokens = m3TokenPalette ?? _defaultM3Tokens;
  final nearest = _nearestToken(r, g, b, tokens);

  return OmniboxCalcAnswer(
    expression: input,
    value: hexStr,
    category: 'Colour',
    subtitle: '$rgbStr · $oklchStr · nearest $nearest',
    argbColor: argb,
    rgbLabel: rgbStr,
    oklchLabel: oklchStr,
    nearestM3Token: nearest,
  );
}

/// Converts sRGB `0..255` channels into OKLCH `(l: 0..1, c: >=0, h: 0..360)`.
({double l, double c, double h}) rgbToOklch(int r, int g, int b) {
  double linear(int c8) {
    final v = c8 / 255.0;
    return v <= 0.04045
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  final lr = linear(r);
  final lg = linear(g);
  final lb = linear(b);

  final l = 0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb;
  final m = 0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb;
  final s = 0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb;

  double cbrt(double x) =>
      x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();
  final l_ = cbrt(l);
  final m_ = cbrt(m);
  final s_ = cbrt(s);

  final L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_;
  final A = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
  final B = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;

  final C = math.sqrt(A * A + B * B);
  var H = math.atan2(B, A) * 180.0 / math.pi;
  if (H < 0) H += 360.0;
  return (l: L.clamp(0.0, 1.0), c: C, h: C < 1e-5 ? 0.0 : H);
}

String _nearestToken(int r, int g, int b, Map<String, int> tokens) {
  var bestName = 'primary';
  var bestDist = double.infinity;
  for (final entry in tokens.entries) {
    final tr = (entry.value >> 16) & 0xFF;
    final tg = (entry.value >> 8) & 0xFF;
    final tb = entry.value & 0xFF;
    final dr = r - tr;
    final dg = g - tg;
    final db = b - tb;
    final d = (dr * dr + dg * dg + db * db).toDouble();
    if (d < bestDist) {
      bestDist = d;
      bestName = entry.key;
    }
  }
  return bestName;
}

// ---------------------------------------------------------------------------
// 2. Unix Timestamp Evaluator
// ---------------------------------------------------------------------------

final _unixPattern = RegExp(
  r'^(?:unix|epoch)\s+(now|\d{9,13})$',
  caseSensitive: false,
);

OmniboxCalcAnswer? _tryEvaluateUnix(String input, {DateTime? now}) {
  final m = _unixPattern.firstMatch(input);
  if (m == null) return null;
  final arg = m.group(1)!.toLowerCase();
  if (arg == 'now') {
    final ts = (now ?? DateTime.now()).toUtc();
    final sec = ts.millisecondsSinceEpoch ~/ 1000;
    return OmniboxCalcAnswer(
      expression: input,
      value: '$sec',
      category: 'Unix Time',
      subtitle: _formatIsoUtc(ts),
    );
  }
  final raw = int.parse(arg);
  final millis = arg.length > 10 ? raw : raw * 1000;
  final dt = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  return OmniboxCalcAnswer(
    expression: input,
    value: _formatIsoUtc(dt),
    category: 'Unix Time',
    subtitle: 'UTC · ${arg.length > 10 ? 'milliseconds' : 'seconds'}',
  );
}

String _formatIsoUtc(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final mo = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  final h = dt.hour.toString().padLeft(2, '0');
  final mi = dt.minute.toString().padLeft(2, '0');
  final s = dt.second.toString().padLeft(2, '0');
  return '$y-$mo-$d $h:$mi:$s UTC';
}

// ---------------------------------------------------------------------------
// 3. Timezone Conversions (`17:00 pst in tokyo`, `now in utc`)
// ---------------------------------------------------------------------------

const Map<String, double> _tzOffsetsHours = <String, double>{
  'utc': 0,
  'gmt': 0,
  'london': 0,
  'bst': 1,
  'cet': 1,
  'paris': 1,
  'berlin': 1,
  'cest': 2,
  'eet': 2,
  'ist': 5.5,
  'india': 5.5,
  'mumbai': 5.5,
  'cst_cn': 8,
  'beijing': 8,
  'shanghai': 8,
  'singapore': 8,
  'sgt': 8,
  'jst': 9,
  'tokyo': 9,
  'seoul': 9,
  'kst': 9,
  'aest': 10,
  'sydney': 10,
  'nzst': 12,
  'pst': -8,
  'pdt': -7,
  'la': -8,
  'sf': -8,
  'seattle': -8,
  'mst': -7,
  'mdt': -6,
  'cst': -6,
  'cdt': -5,
  'chicago': -6,
  'est': -5,
  'edt': -4,
  'nyc': -5,
  'newyork': -5,
};

final _tzPattern = RegExp(
  r'^(?:(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s+([a-zA-Z_]+)|now)\s+(?:in|to)\s+([a-zA-Z_]+)$',
  caseSensitive: false,
);

OmniboxCalcAnswer? _tryEvaluateTimezone(String input, {DateTime? now}) {
  final m = _tzPattern.firstMatch(input);
  if (m == null) return null;
  final targetKey = m.group(5)!.toLowerCase();
  final targetOffset = _tzOffsetsHours[targetKey];
  if (targetOffset == null) return null;

  int totalMinutes;
  String sourceLabel;
  if (m.group(1) == null) {
    final utcNow = (now ?? DateTime.now()).toUtc();
    totalMinutes = utcNow.hour * 60 + utcNow.minute;
    sourceLabel = 'UTC';
  } else {
    var hour = int.parse(m.group(1)!);
    final minute = m.group(2) == null ? 0 : int.parse(m.group(2)!);
    final ampm = m.group(3)?.toLowerCase();
    if (ampm == 'pm' && hour < 12) hour += 12;
    if (ampm == 'am' && hour == 12) hour = 0;
    if (hour > 23 || minute > 59) return null;
    final srcKey = m.group(4)!.toLowerCase();
    final srcOffset = _tzOffsetsHours[srcKey];
    if (srcOffset == null) return null;
    totalMinutes = hour * 60 + minute - (srcOffset * 60).round();
    sourceLabel = srcKey.toUpperCase();
  }

  final shifted = totalMinutes + (targetOffset * 60).round();
  final dayShift = shifted < 0 ? -1 : (shifted >= 1440 ? 1 : 0);
  final wrapped = ((shifted % 1440) + 1440) % 1440;
  final outH = (wrapped ~/ 60).toString().padLeft(2, '0');
  final outM = (wrapped % 60).toString().padLeft(2, '0');
  final dayTag = dayShift == 1
      ? ' (+1 day)'
      : (dayShift == -1 ? ' (-1 day)' : '');
  final targetLabel = targetKey.toUpperCase();

  return OmniboxCalcAnswer(
    expression: input,
    value: '$outH:$outM $targetLabel$dayTag',
    category: 'Time Zone',
    subtitle: 'Converted from $sourceLabel',
  );
}

// ---------------------------------------------------------------------------
// 4. Unit & Currency Conversions (`256 MiB in MB`, `145 usd to eur`)
// ---------------------------------------------------------------------------

final _convPattern = RegExp(
  r'^(-?\d+(?:\.\d+)?)\s*([a-zA-Z°/]+)\s+(?:in|to)\s+([a-zA-Z°/]+)$',
  caseSensitive: false,
);

/// Offline-safe reference ECB-style currency rates (units per 1 USD).
const Map<String, double> _defaultCurrencyPerUsd = <String, double>{
  'usd': 1.0,
  'eur': 0.92,
  'gbp': 0.79,
  'jpy': 154.0,
  'cad': 1.39,
  'aud': 1.53,
  'chf': 0.88,
  'cny': 7.24,
  'inr': 84.4,
  'krw': 1395.0,
  'sek': 10.7,
  'nok': 11.0,
  'pln': 4.02,
  'brl': 5.8,
  'mxn': 20.1,
};

final class _UnitDef {
  const _UnitDef(this.dimension, this.factorToBase, this.canonical);
  final String dimension;
  final double factorToBase;
  final String canonical;
}

const Map<String, _UnitDef> _units = <String, _UnitDef>{
  // Data (base: byte)
  'b': _UnitDef('data', 1.0, 'B'),
  'byte': _UnitDef('data', 1.0, 'B'),
  'bytes': _UnitDef('data', 1.0, 'B'),
  'kb': _UnitDef('data', 1e3, 'KB'),
  'mb': _UnitDef('data', 1e6, 'MB'),
  'gb': _UnitDef('data', 1e9, 'GB'),
  'tb': _UnitDef('data', 1e12, 'TB'),
  'kib': _UnitDef('data', 1024.0, 'KiB'),
  'mib': _UnitDef('data', 1024.0 * 1024.0, 'MiB'),
  'gib': _UnitDef('data', 1024.0 * 1024.0 * 1024.0, 'GiB'),
  'tib': _UnitDef('data', 1024.0 * 1024.0 * 1024.0 * 1024.0, 'TiB'),
  // Length (base: meter)
  'mm': _UnitDef('length', 0.001, 'mm'),
  'cm': _UnitDef('length', 0.01, 'cm'),
  'm': _UnitDef('length', 1.0, 'm'),
  'km': _UnitDef('length', 1000.0, 'km'),
  'in': _UnitDef('length', 0.0254, 'in'),
  'ft': _UnitDef('length', 0.3048, 'ft'),
  'yd': _UnitDef('length', 0.9144, 'yd'),
  'mi': _UnitDef('length', 1609.344, 'mi'),
  // Mass (base: gram)
  'mg': _UnitDef('mass', 0.001, 'mg'),
  'g': _UnitDef('mass', 1.0, 'g'),
  'kg': _UnitDef('mass', 1000.0, 'kg'),
  'oz': _UnitDef('mass', 28.349523125, 'oz'),
  'lb': _UnitDef('mass', 453.59237, 'lb'),
  'lbs': _UnitDef('mass', 453.59237, 'lb'),
  // Time (base: second)
  'ms': _UnitDef('time', 0.001, 'ms'),
  's': _UnitDef('time', 1.0, 's'),
  'sec': _UnitDef('time', 1.0, 's'),
  'min': _UnitDef('time', 60.0, 'min'),
  'h': _UnitDef('time', 3600.0, 'h'),
  'hr': _UnitDef('time', 3600.0, 'h'),
  'day': _UnitDef('time', 86400.0, 'days'),
  'days': _UnitDef('time', 86400.0, 'days'),
};

OmniboxCalcAnswer? _tryEvaluateConversion(
  String input, {
  Map<String, double>? currencyRatesFromUsd,
}) {
  final m = _convPattern.firstMatch(input);
  if (m == null) return null;
  final value = double.tryParse(m.group(1)!);
  if (value == null) return null;
  final fromRaw = m.group(2)!.toLowerCase();
  final toRaw = m.group(3)!.toLowerCase();

  // Temperature
  if (_isTempUnit(fromRaw) && _isTempUnit(toRaw)) {
    final c = switch (fromRaw) {
      'c' || '°c' || 'celsius' => value,
      'f' || '°f' || 'fahrenheit' => (value - 32.0) * 5.0 / 9.0,
      'k' || 'kelvin' => value - 273.15,
      _ => value,
    };
    final out = switch (toRaw) {
      'c' || '°c' || 'celsius' => c,
      'f' || '°f' || 'fahrenheit' => c * 9.0 / 5.0 + 32.0,
      'k' || 'kelvin' => c + 273.15,
      _ => c,
    };
    final unitSym = switch (toRaw) {
      'c' || '°c' || 'celsius' => '°C',
      'f' || '°f' || 'fahrenheit' => '°F',
      _ => 'K',
    };
    return OmniboxCalcAnswer(
      expression: input,
      value: '${_formatNumber(out)} $unitSym',
      category: 'Temperature',
      subtitle: 'Unit conversion',
    );
  }

  // Linear units
  final uFrom = _units[fromRaw];
  final uTo = _units[toRaw];
  if (uFrom != null && uTo != null && uFrom.dimension == uTo.dimension) {
    final result = value * uFrom.factorToBase / uTo.factorToBase;
    return OmniboxCalcAnswer(
      expression: input,
      value: '${_formatNumber(result)} ${uTo.canonical}',
      category: 'Unit Conversion',
      subtitle:
          '${_formatNumber(value)} ${uFrom.canonical} = ${_formatNumber(result)} ${uTo.canonical}',
    );
  }

  // Currency
  final rates = currencyRatesFromUsd ?? _defaultCurrencyPerUsd;
  final rFrom = rates[fromRaw];
  final rTo = rates[toRaw];
  if (rFrom != null && rTo != null) {
    final result = value / rFrom * rTo;
    return OmniboxCalcAnswer(
      expression: input,
      value: '${result.toStringAsFixed(2)} ${toRaw.toUpperCase()}',
      category: 'Currency',
      subtitle:
          'Reference rate · 1 ${fromRaw.toUpperCase()} ≈ ${(rTo / rFrom).toStringAsFixed(4)} ${toRaw.toUpperCase()}',
    );
  }

  return null;
}

bool _isTempUnit(String u) =>
    u == 'c' ||
    u == '°c' ||
    u == 'celsius' ||
    u == 'f' ||
    u == '°f' ||
    u == 'fahrenheit' ||
    u == 'k' ||
    u == 'kelvin';

// ---------------------------------------------------------------------------
// 5. Recursive-Descent Arithmetic Parser
// ---------------------------------------------------------------------------

final _hasMathOperator = RegExp(r'[+\-*/^%()]|0x[0-9a-fA-F]+|0b[01]+');

OmniboxCalcAnswer? _tryEvaluateMath(String input, {required bool explicit}) {
  if (!explicit && !_hasMathOperator.hasMatch(input)) return null;
  // Reject plain words that happen to have a hyphen (e.g., "wi-fi", "vs-code").
  if (!explicit && RegExp(r'[a-zA-Z]{2,}-[a-zA-Z]{2,}').hasMatch(input)) {
    return null;
  }
  final parser = _MathParser(input);
  final value = parser.parse();
  if (value == null || !value.isFinite) return null;
  final formatted = _formatNumber(value);
  // Don't echo a bare single number unless explicit `=`.
  if (!explicit && formatted == input.trim()) return null;

  String? subtitle;
  if (value == value.truncateToDouble() && value >= 0 && value <= 0xFFFFFFFF) {
    final i = value.toInt();
    if (input.contains('0x') || input.contains('0b') || explicit) {
      subtitle =
          '0x${i.toRadixString(16).toUpperCase()} · 0b${i.toRadixString(2)}';
    }
  }

  return OmniboxCalcAnswer(
    expression: input,
    value: formatted,
    category: 'Calculator',
    subtitle: subtitle ?? 'Enter to copy result',
  );
}

String _formatNumber(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) {
    return v.round().toString();
  }
  final fixed = v.toStringAsFixed(6);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

class _MathParser {
  _MathParser(this.src);
  final String src;
  int _pos = 0;

  double? parse() {
    final val = _parseExpr();
    _skipWs();
    if (val == null || _pos != src.length) return null;
    return val;
  }

  void _skipWs() {
    while (_pos < src.length && src.codeUnitAt(_pos) <= 32) {
      _pos++;
    }
  }

  double? _parseExpr() {
    final first = _parseTerm();
    if (first == null) return null;
    var left = first;
    while (true) {
      _skipWs();
      if (_pos >= src.length) break;
      final ch = src.codeUnitAt(_pos);
      if (ch == 43 /* + */ ) {
        _pos++;
        final right = _parseTerm();
        if (right == null) return null;
        left += right;
      } else if (ch == 45 /* - */ ) {
        _pos++;
        final right = _parseTerm();
        if (right == null) return null;
        left -= right;
      } else {
        break;
      }
    }
    return left;
  }

  double? _parseTerm() {
    final first = _parsePower();
    if (first == null) return null;
    var left = first;
    while (true) {
      _skipWs();
      if (_pos >= src.length) break;
      final ch = src.codeUnitAt(_pos);
      if (ch == 42 /* * */ ) {
        _pos++;
        final right = _parsePower();
        if (right == null) return null;
        left *= right;
      } else if (ch == 47 /* / */ ) {
        _pos++;
        final right = _parsePower();
        if (right == null || right == 0) return null;
        left /= right;
      } else if (ch == 37 /* % */ ) {
        _pos++;
        final right = _parsePower();
        if (right == null || right == 0) return null;
        left %= right;
      } else {
        break;
      }
    }
    return left;
  }

  double? _parsePower() {
    final base = _parseUnary();
    if (base == null) return null;
    _skipWs();
    if (_pos < src.length && src.codeUnitAt(_pos) == 94 /* ^ */ ) {
      _pos++;
      final exp = _parsePower();
      if (exp == null) return null;
      return math.pow(base, exp).toDouble();
    }
    return base;
  }

  double? _parseUnary() {
    _skipWs();
    if (_pos >= src.length) return null;
    final ch = src.codeUnitAt(_pos);
    if (ch == 45 /* - */ ) {
      _pos++;
      final v = _parseUnary();
      return v == null ? null : -v;
    }
    if (ch == 43 /* + */ ) {
      _pos++;
      return _parseUnary();
    }
    return _parsePrimary();
  }

  double? _parsePrimary() {
    _skipWs();
    if (_pos >= src.length) return null;
    final ch = src.codeUnitAt(_pos);

    if (ch == 40 /* ( */ ) {
      _pos++;
      final inner = _parseExpr();
      _skipWs();
      if (inner == null || _pos >= src.length || src.codeUnitAt(_pos) != 41) {
        return null;
      }
      _pos++;
      return inner;
    }

    // Hex / Binary literal
    if (ch == 48 && _pos + 2 < src.length) {
      final next = src.codeUnitAt(_pos + 1);
      if (next == 120 || next == 88 /* x/X */ ) {
        _pos += 2;
        final start = _pos;
        while (_pos < src.length && _isHex(src.codeUnitAt(_pos))) {
          _pos++;
        }
        if (_pos == start) return null;
        return int.parse(src.substring(start, _pos), radix: 16).toDouble();
      }
      if (next == 98 || next == 66 /* b/B */ ) {
        _pos += 2;
        final start = _pos;
        while (_pos < src.length &&
            (src.codeUnitAt(_pos) == 48 || src.codeUnitAt(_pos) == 49)) {
          _pos++;
        }
        if (_pos == start) return null;
        return int.parse(src.substring(start, _pos), radix: 2).toDouble();
      }
    }

    // Number literal
    if ((ch >= 48 && ch <= 57) || ch == 46) {
      final start = _pos;
      var dot = false;
      while (_pos < src.length) {
        final c = src.codeUnitAt(_pos);
        if (c >= 48 && c <= 57) {
          _pos++;
        } else if (c == 46 && !dot) {
          dot = true;
          _pos++;
        } else {
          break;
        }
      }
      return double.tryParse(src.substring(start, _pos));
    }

    // Identifier / function call (`pi`, `e`, `sqrt(...)`, `sin(...)`, etc.)
    if ((ch >= 65 && ch <= 90) || (ch >= 97 && ch <= 122)) {
      final start = _pos;
      while (_pos < src.length) {
        final c = src.codeUnitAt(_pos);
        if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122)) {
          _pos++;
        } else {
          break;
        }
      }
      final ident = src.substring(start, _pos).toLowerCase();
      if (ident == 'pi') return math.pi;
      if (ident == 'e') return math.e;
      _skipWs();
      if (_pos < src.length && src.codeUnitAt(_pos) == 40) {
        _pos++;
        final arg = _parseExpr();
        _skipWs();
        if (arg == null || _pos >= src.length || src.codeUnitAt(_pos) != 41) {
          return null;
        }
        _pos++;
        return switch (ident) {
          'sqrt' => arg < 0 ? null : math.sqrt(arg),
          'abs' => arg.abs(),
          'sin' => math.sin(arg),
          'cos' => math.cos(arg),
          'tan' => math.tan(arg),
          'ln' => arg <= 0 ? null : math.log(arg),
          'log' => arg <= 0 ? null : math.log(arg) / math.ln10,
          'round' => arg.roundToDouble(),
          'floor' => arg.floorToDouble(),
          'ceil' => arg.ceilToDouble(),
          _ => null,
        };
      }
      return null;
    }

    return null;
  }

  bool _isHex(int c) =>
      (c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102);
}
