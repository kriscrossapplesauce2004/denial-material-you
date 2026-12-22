import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// The characters a font has a drawing for.
Set<int> _characters(String path) {
  final data = ByteData.sublistView(File(path).readAsBytesSync());
  final tables = <String, int>{
    for (var i = 0; i < data.getUint16(4); i++)
      String.fromCharCodes([
        for (var c = 0; c < 4; c++) data.getUint8(12 + i * 16 + c),
      ]): data.getUint32(
        12 + i * 16 + 8,
      ),
  };
  final cmap = tables['cmap']!;
  final found = <int>{};
  for (var i = 0; i < data.getUint16(cmap + 2); i++) {
    final at = cmap + data.getUint32(cmap + 4 + i * 8 + 4);
    // Every symbol is in the first plane, which format 4 is for.
    if (data.getUint16(at) != 4) continue;
    final count = data.getUint16(at + 6) ~/ 2;
    int word(int list, int segment) =>
        data.getUint16(at + 14 + list * count * 2 + segment * 2);
    for (var s = 0; s < count; s++) {
      final end = word(0, s);
      final start = data.getUint16(at + 16 + count * 2 + s * 2);
      final delta = data.getUint16(at + 16 + count * 4 + s * 2);
      final offsetAt = at + 16 + count * 6 + s * 2;
      final offset = data.getUint16(offsetAt);
      for (var code = start; code <= end && code != 0xffff; code++) {
        final raw = offset == 0
            ? code
            : data.getUint16(offsetAt + offset + (code - start) * 2);
        if (offset != 0 && raw == 0) continue;
        if ((raw + delta) & 0xffff != 0) found.add(code);
      }
    }
  }
  return found;
}

void main() {
  test('every symbol has a drawing in its font', () {
    final source = File('lib/src/widgets/symbols.dart').readAsStringSync();
    final symbols = RegExp(
      r'static const (\w+) = IconData\(\s*0x([0-9a-f]+),\s*'
      r'fontFamily: (_outlined|_solid)',
    ).allMatches(source).toList();
    expect(symbols, hasLength('= IconData('.allMatches(source).length));
    expect(symbols, isNotEmpty);
    final outlined = _characters('assets/fonts/MaterialSymbolsRounded.ttf');
    final solid = _characters('assets/fonts/MaterialSymbolsRoundedFilled.ttf');
    final missing = [
      for (final symbol in symbols)
        if (!(symbol[3] == '_solid' ? solid : outlined).contains(
          int.parse(symbol[2]!, radix: 16),
        ))
          symbol[1],
    ];
    expect(missing, isEmpty);
  });
}
