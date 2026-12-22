/// Sub-millisecond `fzy`-style fuzzy scorer and `7d`-half-life frecency tracker.
///
/// Designed for zero-allocation hot-path matching across 100k file paths and
/// 500 clipboard clips in `< 2 ms` p99.
library;

import 'dart:math' as math;

const double _scoreGapLeading = -0.005;
const double _scoreGapTrailing = -0.005;
const double _scoreGapInner = -0.01;
const double _scoreMatchConsecutive = 1.0;
const double _scoreMatchSlash = 0.9;
const double _scoreMatchWord = 0.8;
const double _scoreMatchCapital = 0.7;
const double _scoreMatchDot = 0.6;

/// Fast ASCII-casefold subsequence check (zero allocations).
///
/// Returns `true` if every character in [lowerNeedle] appears in order inside
/// [haystack]. [lowerNeedle] must already be lowercase.
bool fzyHasMatch(String lowerNeedle, String haystack) {
  final nLen = lowerNeedle.length;
  if (nLen == 0) return true;
  final hLen = haystack.length;
  if (nLen > hLen) return false;

  var j = 0;
  var nc = lowerNeedle.codeUnitAt(0);
  for (var i = 0; i < hLen; i++) {
    var hc = haystack.codeUnitAt(i);
    if (hc >= 65 && hc <= 90) hc += 32; // ASCII A..Z -> a..z
    if (hc == nc) {
      j++;
      if (j == nLen) return true;
      nc = lowerNeedle.codeUnitAt(j);
    }
  }
  return false;
}

/// Computes a `fzy`-inspired fuzzy match score for [lowerNeedle] against
/// [haystack], rewarding contiguous runs, start-of-string, word boundaries,
/// path separators, and camelCase capitals.
///
/// Returns [double.negativeInfinity] when [lowerNeedle] is not a subsequence of
/// [haystack]. For empty [lowerNeedle], returns `0.0`.
double fzyScore(String lowerNeedle, String haystack) {
  final nLen = lowerNeedle.length;
  if (nLen == 0) return 0.0;
  final hLen = haystack.length;
  if (nLen > hLen) return double.negativeInfinity;

  // Fast subsequence & exact-match check.
  if (!fzyHasMatch(lowerNeedle, haystack)) return double.negativeInfinity;
  if (nLen == hLen) return 100.0;

  // Exact prefix bonus (very common when typing app/command names).
  var exactPrefix = true;
  for (var i = 0; i < nLen; i++) {
    var hc = haystack.codeUnitAt(i);
    if (hc >= 65 && hc <= 90) hc += 32;
    if (hc != lowerNeedle.codeUnitAt(i)) {
      exactPrefix = false;
      break;
    }
  }
  if (exactPrefix) {
    return 50.0 +
        nLen * _scoreMatchConsecutive +
        (hLen - nLen) * _scoreGapTrailing;
  }

  // Greedy forward + boundary-aware scoring for long strings (> 96 chars) to
  // guarantee O(N) sub-millisecond performance across 100k file paths.
  if (hLen > 96 || nLen > 24) {
    return _fastBoundaryScore(lowerNeedle, haystack);
  }

  // Full fzy-style DP for short/medium strings (apps, windows, commands, filenames).
  return _dpScore(lowerNeedle, haystack);
}

/// Whether [score] of a needle of [length] is a real match and not letters
/// that happen to be there in order.
bool fzyIsClose(double score, int length) =>
    score.isFinite && score >= (length - 1) * 0.72;

/// How many typing slips are between [typed] and the start of [name]: letters
/// missing, added, wrong or swapped. More than [most] counts as `most + 1`.
int typingSlips(String typed, String name, {int most = 2}) {
  final n = typed.length;
  final m = math.min(name.length, n + most);
  var before = List<int>.filled(m + 1, 0);
  var last = List<int>.generate(m + 1, (j) => j);
  for (var i = 1; i <= n; i++) {
    final row = List<int>.filled(m + 1, i);
    for (var j = 1; j <= m; j++) {
      final same = typed.codeUnitAt(i - 1) == name.codeUnitAt(j - 1);
      var best = math.min(last[j] + 1, row[j - 1] + 1);
      best = math.min(best, last[j - 1] + (same ? 0 : 1));
      if (i > 1 &&
          j > 1 &&
          typed.codeUnitAt(i - 1) == name.codeUnitAt(j - 2) &&
          typed.codeUnitAt(i - 2) == name.codeUnitAt(j - 1)) {
        best = math.min(best, before[j - 2] + 1);
      }
      row[j] = best;
    }
    before = last;
    last = row;
  }
  // What was typed may be only the start of the name.
  return math.min(last.reduce(math.min), most + 1);
}

double _charBonus(int prev, int curr) {
  if (prev == 47 || prev == 92) return _scoreMatchSlash; // '/' or '\'
  if (prev == 32 || prev == 45 || prev == 95) {
    return _scoreMatchWord; // ' ', '-', '_'
  }
  if (prev == 46) return _scoreMatchDot; // '.'
  if (curr >= 65 && curr <= 90 && prev >= 97 && prev <= 122) {
    return _scoreMatchCapital;
  }
  return 0.0;
}

double _fastBoundaryScore(String lowerNeedle, String haystack) {
  final nLen = lowerNeedle.length;
  final hLen = haystack.length;
  var score = 0.0;
  var j = 0;
  var prevMatch = -2;
  var firstMatch = -1;
  var nc = lowerNeedle.codeUnitAt(0);

  for (var i = 0; i < hLen && j < nLen; i++) {
    final raw = haystack.codeUnitAt(i);
    final hc = (raw >= 65 && raw <= 90) ? raw + 32 : raw;
    if (hc == nc) {
      if (firstMatch < 0) {
        firstMatch = i;
        score += i * _scoreGapLeading;
      } else {
        final gap = i - prevMatch - 1;
        if (gap == 0) {
          score += _scoreMatchConsecutive;
        } else {
          score += gap * _scoreGapInner;
        }
      }
      if (i == 0) {
        score += _scoreMatchSlash;
      } else {
        score += _charBonus(haystack.codeUnitAt(i - 1), raw);
      }
      prevMatch = i;
      j++;
      if (j < nLen) nc = lowerNeedle.codeUnitAt(j);
    }
  }
  if (j < nLen) return double.negativeInfinity;
  score += (hLen - 1 - prevMatch) * _scoreGapTrailing;
  return score;
}

double _dpScore(String lowerNeedle, String haystack) {
  final n = lowerNeedle.length;
  final m = haystack.length;

  final matchBonus = List<double>.filled(m, 0.0);
  matchBonus[0] = _scoreMatchSlash;
  for (var j = 1; j < m; j++) {
    matchBonus[j] = _charBonus(
      haystack.codeUnitAt(j - 1),
      haystack.codeUnitAt(j),
    );
  }

  var prevD = List<double>.filled(m, double.negativeInfinity);
  var prevM = List<double>.filled(m, double.negativeInfinity);
  var currD = List<double>.filled(m, double.negativeInfinity);
  var currM = List<double>.filled(m, double.negativeInfinity);

  for (var i = 0; i < n; i++) {
    final nc = lowerNeedle.codeUnitAt(i);
    var prevScore = double.negativeInfinity;
    final gapScore = i == n - 1 ? _scoreGapTrailing : _scoreGapInner;

    for (var j = 0; j < m; j++) {
      final raw = haystack.codeUnitAt(j);
      final hc = (raw >= 65 && raw <= 90) ? raw + 32 : raw;
      if (hc == nc) {
        double score;
        if (i == 0) {
          score = j * _scoreGapLeading + matchBonus[j];
        } else if (j > 0) {
          final diagM = prevM[j - 1] + matchBonus[j];
          final diagD = prevD[j - 1] + _scoreMatchConsecutive;
          score = diagM > diagD ? diagM : diagD;
        } else {
          score = double.negativeInfinity;
        }
        currD[j] = score;
        final nextM = score > prevScore + gapScore
            ? score
            : prevScore + gapScore;
        currM[j] = nextM;
        prevScore = nextM;
      } else {
        currD[j] = double.negativeInfinity;
        final nextM = prevScore + gapScore;
        currM[j] = nextM;
        prevScore = nextM;
      }
    }

    final tmpD = prevD;
    prevD = currD;
    currD = tmpD;
    final tmpM = prevM;
    prevM = currM;
    currM = tmpM;
  }

  return prevM[m - 1];
}

/// Frecency entry with exponential `7d` half-life decay.
final class FrecencyRecord {
  const FrecencyRecord({required this.score, required this.lastUsed});

  final double score;
  final DateTime lastUsed;
}

/// Tracks usage frequency + recency with a 7-day half-life (`ln(2) / 7d`).
class OmniboxFrecencyStore {
  OmniboxFrecencyStore({
    this.halfLife = const Duration(days: 7),
    Map<String, FrecencyRecord>? initial,
  }) : _records = Map<String, FrecencyRecord>.of(
         initial ?? const <String, FrecencyRecord>{},
       );

  final Duration halfLife;
  final Map<String, FrecencyRecord> _records;

  /// Called after each use, to remember it.
  void Function()? onChanged;

  /// Takes in what was remembered, except for what was used since.
  void restore(Map<String, FrecencyRecord> records) {
    for (final MapEntry(:key, :value) in records.entries) {
      _records.putIfAbsent(key, () => value);
    }
  }

  /// Records one launch/execution of [itemId] at [now].
  void recordUse(String itemId, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    final decayed = scoreFor(itemId, now: ts);
    _records[itemId] = FrecencyRecord(score: decayed + 1.0, lastUsed: ts);
    onChanged?.call();
  }

  /// Returns the decayed frecency weight (`>= 0.0`) of [itemId] at [now].
  double scoreFor(String itemId, {DateTime? now}) {
    final rec = _records[itemId];
    if (rec == null) return 0.0;
    final ts = now ?? DateTime.now();
    final elapsedMs = ts.difference(rec.lastUsed).inMilliseconds;
    if (elapsedMs <= 0) return rec.score;
    final halfLifeMs = halfLife.inMilliseconds;
    if (halfLifeMs <= 0) return rec.score;
    return rec.score * math.pow(0.5, elapsedMs / halfLifeMs);
  }

  /// Bounded boost added to fuzzy match scores so frequent recent items bubble
  /// to the top without drowning out exact matches.
  double boostFor(String itemId, {DateTime? now}) {
    final s = scoreFor(itemId, now: now);
    if (s <= 0) return 0.0;
    return math.log(1.0 + s) * 3.5;
  }

  Map<String, FrecencyRecord> snapshot() =>
      Map<String, FrecencyRecord>.unmodifiable(_records);
}
