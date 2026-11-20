#!/usr/bin/env python3
"""Build converge.html: one standalone page from converge/{page.html,style.css,app.js}.

Inlines Roboto Flex (all axes, Latin subset), the Material Symbols Rounded glyphs
the sources mention, and Denial's Trails wallpaper. Any quoted lowercase word in
the sources that names a Material Symbol is kept, so icons can be built at runtime.
"""
import base64, io, json, re, sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools import subset
from PIL import Image

HERE = Path(__file__).parent
SRC = HERE / "converge"
SANS = "/usr/lib/denial/flutter/data/flutter_assets/packages/denial_flutter_sdk/assets/fonts/roboto_flex/RobotoFlex.ttf"
SYMS = "/usr/share/fonts/ttf-material-symbols-variable/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
WALL = "/usr/lib/denial/flutter/data/flutter_assets/packages/denial_flutter_sdk/assets/wallpapers/trails-h-accent-9-dark.png"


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


page = (SRC / "page.html").read_text()
css = (SRC / "style.css").read_text()
js = (SRC / "app.js").read_text()

cmap = TTFont(SYMS).getBestCmap()
by_name = {}
for cp, glyph in cmap.items():
    by_name.setdefault(glyph, cp)
words = set(re.findall(r"""['"`>]([a-z][a-z0-9_]{1,40})['"`<]""", page + css + js))
words |= set(re.findall(r"""data-i="([a-z0-9_]+)\"""", page))
words |= set(re.findall(r"""ic\(['"]([a-z0-9_]+)['"]\)""", js))
icons = sorted(w for w in words if w in by_name)
want = set(re.findall(r"""ic\(['"]([a-z0-9_]+)['"]\)""", js)) | set(re.findall(r'data-i="([a-z0-9_]+)"', page + js))
missing = sorted(w for w in want if w not in by_name)
if missing:
    sys.exit(f"not in Material Symbols: {missing}")
icon_map = {n: chr(by_name[n]) for n in icons}

latin = list(range(0x20, 0x7F)) + list(range(0xA0, 0x180)) + [
    0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2026, 0x2190,
    0x2191, 0x2192, 0x2193, 0x2212, 0x00B7, 0x25CF, 0x2009, 0x202F, 0x2030, 0x2318, 0x21E7, 0x232B, 0x23CE]

im = Image.open(WALL).convert("RGB")
im.thumbnail((1920, 1920))
buf = io.BytesIO()
im.save(buf, "JPEG", quality=84)
wall = base64.b64encode(buf.getvalue()).decode()

css = css.replace("__SANS__", subset_font(SANS, latin)).replace("__ICONS__", subset_font(SYMS, [by_name[n] for n in icons]))
js = js.replace("__ICONMAP__", json.dumps(icon_map)).replace("__DENIALWALL__", wall)
out = page.replace("/*STYLE*/", css).replace("/*SCRIPT*/", js)
dest = HERE / "converge.html"
dest.write_text(out)
print(f"{dest} {len(out)/1024:.0f} KB, {len(icons)} icons")
