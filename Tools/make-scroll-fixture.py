from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from pathlib import Path
import hashlib
import io
import json
import sys

if len(sys.argv) != 2:
    raise SystemExit("Usage: python3 Tools/make-scroll-fixture.py NEW_TEST_HOME")

# Require a fresh directory so the fixture cannot be added to an existing library.
home = Path(sys.argv[1]).expanduser().resolve()
home.mkdir(parents=True, exist_ok=False)
root = home / "Library/Application Support/Glyfontix/Fonts"
for i in range(1250):
    family = f'Scroll Test {i:04d}'
    for style in ('Regular', 'Bold', 'Italic', 'Bold Italic'):
        name = family.replace(' ', '') + '-' + style.replace(' ', '')
        font = FontBuilder(1000, isTTF=True)
        font.setupGlyphOrder(['.notdef', 'space', 'sample'])
        font.setupCharacterMap({32: 'space', **{c: 'sample' for c in range(33, 383)}})
        pen = TTGlyphPen(None)
        empty = pen.glyph()
        pen.moveTo((70, 0))
        pen.lineTo((520, 0))
        pen.lineTo((350 + i % 120, 690))
        pen.closePath()
        font.setupGlyf({'.notdef': empty, 'space': empty, 'sample': pen.glyph()})
        font.setupHorizontalMetrics({g: (600, 0) for g in ('.notdef', 'space', 'sample')})
        font.setupHorizontalHeader(ascent=800, descent=-200)
        font.setupNameTable(dict(familyName=family, styleName=style, uniqueFontIdentifier=name, fullName=f'{family} {style}', psName=name))
        font.setupOS2()
        font.setupPost()
        out = io.BytesIO()
        font.save(out)
        data = out.getvalue()
        key = hashlib.sha256(data).hexdigest()
        folder = root / key
        folder.mkdir(parents=True)
        (folder / 'font.ttf').write_bytes(data)
        record = {
            "id": key,
            "originalName": name + ".ttf",
            "format": "ttf",
            "faces": [{"family": family, "style": style, "postScriptName": name}],
        }
        (folder / "record.json").write_text(json.dumps(record), encoding="utf-8")
