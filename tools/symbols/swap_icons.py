#!/usr/bin/env python3
"""Turns a plugin's Material Icons into Material Symbols Rounded.

    swap_icons.py PLUGIN_DIR [--fonts DIR]

Rewrites Icons.x in lib/ and test/ to the constants of
lib/src/widgets/symbols.dart, which it writes, and adds the fonts, their
license and a test that every constant has a drawing. It only looks for what
is left to change, so it can run again on a plugin that has it already, for
example after a merge brought in new icons.

Icons that come from other plugins are IconData like any other and stay as
they are. icon_table.py says which symbol an icon becomes.
"""
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from icon_table import FILLED, MIRRORED, PLACES, RENAMED  # noqa: E402

SYMBOLS = json.loads((HERE / 'symbols.json').read_text())
FAMILY = 'MaterialSymbolsRounded'
FILES = [f'{FAMILY}.ttf', f'{FAMILY}Filled.ttf', 'MaterialSymbols-LICENSE.txt']
TARGET = Path('lib/src/widgets/symbols.dart')
TEST = Path('test/symbols_font_test.dart')

# Where an icon is drawn next to a flag that says whether it is on:
# (file, what to find, what to put there)
STATES = [
    ('quick_settings_tiles.dart',
     r'Icon\(widget\.icon, color: color, size: size\)',
     'Icon(Symbols.when(widget.icon, on: widget.active && '
     '!QuickTileEditScope.of(context)), color: color, size: size)'),
    ('shade_page.dart',
     r'(Icon\(\s*)icon(,\s*size: 24 \* scale,\s*color: marked)',
     r'\1Symbols.when(icon, on: marked)\2'),
    ('google_level_popup.dart',
     r'(Icon\(\s*)icon(,\s*size: 20,\s*color: active)',
     r'\1Symbols.when(icon, on: active)\2'),
    ('osk_emoji.dart',
     r'(Icon\(\s*)section\.icon,',
     r'\1Symbols.when(section.icon, on: index == selected),'),
    ('qs_tiles.dart',
     r'Icon\(icon, size: 22, color: ink\),',
     'Icon(Symbols.when(icon, on: on), size: 22, color: ink),'),
    ('qs_page.dart',
     r'leading: Icon\(icon, size: 22\)',
     'leading: Icon(Symbols.when(icon, on: selected ?? false), size: 22)'),
    ('phone_shade.dart',
     r'(Icon\(\s*)toggles\[i\]\.icon,',
     r'\1Symbols.when(toggles[i].icon, on: toggles[i].active),'),
    ('phone_shade.dart',
     r'Icon\(icon, size: 20, color: fg\)',
     'Icon(Symbols.when(icon, on: active), size: 20, color: fg)'),
    ('convergence_trackpad.dart',
     r'Icon\(icon, size: 15, color: fg\)',
     'Icon(Symbols.when(icon, on: active), size: 15, color: fg)'),
]

ICON = re.compile(r'(?<![\w$])Icons\s*\.\s*(\w+)')


def constant(symbol, filled):
    head, *rest = symbol.split('_')
    if head[0].isdigit():
        head, rest = 'symbol' + head, rest
    name = head + ''.join(p[:1].upper() + p[1:] for p in rest)
    return name + 'Filled' if filled and SYMBOLS[symbol][1] else name


NAMES = {constant(s, f): (s, f and SYMBOLS[s][1])
         for s in SYMBOLS for f in (False, True)}


def pick(name, file, before):
    """The constant for Icons.[name], or None if the table can't say."""
    base = re.sub(r'_(rounded|sharp|outlined)$', '', name)
    outlined = name.endswith('_outlined') or '_outline' in base
    if base not in RENAMED and base not in SYMBOLS:
        base = re.sub(r'_outline$', '', base)
    symbol = RENAMED.get(base, base)
    filled = base in FILLED and not outlined
    for where, near, names, other, look in PLACES:
        if where == file and near in before and (not names or base in names):
            symbol = other or symbol
            filled = filled if look is None else look and not outlined
            break
    return constant(symbol, filled) if symbol in SYMBOLS else None


def library_of(path, text):
    """The file whose imports [text] uses: its own, or that of its library."""
    part = re.search(r"^part of '([^']+)';", text, re.M)
    return (path.parent / part[1]).resolve() if part else path


def without_icons(text):
    """Drops Icons from the import that shows it."""
    def trim(match):
        shown = [n.strip() for n in match[2].split(',') if n.strip()]
        if 'Icons' not in shown:
            return match[0]
        shown.remove('Icons')
        if shown == ['IconData'] and "'package:flutter/widgets.dart';" in text:
            shown = []
        return f'{match[1]} show {", ".join(shown)};\n' if shown else ''
    text = re.sub(r"^(import '[^']+'(?:\s+as\s+\w+)?)\s+show\s+([^;]+);\n",
                  trim, text, flags=re.M)
    return re.sub(r'\n{3,}(?=import |part )', '\n\n', text)


def with_import(text, uri):
    """Adds an import among its like, in order."""
    line = f"import '{uri}';\n"
    if line in text:
        return text
    found = list(re.finditer(r"^import '([^']+)'[^;]*;\n", text, re.M))
    local = ':' not in uri
    like = [m for m in found if (':' not in m[1]) == local
            and not m[1].startswith('dart:')]
    if like:
        # From the last run of them, as some files keep several.
        after = [m for m in like if m[1] < uri]
        at = after[-1].end() if after else like[0].start()
        return text[:at] + line + text[at:]
    at = found[-1].end() if found else 0
    return text[:at] + ('\n' if found else '') + line + text[at:]


def symbols_file(package, used):
    plain = sorted({NAMES[n][0] for n in used}, key=lambda s: constant(s, False))
    out = [f"""import 'package:flutter/widgets.dart' show IconData;

const _package = '{package}';
const _outlined = '{FAMILY}';
const _solid = '{FAMILY}Filled';

/// Material Symbols Rounded, the icons of Android 16, by their own names.
///
/// Android draws an icon outlined, and filled where it stands for something
/// that is on or selected. Written by tools/symbols/swap_icons.py of Denial
/// Material You; a symbol that isn't in the fonts has to be added there.
abstract final class Symbols {{
  /// [icon] as Android draws it for something that is [on] or off. Only turns
  /// the symbols here: an icon of another plugin stays what it is.
  static IconData when(IconData icon, {{required bool on}}) =>
      on && icon.fontFamily == _outlined && icon.fontPackage == _package
      ? _filled[icon.codePoint] ?? icon
      : icon;

  // One symbol a line.
  // dart format off
"""]
    pairs = {}
    for symbol in plain:
        code, twin = SYMBOLS[symbol]
        for filled in ([False, True] if twin else [False]):
            name = constant(symbol, filled)
            mirrored = ', matchTextDirection: true' if symbol in MIRRORED else ''
            family = '_solid' if filled else '_outlined'
            out.append(f'  static const {name} = IconData(0x{code}, '
                       f'fontFamily: {family}, fontPackage: _package{mirrored});\n')
        if twin:
            # Some symbols have two names for one drawing.
            pairs.setdefault(code, constant(symbol, True))
    out.append('\n  /// The filled drawing of each symbol that has one, by its code.\n'
               '  static const Map<int, IconData> _filled = {\n')
    out += [f'    0x{code}: {name},\n' for code, name in pairs.items()]
    out.append('  };\n}\n')
    return ''.join(out)


TEST_FILE = """import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// The characters a font has a drawing for.
Set<int> _characters(String path) {
  final data = ByteData.sublistView(File(path).readAsBytesSync());
  final tables = <String, int>{
    for (var i = 0; i < data.getUint16(4); i++)
      String.fromCharCodes([
        for (var c = 0; c < 4; c++) data.getUint8(12 + i * 16 + c),
      ]): data.getUint32(12 + i * 16 + 8),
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
      r'static const (\\w+) = IconData\\(\\s*0x([0-9a-f]+),\\s*'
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
"""


def add_fonts(plugin, fonts):
    folder = plugin / 'assets/fonts'
    folder.mkdir(parents=True, exist_ok=True)
    for name in FILES:
        if (fonts / name).resolve() != (folder / name).resolve():
            shutil.copyfile(fonts / name, folder / name)
    pubspec = plugin / 'pubspec.yaml'
    text = pubspec.read_text()
    if FAMILY in text:
        return
    entries = ('    # Material Symbols Rounded (Apache 2.0, see\n'
               '    # assets/fonts/MaterialSymbols-LICENSE.txt), outlined and filled.\n')
    for family in (FAMILY, FAMILY + 'Filled'):
        entries += (f'    - family: {family}\n      fonts:\n'
                    f'        - asset: assets/fonts/{family}.ttf\n')
    if re.search(r'^  fonts:\n', text, re.M):
        text = re.sub(r'^  fonts:\n', lambda m: m[0] + entries, text, count=1, flags=re.M)
    else:
        text, count = re.subn(r'^flutter:\n((?:  .*\n?)*)',
                              lambda m: m[0].rstrip('\n') + '\n  fonts:\n' + entries,
                              text, count=1, flags=re.M)
        if not count:
            sys.exit(f'{pubspec} has no flutter section')
    pubspec.write_text(text)


def main():
    args = sys.argv[1:]
    fonts = HERE / '../../plugin/denial_material_you/assets/fonts'
    if '--fonts' in args:
        at = args.index('--fonts')
        fonts = Path(args[at + 1])
        del args[at:at + 2]
    if len(args) != 1:
        sys.exit(__doc__)
    plugin = Path(args[0]).resolve()
    package = re.search(r'^name: (\S+)', (plugin / 'pubspec.yaml').read_text(), re.M)[1]
    target = plugin / TARGET

    old, used, unknown = {}, set(), []
    for path in sorted([*(plugin / 'lib').rglob('*.dart'), *(plugin / 'test').rglob('*.dart')]):
        if path != target:
            old[path.resolve()] = path.read_text()
    new = dict(old)
    done = 0
    for path, text in old.items():
        def swap(match):
            nonlocal done
            name = pick(match[1], path.name, text[max(0, match.start() - 90):match.start()])
            if name is None:
                line = text.count('\n', 0, match.start()) + 1
                unknown.append(f'{path.relative_to(plugin)}:{line} Icons.{match[1]}')
                return match[0]
            done += 1
            return f'Symbols.{name}'
        new[path] = ICON.sub(swap, text)
        for file, find, put in STATES:
            if path.name == file:
                new[path], count = re.subn(find, put, new[path])
                call = re.search(r'Symbols\.when\([^)]*?on: \w+', put)[0]
                if not count and call.split('(')[1] not in re.sub(r'\s+', ' ', new[path]).replace('( ', '('):
                    print(f'{path.relative_to(plugin)}: no place found for "{call}"', file=sys.stderr)
    if unknown:
        print('Left as they are, with no symbol in icon_table.py for them:\n  '
              + '\n  '.join(unknown) + '\nName them there and build the font again.',
              file=sys.stderr)

    # Imports belong to the library, so parts count for the file they are in.
    libraries = {}
    for path, text in new.items():
        libraries.setdefault(library_of(path, text), []).append(text)
        for name in re.findall(r'(?<![\w$])Symbols\.(\w+)', text):
            if name in NAMES:
                used.add(name)
    for path, texts in libraries.items():
        if not any('Symbols.' in t for t in texts):
            continue
        text = new[path]
        if not any(ICON.search(t) for t in texts):
            text = without_icons(text)
        if any(re.search(r'(?<![\w$])Symbols\.\w', t) for t in texts):
            inside = path.is_relative_to(plugin / 'lib')
            text = with_import(text, os.path.relpath(target, path.parent) if inside
                               else f'package:{package}/{TARGET.relative_to("lib")}')
        new[path] = text

    changed = [p for p in new if new[p] != old[p]]
    dart = os.environ.get('DART') or shutil.which('dart')
    # Files that weren't formatted before are left as they are.
    loose = subprocess.run([dart, 'format', '--output=none', *changed], cwd=plugin,
                           capture_output=True, text=True).stdout if dart and changed else ''
    tidy = [p for p in changed if f'Changed {p}\n' not in loose
            and f'Changed {p.relative_to(plugin)}\n' not in loose]
    for path in changed:
        path.write_text(new[path])
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(symbols_file(package, used))
    (plugin / 'test').mkdir(exist_ok=True)
    (plugin / TEST).write_text(TEST_FILE)
    add_fonts(plugin, fonts)
    if dart:
        subprocess.run([dart, 'format', plugin / TEST, *tidy],
                       capture_output=True, check=True)
    else:
        print('No dart in PATH: run dart format on the changed files.', file=sys.stderr)
    print(f'{done} icons in {len(changed)} files, {len(used)} symbols in use')


main()
