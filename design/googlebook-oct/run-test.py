from pathlib import Path
d=Path('/tmp/gb-study')
(d/'check.html').write_text(Path('design/showcase.html').read_text().replace('</html>', '<script>'+ (d/'test.js').read_text()+'</script></html>'))
