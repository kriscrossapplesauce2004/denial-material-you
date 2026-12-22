import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Where a sentence starts, as the word before; see [OskModel.cost].
const oskSentenceStart = 0;

/// A word nobody knows, as the word before.
const oskUnknownWord = -1;

const _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', //
  'ï': 'i', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ÿ': 'y', 'ç': 'c', 'ñ': 'n', //
  'ß': 's',
};

/// The keys that spell [word], as 0 to 25 for the letters and 26 for the
/// apostrophe; null when it takes others.
List<int>? oskKeysOf(String word) {
  final keys = <int>[];
  for (final character in word.toLowerCase().split('')) {
    final code = (_plain[character] ?? character).codeUnitAt(0);
    if (code == 0x27) {
      keys.add(26);
    } else if (code >= 0x61 && code <= 0x7a) {
      keys.add(code - 0x61);
    } else {
      return null;
    }
  }
  return keys;
}

/// The words of the languages in use, how likely each is after the ones
/// before it, and a tree of their spellings. `tools/keyboard/build_model.py`
/// makes the English one; other languages come from Denial's word lists,
/// which know no neighbors.
class OskModel {
  OskModel._();

  /// [english] is the packed model, [lists] Denial's `<language>.words.gz`.
  factory OskModel.load({
    Uint8List? english,
    List<Uint8List> lists = const [],
  }) {
    final model = OskModel._();
    if (english == null) {
      model._startRows(Uint32List(1), Uint8List(1));
    } else {
      model._readPacked(Uint8List.fromList(gzip.decode(english)));
    }
    for (final list in lists) {
      model._readList(list);
    }
    model._buildTree();
    return model;
  }

  /// By number, as they are written; number 0 is the start of a sentence.
  final List<String> words = [''];
  final List<double> _chance = [0];
  final List<bool> _offensive = [false];
  final Map<String, int> _numbers = {};
  final Map<String, String> shortcuts = {};

  // The pairs of word w are those from _pairStart[w] to _pairStart[w + 1],
  // by second word; the triples of pair p in the same way.
  late Uint32List _pairStart;
  late Uint8List _wordBackoff;
  Int32List _pairWord = Int32List(0);
  Uint8List _pairCost = Uint8List(0);
  Uint8List _pairBackoff = Uint8List(0);
  Uint32List _tripleStart = Uint32List(1);
  Int32List _tripleWord = Int32List(0);
  Uint8List _tripleCost = Uint8List(0);

  // The tree. A node holds the words from low to high of [_sorted]; those
  // spelled by the node itself come first.
  late Int32List _sorted;
  late Int32List _place;
  late Int32List child;
  late Int32List next;
  late Uint8List symbol;
  late Int32List low;
  late Int32List own;
  late Int32List high;

  /// The chance of any word below a node, and of its likeliest one.
  late Float64List mass;
  late Float64List best;

  static final _twentieths = Float64List.fromList([
    for (var cost = 0; cost < 256; cost++) math.exp(-cost / 20),
  ]);

  void _startRows(Uint32List starts, Uint8List backoffs) {
    _pairStart = starts;
    _wordBackoff = backoffs;
  }

  void _readPacked(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    if (bytes.length < 20 || latin1.decode(bytes.sublist(0, 4)) != 'DKM1') {
      throw const FormatException('not a keyboard model');
    }
    final count = data.getUint32(4, Endian.little);
    final pairs = data.getUint32(8, Endian.little);
    final triples = data.getUint32(12, Endian.little);
    final fixes = data.getUint32(16, Endian.little);
    var at = 20;
    String text() {
      final end = at + 1 + bytes[at];
      final text = utf8.decode(Uint8List.sublistView(bytes, at + 1, end));
      at = end;
      return text;
    }

    int varint() {
      var value = 0;
      for (var shift = 0; ; shift += 7) {
        final byte = bytes[at++];
        value |= (byte & 127) << shift;
        if (byte < 128) return value;
      }
    }

    for (var i = 0; i < count; i++) {
      final word = text();
      _add(word, math.exp(-bytes[at] / 10), bytes[at + 1] != 0);
      at += 2;
    }
    for (var i = 0; i < fixes; i++) {
      final typed = text();
      shortcuts[typed] = text();
    }
    final starts = Uint32List(count + 2);
    final backoffs = Uint8List(count + 1);
    for (var word = 0; word <= count; word++) {
      starts[word + 1] = starts[word] + data.getUint32(at, Endian.little);
      backoffs[word] = bytes[at + 4];
      at += 5;
    }
    _startRows(starts, backoffs);
    _pairWord = Int32List(pairs);
    _pairCost = Uint8List(pairs);
    _pairBackoff = Uint8List(pairs);
    for (var word = 0; word <= count; word++) {
      var second = 0;
      for (var pair = starts[word]; pair < starts[word + 1]; pair++) {
        _pairWord[pair] = second += varint();
        _pairCost[pair] = bytes[at++];
        _pairBackoff[pair] = bytes[at++];
      }
    }
    _tripleStart = Uint32List(pairs + 1);
    for (var pair = 0; pair < pairs; pair++) {
      _tripleStart[pair + 1] =
          _tripleStart[pair] + (_pairBackoff[pair] == 255 ? 0 : varint());
    }
    _tripleWord = Int32List(triples);
    _tripleCost = Uint8List(triples);
    for (var pair = 0; pair < pairs; pair++) {
      var third = 0;
      for (var i = _tripleStart[pair]; i < _tripleStart[pair + 1]; i++) {
        _tripleWord[i] = third += varint();
        _tripleCost[i] = bytes[at++];
      }
    }
  }

  void _readList(Uint8List packed) {
    final found = <(String, double, bool)>[];
    var whole = 0.0;
    for (final line in const LineSplitter().convert(
      utf8.decode(gzip.decode(packed)),
    )) {
      if (line.startsWith('#')) continue;
      final parts = line.split('\t');
      if (parts.length < 2) continue;
      if (parts[0].startsWith('>')) {
        // A fix in one language may be a word in another.
        shortcuts.putIfAbsent(parts[0].substring(1), () => parts[1]);
        continue;
      }
      final chance = math
          .pow(1.15, (int.tryParse(parts[1]) ?? 0) - 255)
          .toDouble();
      whole += chance;
      found.add((parts[0], chance, parts.length > 2));
    }
    for (final (word, chance, offensive) in found) {
      _add(word, chance / whole, offensive);
    }
    shortcuts.removeWhere((typed, _) => _numbers.containsKey(typed));
  }

  void _add(String word, double chance, bool offensive) {
    final lower = word.toLowerCase();
    final known = _numbers[lower];
    if (known != null) {
      _chance[known] = math.max(_chance[known], chance);
      return;
    }
    _numbers[lower] = words.length;
    words.add(word);
    _chance.add(chance);
    _offensive.add(offensive);
  }

  void _buildTree() {
    final keys = <(String, int)>[
      for (var word = 1; word < words.length; word++)
        if (oskKeysOf(words[word]) case final keys? when keys.isNotEmpty)
          (String.fromCharCodes(keys), word),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    _sorted = Int32List(keys.length);
    _place = Int32List(words.length)..fillRange(0, words.length, -1);
    final children = <int>[-1], nexts = <int>[-1], symbols = <int>[0];
    final lows = <int>[0], owns = <int>[0], highs = <int>[keys.length];
    final path = <int>[0], last = <int>[-1];
    var before = '';
    for (final (place, (key, word)) in keys.indexed) {
      _sorted[place] = word;
      _place[word] = place;
      var shared = 0;
      while (shared < before.length &&
          shared < key.length &&
          before.codeUnitAt(shared) == key.codeUnitAt(shared)) {
        shared++;
      }
      while (path.length > shared + 1) {
        highs[path.removeLast()] = place;
        last.removeLast();
      }
      for (var depth = shared; depth < key.length; depth++) {
        final node = children.length;
        children.add(-1);
        nexts.add(-1);
        symbols.add(key.codeUnitAt(depth));
        lows.add(place);
        owns.add(place);
        highs.add(keys.length);
        if (last.last < 0) {
          children[path.last] = node;
        } else {
          nexts[last.last] = node;
        }
        last.last = node;
        path.add(node);
        last.add(-1);
      }
      owns[path.last] = place + 1;
      before = key;
    }
    child = Int32List.fromList(children);
    next = Int32List.fromList(nexts);
    symbol = Uint8List.fromList(symbols);
    low = Int32List.fromList(lows);
    own = Int32List.fromList(owns);
    high = Int32List.fromList(highs);
    mass = Float64List(children.length);
    best = Float64List(children.length);
    // Children come after their parents.
    for (var node = children.length - 1; node >= 0; node--) {
      for (var i = low[node]; i < own[node]; i++) {
        final chance = _chance[_sorted[i]];
        mass[node] += chance;
        best[node] = math.max(best[node], chance);
      }
      for (var below = child[node]; below >= 0; below = next[below]) {
        mass[node] += mass[below];
        best[node] = math.max(best[node], best[below]);
      }
    }
  }

  /// The number of [word], capitals aside; [oskUnknownWord] for none.
  int numberOf(String word) => _numbers[word.toLowerCase()] ?? oskUnknownWord;

  bool offensive(int word) => _offensive[word];

  double chanceOf(int word) => _chance[word];

  int wordAt(int place) => _sorted[place];

  int placeOf(int word) => _place[word];

  /// The node [keys] lead to; -1 for none.
  int find(List<int> keys, [int from = 0, int? to]) {
    var node = 0;
    for (var i = from; i < (to ?? keys.length); i++) {
      var below = child[node];
      while (below >= 0 && symbol[below] != keys[i]) {
        below = next[below];
      }
      if (below < 0) return -1;
      node = below;
    }
    return node;
  }

  static int _search(Int32List list, int from, int to, int value) {
    var low = from, high = to;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (list[middle] < value) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low < to && list[low] == value ? low : -1;
  }

  int _pair(int first, int second) =>
      first < 0 || first + 1 >= _pairStart.length
      ? -1
      : _search(_pairWord, _pairStart[first], _pairStart[first + 1], second);

  /// The chance of [word] after [first] and [second].
  double chance(int first, int second, int word) {
    var chance = _chance[word];
    if (second < 0 || second + 1 >= _pairStart.length) return chance;
    if (_pairStart[second] == _pairStart[second + 1]) return chance;
    chance *= _twentieths[_wordBackoff[second]];
    final pair = _pair(second, word);
    if (pair >= 0) chance += _twentieths[_pairCost[pair]];
    final context = _pair(first, second);
    if (context < 0 || _pairBackoff[context] == 255) return chance;
    chance *= _twentieths[_pairBackoff[context]];
    final triple = _search(
      _tripleWord,
      _tripleStart[context],
      _tripleStart[context + 1],
      word,
    );
    if (triple >= 0) chance += _twentieths[_tripleCost[triple]];
    return chance;
  }

  /// Calls [each] with the words seen after [first] and [second] and the
  /// part of their chance that comes from there, and returns what is left
  /// of every word's own chance.
  double followers(
    int first,
    int second,
    void Function(int word, double chance) each,
  ) {
    if (second < 0 ||
        second + 1 >= _pairStart.length ||
        _pairStart[second] == _pairStart[second + 1]) {
      return 1;
    }
    var left = 1.0;
    final context = _pair(first, second);
    if (context >= 0 && _pairBackoff[context] != 255) {
      left = _twentieths[_pairBackoff[context]];
      for (var i = _tripleStart[context]; i < _tripleStart[context + 1]; i++) {
        each(_tripleWord[i], _twentieths[_tripleCost[i]]);
      }
    }
    for (var i = _pairStart[second]; i < _pairStart[second + 1]; i++) {
      each(_pairWord[i], left * _twentieths[_pairCost[i]]);
    }
    return left * _twentieths[_wordBackoff[second]];
  }
}
