#!/usr/bin/env python3
"""Cuts Material Symbols Rounded down to the symbols the plugins can use.

    build_font.py material-symbols-rounded.woff2 OLD_ICONS.txt OUT_DIR

The first file is in the npm package material-symbols (Apache 2.0). OLD_ICONS
lists names of Flutter's Icons in use, one a line. Needs fonttools and brotli.

Writes an outlined and a filled font and symbols.json. Both are static, at
weight 400 and optical size 24, which is how Android's own drawables are cut:
an IconData then says by itself whether it is filled, wherever it is passed,
and the sliders that paint their icon as text get the same drawing as Icon.
"""
import json
import re
import sys
from pathlib import Path

from fontTools import subset
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

sys.path.insert(0, str(Path(__file__).parent))
from icon_table import PLACES, RENAMED, SPARE  # noqa: E402

FAMILY = 'MaterialSymbolsRounded'


def symbol_glyphs(font):
    """Symbol name -> glyph name, read from the ligatures."""
    letters = {}
    for code, glyph in font.getBestCmap().items():
        letters.setdefault(glyph, code)
    found = {}
    for lookup in font['GSUB'].table.LookupList.Lookup:
        for table in lookup.SubTable:
            table = getattr(table, 'ExtSubTable', table)
            for first, ligatures in getattr(table, 'ligatures', {}).items():
                for ligature in ligatures:
                    parts = [first, *ligature.Component]
                    name = ''.join(chr(letters[p]) for p in parts).lower()
                    if ligature.LigGlyph in letters:
                        found[name] = (ligature.LigGlyph, letters[ligature.LigGlyph])
    return found


def cut(source, codes, filled):
    font = TTFont(source)
    options = subset.Options(layout_features=[], hinting=False, notdef_outline=True)
    options.drop_tables += ['STAT', 'prep', 'gasp']
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=codes)
    subsetter.subset(font)
    font = instancer.instantiateVariableFont(
        font, {'FILL': filled, 'GRAD': 0, 'opsz': 24, 'wght': 400})
    # The drawings fill the em square; make the line do the same, so a symbol
    # sits in the middle of its box as an old icon does.
    em = font['head'].unitsPerEm
    font['hhea'].ascent, font['hhea'].descent, font['hhea'].lineGap = em, 0, 0
    os2 = font['OS/2']
    os2.sTypoAscender, os2.sTypoDescender, os2.sTypoLineGap = em, 0, 0
    os2.usWinAscent, os2.usWinDescent = em, 0
    family = FAMILY + ('Filled' if filled else '')
    for record in font['name'].names:
        if record.nameID in (1, 4, 6, 16):
            record.string = family
    font.flavor = None
    return font


def outline(font, code):
    pen = DecomposingRecordingPen(font.getGlyphSet())
    font.getGlyphSet()[font.getBestCmap()[code]].draw(pen)
    return [(op, [p and (round(p[0]), round(p[1])) for p in points])
            for op, points in pen.value]


def same(a, b):
    """Whether two outlines look alike; rounding moves points by a unit."""
    return len(a) == len(b) and all(
        x[0] == y[0] and all(
            (p is None) == (q is None)
            and (p is None or max(abs(p[0] - q[0]), abs(p[1] - q[1])) <= 2)
            for p, q in zip(x[1], y[1]))
        for x, y in zip(a, b))


def main():
    source, listed, out = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
    glyphs = symbol_glyphs(TTFont(source))
    wanted = {*RENAMED.values(), *SPARE, *(p[3] for p in PLACES if p[3])}
    for name in listed.read_text().split():
        base = re.sub(r'_(rounded|sharp)$', '', name)
        if base not in RENAMED:
            base = re.sub(r'_(outlined|outline)$', '', base)
        wanted.add(RENAMED.get(base, base))
    missing = sorted(wanted - glyphs.keys())
    if missing:
        sys.exit(f'Not in Material Symbols: {", ".join(missing)}')
    codes = {name: glyphs[name][1] for name in sorted(wanted)}
    plain = cut(source, codes.values(), 0)
    filled = cut(source, codes.values(), 1)
    differ = {name: not same(outline(plain, code), outline(filled, code))
              for name, code in codes.items()}
    # What looks the same filled needs only one of them.
    options = subset.Options(layout_features=[], notdef_outline=True)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=[codes[n] for n in codes if differ[n]])
    subsetter.subset(filled)
    out.mkdir(parents=True, exist_ok=True)
    plain.save(out / f'{FAMILY}.ttf')
    filled.save(out / f'{FAMILY}Filled.ttf')
    Path(__file__).with_name('symbols.json').write_text(json.dumps(
        {n: [f'{codes[n]:04x}', differ[n]] for n in codes}, indent=0) + '\n')
    print(f'{len(codes)} symbols, {sum(differ.values())} of them also filled')


main()
