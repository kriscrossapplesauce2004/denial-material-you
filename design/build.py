#!/usr/bin/env python3
"""Inline subset fonts and the icon map into the mockup.

src.html carries three placeholders: __SANS__ and __ICONS__ (base64 font data)
and __ICONMAP__ (a JSON object of icon name -> private-use character). Icons are
listed once, in the ICON_NAMES array inside src.html.
"""
import base64, io, json, re, sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools import subset

HERE = Path(__file__).parent
SANS = "/usr/local/share/fonts/g/GoogleSansFlex_VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf"
SYMS = "/usr/share/fonts/ttf-material-symbols-variable/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"


def subset_font(path, unicodes):
    font = TTFont(path)
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    opts.hinting = False
    s = subset.Subsetter(opts)
    s.populate(unicodes=unicodes)
    s.subset(font)
    buf = io.BytesIO()
    font.save(buf)
    return base64.b64encode(buf.getvalue()).decode()


src = (HERE / "src.html").read_text()
names = json.loads(re.search(r"const ICON_NAMES = (\[[^\]]*\]);", src, re.S).group(1).replace("'", '"'))

used = set(re.findall(r'data-i="([a-z0-9_]+)"', src))
used |= set(re.findall(r"""ic\(['"]([a-z0-9_]+)['"]\)""", src))
used |= set(re.findall(r"""icon:\s*['"]([a-z0-9_]+)['"]""", src))
missing = sorted(used - set(names))
if missing:
    sys.exit(f"icons used but not listed in ICON_NAMES: {missing}")

cmap = TTFont(SYMS).getBestCmap()
by_name = {}
for cp, glyph in cmap.items():
    by_name.setdefault(glyph, cp)
unknown = [n for n in names if n not in by_name]
if unknown:
    sys.exit(f"not in Material Symbols: {unknown}")
icon_map = {n: chr(by_name[n]) for n in names}

latin = list(range(0x20, 0x7F)) + list(range(0xA0, 0x100)) + [
    0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2026, 0x2190,
    0x2191, 0x2192, 0x2193, 0x2212, 0x00B7, 0x25CF, 0x2009, 0x202F, 0x2030]
out = (src.replace("__SANS__", subset_font(SANS, latin))
          .replace("__ICONS__", subset_font(SYMS, [by_name[n] for n in names]))
          .replace("__ICONMAP__", json.dumps(icon_map)))
dest = HERE / "denial-material-you.html"
dest.write_text(out)
print(f"{dest} {len(out)/1024:.0f} KB, {len(names)} icons")
