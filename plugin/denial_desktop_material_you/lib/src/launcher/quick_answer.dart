import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

/// What a typed sum or conversion comes to.
@immutable
class QuickAnswer {
  const QuickAnswer({required this.question, required this.answer});

  final String question;

  /// Ready to copy, unit included.
  final String answer;
}

/// Works out [query] when it is a sum ("18*4.5", "15% of 240") or a unit
/// conversion ("5 km to mi", "72 f in c"); null for anything else, so
/// ordinary searches never meet it.
QuickAnswer? quickAnswer(String query) {
  final text = query.trim();
  if (text.length < 3 || text.length > 80) return null;
  return _conversion(text) ?? _sum(text);
}

// Units ----------------------------------------------------------------------

typedef _Unit = ({String kind, double size, String name});

const Map<String, _Unit> _units = {
  'mm': (kind: 'length', size: 0.001, name: 'mm'),
  'cm': (kind: 'length', size: 0.01, name: 'cm'),
  'm': (kind: 'length', size: 1, name: 'm'),
  'km': (kind: 'length', size: 1000, name: 'km'),
  'in': (kind: 'length', size: 0.0254, name: 'in'),
  'inch': (kind: 'length', size: 0.0254, name: 'in'),
  'inches': (kind: 'length', size: 0.0254, name: 'in'),
  'ft': (kind: 'length', size: 0.3048, name: 'ft'),
  'feet': (kind: 'length', size: 0.3048, name: 'ft'),
  'yd': (kind: 'length', size: 0.9144, name: 'yd'),
  'mi': (kind: 'length', size: 1609.344, name: 'mi'),
  'mile': (kind: 'length', size: 1609.344, name: 'mi'),
  'miles': (kind: 'length', size: 1609.344, name: 'mi'),
  'mg': (kind: 'mass', size: 0.001, name: 'mg'),
  'g': (kind: 'mass', size: 1, name: 'g'),
  'kg': (kind: 'mass', size: 1000, name: 'kg'),
  'oz': (kind: 'mass', size: 28.349523125, name: 'oz'),
  'lb': (kind: 'mass', size: 453.59237, name: 'lb'),
  'lbs': (kind: 'mass', size: 453.59237, name: 'lb'),
  'ml': (kind: 'volume', size: 0.001, name: 'ml'),
  'l': (kind: 'volume', size: 1, name: 'l'),
  'cup': (kind: 'volume', size: 0.2365882365, name: 'cups'),
  'cups': (kind: 'volume', size: 0.2365882365, name: 'cups'),
  'tbsp': (kind: 'volume', size: 0.01478676478, name: 'tbsp'),
  'tsp': (kind: 'volume', size: 0.00492892159, name: 'tsp'),
  'gal': (kind: 'volume', size: 3.785411784, name: 'gal'),
  'km/h': (kind: 'speed', size: 1, name: 'km/h'),
  'kmh': (kind: 'speed', size: 1, name: 'km/h'),
  'kph': (kind: 'speed', size: 1, name: 'km/h'),
  'mph': (kind: 'speed', size: 1.609344, name: 'mph'),
  'm/s': (kind: 'speed', size: 3.6, name: 'm/s'),
  's': (kind: 'time', size: 1, name: 's'),
  'sec': (kind: 'time', size: 1, name: 's'),
  'min': (kind: 'time', size: 60, name: 'min'),
  'h': (kind: 'time', size: 3600, name: 'h'),
  'hours': (kind: 'time', size: 3600, name: 'h'),
  'days': (kind: 'time', size: 86400, name: 'days'),
  'kb': (kind: 'data', size: 1e3, name: 'KB'),
  'mb': (kind: 'data', size: 1e6, name: 'MB'),
  'gb': (kind: 'data', size: 1e9, name: 'GB'),
  'tb': (kind: 'data', size: 1e12, name: 'TB'),
  'kib': (kind: 'data', size: 1024, name: 'KiB'),
  'mib': (kind: 'data', size: 1048576, name: 'MiB'),
  'gib': (kind: 'data', size: 1073741824, name: 'GiB'),
};

final _conversionForm = RegExp(
  r'^(-?\d+(?:[.,]\d+)?)\s*°?\s*([a-z/]+)\s+(?:in|to|as)\s+°?([a-z/]+)$',
  caseSensitive: false,
);

QuickAnswer? _conversion(String text) {
  final match = _conversionForm.firstMatch(text);
  if (match == null) return null;
  final amount = double.tryParse(match.group(1)!.replaceFirst(',', '.'));
  if (amount == null) return null;
  final from = match.group(2)!.toLowerCase();
  final to = match.group(3)!.toLowerCase();
  final celsius = switch (from) {
    'c' || 'celsius' => amount,
    'f' || 'fahrenheit' => (amount - 32) * 5 / 9,
    _ => null,
  };
  if (celsius != null) {
    final (value, name) = switch (to) {
      'c' || 'celsius' => (celsius, '°C'),
      'f' || 'fahrenheit' => (celsius * 9 / 5 + 32, '°F'),
      'k' || 'kelvin' => (celsius + 273.15, 'K'),
      _ => (double.nan, ''),
    };
    if (value.isNaN) return null;
    return QuickAnswer(question: text, answer: '${_number(value, 2)} $name');
  }
  final source = _units[from], target = _units[to];
  if (source == null || target == null || source.kind != target.kind) {
    return null;
  }
  final value = amount * source.size / target.size;
  return QuickAnswer(
    question: text,
    answer: '${_number(value, 4)} ${target.name}',
  );
}

// Sums -----------------------------------------------------------------------

/// A sum has a digit and something to do with it.
final _operator = RegExp(r'[+\-*/^%×÷−(]|sqrt|√|\d\s*x\s*\d');
final _digit = RegExp(r'\d');

QuickAnswer? _sum(String text) {
  if (!_digit.hasMatch(text) || !_operator.hasMatch(text)) return null;
  final source = text
      .toLowerCase()
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll('√', 'sqrt')
      .replaceFirst(RegExp(r'=\s*$'), '');
  final value = _Sum(source).read();
  if (value == null || !value.isFinite) return null;
  final answer = _number(value, 8);
  // "-5" and "(5)" ask nothing.
  if (answer == source.replaceAll(RegExp(r'[()\s]'), '')) return null;
  return QuickAnswer(question: text, answer: answer);
}

String _number(double value, int digits) {
  if (value == value.roundToDouble() && value.abs() < 1e15) {
    return value.round().toString();
  }
  if (value.abs() >= 1e15 || value.abs() < 1e-6) {
    return value.toStringAsPrecision(8);
  }
  // Drops the noise of binary fractions: 0.1 + 0.2 is 0.3.
  final fixed = value.toStringAsFixed(value.abs() < 0.01 ? 8 : digits);
  return fixed.contains('.')
      ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
      : fixed;
}

/// Reads one sum by its usual precedence. Null when it does not parse whole.
class _Sum {
  _Sum(this.text);

  final String text;
  int _at = 0;
  int _depth = 0;

  /// The term just read was a bare percentage, so "80 + 10%" adds a tenth.
  bool _percent = false;

  double? read() {
    final value = _terms();
    _space();
    return _at == text.length ? value : null;
  }

  void _space() {
    while (_at < text.length && text.codeUnitAt(_at) <= 32) {
      _at++;
    }
  }

  bool _take(String token) {
    _space();
    if (!text.startsWith(token, _at)) return false;
    _at += token.length;
    return true;
  }

  double? _terms() {
    var value = _factors();
    while (value != null) {
      final sign = _take('+')
          ? 1
          : _take('-')
          ? -1
          : 0;
      if (sign == 0) break;
      final next = _factors();
      if (next == null) return null;
      value += sign * (_percent ? value * next : next);
      _percent = false;
    }
    return value;
  }

  double? _factors() {
    var value = _power();
    while (value != null) {
      if (_take('*') || _take('x') || _take('of')) {
        final next = _power();
        if (next == null) return null;
        value *= next;
      } else if (_take('/')) {
        final next = _power();
        if (next == null || next == 0) return null;
        value /= next;
      } else {
        break;
      }
      _percent = false;
    }
    return value;
  }

  double? _power() {
    if (_take('-')) {
      final value = _power();
      return value == null ? null : -value;
    }
    final base = _value();
    if (base == null || !_take('^')) return base;
    _percent = false;
    final exponent = _power();
    return exponent == null ? null : math.pow(base, exponent).toDouble();
  }

  double? _value() {
    // A pasted wall of brackets must not exhaust the stack.
    if (++_depth > 40) return null;
    double? value;
    _percent = false;
    if (_take('sqrt')) {
      final inner = _value();
      value = inner == null || inner < 0 ? null : math.sqrt(inner);
    } else if (_take('(')) {
      final inner = _terms();
      value = inner != null && _take(')') ? inner : null;
    } else if (_take('pi')) {
      value = math.pi;
    } else {
      _space();
      final number = RegExp(r'\d+(?:[.,]\d+)?|[.,]\d+')
          .matchAsPrefix(text, _at);
      if (number != null) {
        _at = number.end;
        value = double.tryParse(number.group(0)!.replaceFirst(',', '.'));
      }
    }
    _depth--;
    if (value == null) return null;
    _percent = _take('%');
    return _percent ? value / 100 : value;
  }
}
