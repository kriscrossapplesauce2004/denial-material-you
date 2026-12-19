"""Collect only the Material Symbols used in this study (run from design/gbos)."""
import tempfile
import re, subprocess
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools import subset
font = TTFont(next(Path('/usr/share/fonts/ttf-material-symbols-variable').glob('MaterialSymbolsRounded*')))
names = set(re.findall(r"(?<=[>'])\b[a-z][a-z0-9_]+\b(?=[<'])",Path('shell.js').read_text()+Path('index.html').read_text()))
glyphs = set(font.getGlyphOrder())
options = subset.Options()
options.layout_features = ['liga','rlig']
options.layout_closure = False
s = subset.Subsetter(options)
s.populate(glyphs=names & glyphs, text='abcdefghijklmnopqrstuvwxyz_0123456789')
s.subset(font)
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / 'symbols.ttf'
    font.save(path)
    subprocess.run(['woff2_compress',str(path)],check=True)
    Path('assets/symbols.woff2').write_bytes(path.with_suffix('.woff2').read_bytes())
