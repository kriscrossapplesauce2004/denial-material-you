import 'dart:math' as math;
import 'dart:typed_data';

import 'osk_model.dart';

/// How readily the keyboard puts another word in place of the typed one.
enum OskCorrection { careful, normal, bold }

/// What the engine needs to know of the word being typed.
class OskQuestion {
  const OskQuestion({
    required this.word,
    this.before = '',
    this.fromStart = true,
    this.touches = const [],
    this.manualCapital = false,
    this.correction = OskCorrection.normal,
    this.next = true,
  });

  final String word;

  /// The text before [word], as far as the keyboard knows it: all of it
  /// when [fromStart].
  final String before;
  final bool fromStart;

  /// Where each letter of [word] was touched: how far from the middle of
  /// its key, across in keys and down in rows. Not finite where unknown.
  final List<(double, double)> touches;

  /// The capital is the person's own: probably a name.
  final bool manualCapital;
  final OskCorrection correction;

  /// Offers the word after, when none is being typed.
  final bool next;
}

class OskAnswer {
  const OskAnswer({
    this.correction,
    this.suggestions = const [],
    this.odds,
    this.ahead,
  });

  /// What a space puts in place of the word.
  final String? correction;
  final List<String> suggestions;

  /// The chance of each letter to come next, and last the apostrophe's.
  final Float64List? odds;

  /// The same once one more letter is typed, a row for each letter.
  final Float64List? ahead;
}

/// The letters that may come after [word], where [before] stands before it.
class OskOdds {
  const OskOdds(this.before, this.word, this.now, this.ahead);

  final String before, word;
  final Float64List now, ahead;

  /// Less likely than this is as likely as this: anything may be typed.
  static const least = 0.0015;

  /// The chance of each letter after [word], from one letter behind too.
  /// Null when these are the odds of another word.
  double Function(String letter)? after(String before, String word) {
    if (before != this.before) return null;
    final lower = word.toLowerCase(), own = this.word.toLowerCase();
    final int row;
    if (lower == own) {
      row = -1;
    } else if (lower.length == own.length + 1 && lower.startsWith(own)) {
      row = lower.codeUnitAt(own.length) - 0x61;
      if (row < 0 || row > 25) return null;
    } else {
      return null;
    }
    return (letter) {
      final code = letter.length == 1 ? letter.codeUnitAt(0) - 0x61 : -1;
      if (code < 0 || code > 25) return least;
      final chance = row < 0 ? now[code] : ahead[row * 27 + code];
      return math.max(chance, least);
    };
  }

  /// How unlikely a touch [dx] keys and [dy] rows from the middle of a key
  /// is meant for it, when its letter has this [chance].
  static double cost(double dx, double dy, double chance) =>
      (dx * dx + dy * dy * 1.5625) / (2 * 0.24 * 0.24) - math.log(chance);

  /// A touch this near the middle of a key means that key.
  static bool sure(double dx, double dy) => dx.abs() < 0.26 && dy.abs() < 0.3;
}

/// A word this person wrote.
class OskLesson {
  const OskLesson({
    required this.word,
    this.before = '',
    this.fromStart = true,
    this.ownCapital = false,
    this.insteadOf,
  });

  final String word, before;
  final bool fromStart, ownCapital;

  /// The correction they took back to have [word] stand.
  final String? insteadOf;
}

/// What this person writes: words and pairs of words, with their counts.
class OskMemory {
  OskMemory([Object? saved]) {
    if (saved is! Map) return;
    void take(Object? from, Map<String, int> to) {
      if (from is! Map) return;
      for (final MapEntry(:key, :value) in from.entries) {
        if (key is String && value is int && value > 0) to[key] = value;
      }
    }

    take(saved['words'], words);
    take(saved['pairs'], pairs);
    if (saved['kept'] case final List<Object?> words) {
      kept.addAll(words.whereType<String>());
    }
    _total = words.values.fold(0, (sum, count) => sum + count);
  }

  static const _mostWords = 3000;
  static const _mostPairs = 8000;

  /// A word this person wrote this often is one.
  static const known = 2;

  /// The words as they were written last, by count.
  final Map<String, int> words = {};
  final Map<String, int> pairs = {};
  final Map<String, String> _written = {};
  int _total = 0;

  /// Words this person took a correction of back for.
  final Set<String> kept = {};

  bool get isEmpty => words.isEmpty && pairs.isEmpty;

  Map<String, Object> toJson() => {
    'words': words,
    'pairs': pairs,
    'kept': kept.toList(),
  };

  void keep(String word) {
    kept.add(word.toLowerCase());
    if (kept.length > 500) kept.remove(kept.first);
  }

  bool knows(String word) => count(word) >= known;

  void learn(String? before, String word, {int times = 1}) {
    words[word] = (words[word] ?? 0) + times;
    _total += times;
    _written.clear();
    if (before != null) {
      final pair = '${before.toLowerCase()} ${word.toLowerCase()}';
      pairs[pair] = (pairs[pair] ?? 0) + times;
    }
    if (words.length > _mostWords) {
      _halve(words);
      _total = words.values.fold(0, (sum, count) => sum + count);
    }
    if (pairs.length > _mostPairs) _halve(pairs);
  }

  /// Old habits fade: what was written once and never again goes first.
  static void _halve(Map<String, int> counts) {
    counts
      ..updateAll((_, count) => count ~/ 2)
      ..removeWhere((_, count) => count == 0);
  }

  /// Takes one use of [word] back.
  void unlearn(String? before, String word) {
    void less(Map<String, int> counts, String key) {
      final count = counts[key];
      if (count == null) return;
      count > 1 ? counts[key] = count - 1 : counts.remove(key);
    }

    if (words.containsKey(word)) _total--;
    less(words, word);
    if (before != null) {
      less(pairs, '${before.toLowerCase()} ${word.toLowerCase()}');
    }
    _written.clear();
  }

  /// [word] as this person writes it, when they do.
  String? written(String word) {
    if (_written.isEmpty) {
      for (final word in words.keys) {
        final lower = word.toLowerCase();
        final other = _written[lower];
        if (other == null || words[other]! < words[word]!) {
          _written[lower] = word;
        }
      }
    }
    return _written[word.toLowerCase()];
  }

  int count(String word) => words[written(word)] ?? 0;

  double chance(String? before, String word) {
    final own = count(word) / (_total + 60);
    if (before == null) return own;
    final lower = before.toLowerCase();
    final pair = pairs['$lower ${word.toLowerCase()}'] ?? 0;
    return (pair + 3 * own) / (count(before) + 3);
  }
}

/// Numbers the engine weighs by, all in nats: a cost of c is as unlikely as
/// e^-c. They were fitted on typed test sentences.
class OskWeights {
  const OskWeights({
    this.spread = 0.32,
    this.slip = 9,
    this.missing = 4.2,
    this.missingTwin = 3.2,
    this.missingApostrophe = 0.6,
    this.extra = 6.4,
    this.extraTwin = 3.6,
    this.swap = 3.8,
    this.gap = 5.5,
    this.unknown = 11,
    this.unknownLetter = 1.3,
    this.language = 0.88,
    this.margin = 1.5,
    this.wordMargin = 10,
    this.reach = 2,
    this.letterReach = 1.1,
    this.wordReach = 6,
    this.alone = 0.25,
  });

  /// How far touches scatter around a key's middle, in keys.
  final double spread;

  /// Another key altogether, a letter left out, one too many, two swapped.
  final double slip, missing, missingTwin, missingApostrophe;
  final double extra, extraTwin, swap;

  /// A space left out.
  final double gap;

  /// A word nobody knows, and each of its letters.
  final double unknown, unknownLetter;
  final double language;

  /// How much likelier another word must be, over one nobody knows and
  /// over a real one.
  final double margin, wordMargin;

  /// How far from the touches another word may be: for one nobody knows, and
  /// for each of its letters, and for a real one.
  final double reach, letterReach, wordReach;

  /// How much of a word's chance is its own, whatever stands before it.
  final double alone;
}

class _Guess {
  _Guess(
    this.text,
    this.fits,
    double language, {
    this.whole = true,
    this.capitals = false,
  }) : score = fits + language;

  final String text;

  /// What the touches say against it, and that with what the words say.
  final double fits, score;

  /// Not a longer word that only starts this way.
  final bool whole;
  final bool capitals;
}

/// Reads a word from where the fingers landed and what was written before.
class OskEngine {
  OskEngine(this.model, {OskMemory? memory, this.weights = const OskWeights()})
    : memory = memory ?? OskMemory();

  final OskModel model;
  OskMemory memory;
  final OskWeights weights;

  /// For fitting [weights]: the cost of the typed word, whether it is one,
  /// and the guesses.
  void Function(
    double plain,
    double literal,
    bool isWord,
    List<(String, double, double)> guesses,
  )?
  onRead;

  /// How much of a guess goes by this person's own habits.
  static const _habit = 0.25;

  /// The middle of each key on a US board, in keys.
  static final _x = Float64List(27), _y = Float64List(27);

  /// A row is this much higher than a key is wide.
  static const _row = 1.25;

  static const _rows = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  List<String> _board = const [];

  /// Where the letters are, a row a string; those of another alphabet, or
  /// with an accent, have no place.
  void place(List<List<String>> rows) {
    final board = [for (final row in rows) row.join()];
    if (board.length == _board.length &&
        board.indexed.every((row) => row.$2 == _board[row.$1])) {
      return;
    }
    _board = board;
    _x.fillRange(0, 27, double.nan);
    _y.fillRange(0, 27, double.nan);
    final widest = rows.fold(0, (most, row) => math.max(most, row.length));
    for (final (down, row) in rows.indexed) {
      for (final (across, letter) in row.indexed) {
        final code = letter.codeUnitAt(0) - 0x61;
        if (letter.length != 1 || code < 0 || code > 25) continue;
        _x[code] = (widest - row.length) / 2 + across;
        _y[code] = down * _row;
      }
    }
  }

  void _ensurePlaced() {
    if (_board.isEmpty) place([for (final row in _rows) row.split('')]);
  }

  static final _ends = RegExp(r'[.!?\n]');
  static final _token = RegExp(r"[A-Za-zÀ-ÖØ-öø-ÿ']+|[0-9]+");

  /// The two words before the one being typed.
  ({int first, int second, String? last}) context(
    String before, {
    bool fromStart = true,
  }) {
    final from = before.lastIndexOf(_ends) + 1;
    final tokens = [
      for (final match in _token.allMatches(before, from)) match[0]!,
    ];
    final starts = fromStart || from > 0;
    int number(int back) => tokens.length < back
        ? starts && tokens.length == back - 1
              ? oskSentenceStart
              : oskUnknownWord
        : model.numberOf(tokens[tokens.length - back]);
    return (
      first: number(2),
      second: number(1),
      last: tokens.isEmpty ? null : tokens.last,
    );
  }

  double _chance(int first, int second, String? last, int word) {
    final common =
        (1 - weights.alone) * model.chance(first, second, word) +
        weights.alone * model.chanceOf(word);
    if (memory.isEmpty) return common;
    return (1 - _habit) * common +
        _habit * memory.chance(last, model.words[word]);
  }

  double _cost(double chance) => -math.log(math.max(chance, 1e-12));

  OskAnswer answer(OskQuestion question) {
    _ensurePlaced();
    final (:first, :second, :last) = context(
      question.before,
      fromStart: question.fromStart,
    );
    final typed = question.word;
    if (typed.isEmpty) {
      final odds = _odds(const [], first, second);
      return OskAnswer(
        suggestions: question.next ? _following(first, second, last) : const [],
        odds: odds?.now,
        ahead: odds?.ahead,
      );
    }
    final keys = oskKeysOf(typed);
    if (keys == null || keys.length > 24) return const OskAnswer();
    final style = _Style.of(typed);
    final n = keys.length;

    // How badly each touch fits each key.
    final fit = List.generate(n, (_) => Float64List(27));
    final downs = Float64List(n), acrosses = Float64List(n);
    var plain = 0.0;
    final spread = 2 * weights.spread * weights.spread;
    for (var i = 0; i < n; i++) {
      final key = keys[i];
      var x = _x[key], y = _y[key];
      if (i < question.touches.length &&
          question.touches[i].$1.isFinite &&
          question.touches[i].$2.isFinite) {
        x += question.touches[i].$1;
        y += question.touches[i].$2 * _row;
      }
      acrosses[i] = x;
      downs[i] = y;
      for (var other = 0; other < 27; other++) {
        final dx = _x[other] - x, dy = _y[other] - y;
        final far = (dx * dx + dy * dy) / spread;
        fit[i][other] = far.isFinite ? math.min(far, weights.slip) : 12;
      }
      if (key == 26 || !_x[key].isFinite) fit[i][key] = 0;
      plain += fit[i][key];
    }

    final guesses = <String, _Guess>{};
    void offer(_Guess guess) {
      final other = guesses[guess.text];
      if (other == null || guess.score < other.score) {
        guesses[guess.text] = guess;
      }
    }

    double cost(int word) =>
        weights.language * _cost(_chance(first, second, last, word));

    // Whole words near what was typed.
    final search = _Search(this, keys, fit, plain)..run();
    for (final (node, fits) in search.found) {
      for (var i = model.low[node]; i < model.own[node]; i++) {
        final word = model.wordAt(i);
        if (model.offensive(word)) continue;
        offer(
          _Guess(
            model.words[word],
            fits,
            cost(word),
            capitals: _hasCapitals(model.words[word]),
          ),
        );
      }
    }
    // This person's own words, which the model may not have.
    for (final MapEntry(key: word, value: times) in memory.words.entries) {
      if (times < OskMemory.known || model.numberOf(word) >= 0) continue;
      final own = oskKeysOf(word);
      if (own == null || (own.length - n).abs() > 2) continue;
      final fits = search.compare(own);
      if (fits > search.most) continue;
      offer(
        _Guess(
          word,
          fits,
          _cost(_habit * memory.chance(last, word)),
          capitals: _hasCapitals(word),
        ),
      );
    }
    _split(keys, fit, acrosses, downs, plain, first, second, last, offer);

    // The word as typed.
    final number = model.numberOf(typed);
    final written = number >= 0 ? model.words[number] : null;
    final habit =
        memory.kept.contains(typed.toLowerCase()) ||
        number < 0 && memory.knows(typed);
    // "monday" is not how Monday is written, but "Hello" is hello.
    final isWord =
        habit ||
        (written != null &&
            (written == typed ||
                !_hasCapitals(written) ||
                style == _Style.upper));
    final double literal;
    if (isWord) {
      literal =
          plain +
          (number >= 0
              ? cost(number)
              : _cost(_habit * memory.chance(last, typed)));
    } else {
      literal =
          plain +
          weights.unknown +
          weights.unknownLetter * n -
          (question.manualCapital ? 4 : 0);
    }

    // Longer words that start this way, for the strip.
    _complete(search, first, second, last, offer);

    final sorted = guesses.values.toList()
      ..sort((a, b) => a.score.compareTo(b.score));
    onRead?.call(plain, literal, isWord, [
      for (final guess in sorted)
        if (guess.whole) (guess.text, guess.fits, guess.score),
    ]);
    final name = question.manualCapital && style != _Style.lower;
    String shown(_Guess guess) => guess.capitals && style != _Style.upper
        ? guess.text
        : style.apply(guess.text);

    String? correction;
    final shortcut = habit ? null : model.shortcuts[typed.toLowerCase()];
    if (shortcut != null && (!name || _hasCapitals(shortcut))) {
      correction = _hasCapitals(shortcut) ? shortcut : style.apply(shortcut);
    } else if (n > 1 && !habit && style != _Style.mixed) {
      final reach =
          plain +
          (isWord
              ? weights.wordReach
              : weights.reach + weights.letterReach * n);
      final best = sorted
          .where(
            (guess) =>
                guess.whole && guess.fits <= reach && (!name || guess.capitals),
          )
          .firstOrNull;
      final ease = switch (question.correction) {
        OskCorrection.careful => 3.0,
        OskCorrection.normal => 0.0,
        OskCorrection.bold => -1.5,
      };
      final margin = isWord ? weights.wordMargin + ease : weights.margin + ease;
      if (best != null && literal - best.score >= margin) {
        correction = shown(best);
      }
    }
    if (correction == typed) correction = null;
    final suggestions = <String>[];
    for (final guess in sorted) {
      final text = shown(guess);
      if (text == typed || text == correction || suggestions.contains(text)) {
        continue;
      }
      suggestions.add(text);
      if (suggestions.length == 4) break;
    }
    final odds = _odds(keys, first, second);
    return OskAnswer(
      correction: correction,
      suggestions: suggestions,
      odds: odds?.now,
      ahead: odds?.ahead,
    );
  }

  /// How likely each letter is after [word].
  Float64List? oddsAfter(String word, String before) {
    final keys = oskKeysOf(word);
    final (:first, :second, last: _) = context(before);
    return keys == null ? null : _odds(keys, first, second)?.now;
  }

  void learn(OskLesson lesson) {
    var last = context(lesson.before, fromStart: lesson.fromStart).last;
    void each(String text, void Function(String? before, String word) apply) {
      var before = last;
      for (final word in text.split(' ')) {
        final keys = oskKeysOf(word);
        if (keys == null || keys.isEmpty || keys.length > 24) return;
        final number = model.numberOf(word);
        final style = _Style.of(word);
        final written = number >= 0
            ? model.words[number]
            : style == _Style.capital && !lesson.ownCapital
            ? word.toLowerCase()
            : word;
        apply(before, written);
        before = written;
      }
    }

    if (lesson.insteadOf case final other?) {
      each(other, memory.unlearn);
      memory.keep(lesson.word);
    }
    each(
      lesson.word,
      (before, word) => memory.learn(
        before,
        word,
        times: lesson.insteadOf == null ? 1 : OskMemory.known,
      ),
    );
  }

  static bool _hasCapitals(String word) => word != word.toLowerCase();

  /// Two words with no space between, or a letter where the space was meant.
  void _split(
    List<int> keys,
    List<Float64List> fit,
    Float64List acrosses,
    Float64List downs,
    double plain,
    int first,
    int second,
    String? last,
    void Function(_Guess guess) offer,
  ) {
    final n = keys.length;
    int likeliest(int from, int to) {
      if (to - from > 1 || keys[from] == 0 || keys[from] == 8) {
        final node = model.find(keys, from, to);
        if (node < 0) return -1;
        var best = -1;
        for (var i = model.low[node]; i < model.own[node]; i++) {
          final word = model.wordAt(i);
          if (model.offensive(word)) continue;
          if (best < 0 || model.chanceOf(word) > model.chanceOf(best)) {
            best = word;
          }
        }
        return best;
      }
      return -1;
    }

    void both(int end, int start, double fits) {
      final left = likeliest(0, end);
      if (left < 0) return;
      final right = likeliest(start, n);
      if (right < 0) return;
      final words = '${model.words[left]} ${model.words[right]}';
      offer(
        _Guess(
          words,
          fits,
          weights.language *
              (_cost(_chance(first, second, last, left)) +
                  _cost(_chance(second, left, model.words[left], right))),
          capitals: _hasCapitals(words),
        ),
      );
    }

    for (var i = 1; i < n; i++) {
      if (n > 3) both(i, i, plain + weights.gap);
      // The space bar is under the middle of the last row.
      if (i < n - 1 && downs[i] > 1.5 * _row) {
        final down = 3 * _row - downs[i];
        final aside = math.max(0.0, (acrosses[i] - 4.6).abs() - 1.9);
        final far =
            (down * down + aside * aside) /
            (2 * weights.spread * weights.spread);
        both(
          i,
          i + 1,
          plain - fit[i][keys[i]] + math.min(far, weights.slip) + 0.5,
        );
      }
    }
  }

  void _complete(
    _Search search,
    int first,
    int second,
    String? last,
    void Function(_Guess guess) offer,
  ) {
    double lost(int length) => 1.2 + 0.35 * (length - search.keys.length);
    void add(int word, double fits) {
      if (model.offensive(word)) return;
      final text = model.words[word];
      offer(
        _Guess(
          text,
          fits,
          lost(text.length) + _cost(_chance(first, second, last, word)),
          whole: false,
          capitals: _hasCapitals(text),
        ),
      );
    }

    final starts = search.starts..sort((a, b) => a.$2.compareTo(b.$2));
    for (final (node, fits) in starts.take(6)) {
      for (final word in _likeliest(node, 4)) {
        add(word, fits);
      }
    }
    // Words often written after the one before.
    final node = model.find(search.keys);
    if (node < 0) return;
    final low = model.own[node], high = model.high[node];
    model.followers(first, second, (word, chance) {
      final place = model.placeOf(word);
      if (place >= low && place < high && chance > 1e-4) {
        add(word, search.plain);
      }
    });
    for (final MapEntry(key: word, value: times) in memory.words.entries) {
      if (times < OskMemory.known || model.numberOf(word) >= 0) continue;
      final own = oskKeysOf(word);
      if (own == null || own.length <= search.keys.length) continue;
      if (search.keys.indexed.any((key) => own[key.$1] != key.$2)) continue;
      offer(
        _Guess(
          word,
          search.plain,
          lost(own.length) + _cost(_habit * memory.chance(last, word)),
          whole: false,
          capitals: _hasCapitals(word),
        ),
      );
    }
  }

  /// The [count] likeliest words below [node].
  List<int> _likeliest(int node, int count) {
    final found = <int>[];
    final open = <(double, int, int)>[];
    void push(double chance, int node, int word) {
      var at = open.length;
      open.add((chance, node, word));
      while (at > 0 && open[at - 1].$1 > chance) {
        open[at] = open[at - 1];
        at--;
      }
      open[at] = (chance, node, word);
    }

    for (var below = model.child[node]; below >= 0; below = model.next[below]) {
      push(model.best[below], below, -1);
    }
    while (open.isNotEmpty && found.length < count) {
      final (_, at, word) = open.removeLast();
      if (word >= 0) {
        found.add(word);
        continue;
      }
      for (var i = model.low[at]; i < model.own[at]; i++) {
        final word = model.wordAt(i);
        push(model.chanceOf(word), -1, word);
      }
      for (var below = model.child[at]; below >= 0; below = model.next[below]) {
        push(model.best[below], below, -1);
      }
    }
    return found;
  }

  /// The words most often written next.
  List<String> _following(int first, int second, String? last) {
    final chances = <String, double>{};
    model.followers(first, second, (word, chance) {
      if (model.offensive(word)) return;
      final text = model.words[word];
      chances[text] = (chances[text] ?? 0) + (1 - _habit) * chance;
    });
    if (last != null) {
      final start = '${last.toLowerCase()} ';
      for (final pair in memory.pairs.keys) {
        if (!pair.startsWith(start)) continue;
        final word = pair.substring(start.length);
        final number = model.numberOf(word);
        final text =
            memory.written(word) ?? (number >= 0 ? model.words[number] : word);
        chances[text] =
            (chances[text] ?? 0) + _habit * memory.chance(last, word);
      }
    }
    final sorted = chances.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final MapEntry(:key) in sorted.take(3)) key];
  }

  /// How likely each letter is after [keys].
  ({Float64List now, Float64List ahead})? _odds(
    List<int> keys,
    int first,
    int second,
  ) {
    final node = model.find(keys);
    if (node < 0) return null;
    final odds = Float64List(27), ahead = Float64List(27 * 27);
    final low = model.own[node], high = model.high[node];
    final nodes = <int>[
      for (var below = model.child[node]; below >= 0; below = model.next[below])
        below,
    ];
    final left = model.followers(first, second, (word, chance) {
      final place = model.placeOf(word);
      if (place < low || place >= high) return;
      for (final below in nodes) {
        if (place < model.high[below]) {
          final row = model.symbol[below];
          odds[row] += chance;
          if (place < model.own[below]) return;
          var after = model.child[below];
          while (after >= 0 && place >= model.high[after]) {
            after = model.next[after];
          }
          if (after >= 0) ahead[row * 27 + model.symbol[after]] += chance;
          return;
        }
      }
    });
    for (final below in nodes) {
      final row = model.symbol[below];
      odds[row] += left * model.mass[below];
      var sum = 0.0;
      for (
        var after = model.child[below];
        after >= 0;
        after = model.next[after]
      ) {
        sum += ahead[row * 27 + model.symbol[after]] +=
            left * model.mass[after];
      }
      if (sum <= 0) continue;
      for (var i = 0; i < 27; i++) {
        ahead[row * 27 + i] /= sum;
      }
    }
    final whole = odds.fold(0.0, (sum, chance) => sum + chance);
    if (whole <= 0) return null;
    for (var i = 0; i < 27; i++) {
      odds[i] /= whole;
    }
    return (now: odds, ahead: ahead);
  }
}

enum _Style {
  lower,
  capital,
  upper,
  mixed;

  static _Style of(String word) {
    final lower = word.toLowerCase();
    if (word == lower) return _Style.lower;
    final rest = word.substring(1);
    if (rest == lower.substring(1)) return _Style.capital;
    return word == word.toUpperCase() ? _Style.upper : _Style.mixed;
  }

  String apply(String word) => switch (this) {
    _Style.lower || _Style.mixed => word,
    _Style.upper => word.toUpperCase(),
    _Style.capital => word[0].toUpperCase() + word.substring(1),
  };
}

/// Walks the tree of words with one row of edit costs for each letter.
class _Search {
  _Search(this.engine, this.keys, this.fit, this.plain)
    : n = keys.length,
      most = plain + math.min(13, 3.5 + 1.6 * keys.length);

  final OskEngine engine;
  final List<int> keys;
  final List<Float64List> fit;

  /// The cost of the word as it was typed.
  final double plain;
  final int n;

  /// Costlier than this is another word altogether.
  final double most;

  final List<(int, double)> found = [];
  final List<(int, double)> starts = [];
  late final List<Float64List> _rowsOf = List.generate(
    n + 4,
    (_) => Float64List(n + 1),
  );
  late final Float64List _extra = Float64List.fromList([
    for (var i = 0; i < n; i++)
      i > 0 && keys[i] == keys[i - 1]
          ? engine.weights.extraTwin
          : engine.weights.extra,
  ]);
  final List<int> _path = [];

  void _begin() {
    final row = _rowsOf[0];
    row[0] = 0;
    for (var i = 1; i <= n; i++) {
      row[i] = row[i - 1] + _extra[i - 1];
    }
    _path.clear();
  }

  /// Fills the row under [_path], which ends in [key]; the least cost in it.
  double _step(int depth, int key) {
    final weights = engine.weights;
    final above = _rowsOf[depth], row = _rowsOf[depth + 1];
    final before = depth > 0 ? _path[depth - 1] : -1;
    final missing = key == 26
        ? weights.missingApostrophe
        : key == before
        ? weights.missingTwin
        : weights.missing;
    row[0] = above[0] + missing;
    var least = row[0];
    for (var i = 1; i <= n; i++) {
      var value = above[i - 1] + fit[i - 1][key];
      final left = above[i] + missing;
      if (left < value) value = left;
      final more = row[i - 1] + _extra[i - 1];
      if (more < value) value = more;
      if (i > 1 &&
          before >= 0 &&
          before != key &&
          keys[i - 1] == before &&
          keys[i - 2] == key) {
        final swapped =
            _rowsOf[depth - 1][i - 2] +
            weights.swap +
            fit[i - 1][before] +
            fit[i - 2][key];
        if (swapped < value) value = swapped;
      }
      row[i] = value;
      if (value < least) least = value;
    }
    return least;
  }

  void run() {
    _begin();
    _walk(0, 0);
  }

  void _walk(int parent, int depth) {
    if (depth >= n + 3) return;
    final model = engine.model;
    for (var node = model.child[parent]; node >= 0; node = model.next[node]) {
      _path.length = depth;
      _path.add(model.symbol[node]);
      if (_step(depth, model.symbol[node]) > most) continue;
      final cost = _rowsOf[depth + 1][n];
      if (cost <= most) {
        if (model.own[node] > model.low[node]) found.add((node, cost));
        if (cost <= plain + 5 && depth + 1 >= n - 1) starts.add((node, cost));
      }
      _walk(node, depth + 1);
    }
  }

  /// The cost of reading [word] in what was typed.
  double compare(List<int> word) {
    _begin();
    for (final (depth, key) in word.indexed) {
      _path.add(key);
      if (_step(depth, key) > most) return double.infinity;
    }
    return _rowsOf[word.length][n];
  }
}
