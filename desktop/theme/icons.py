"""Build a palette-aware overlay of stock Material Symbols under standard icon names.

Usage: icons.py OUT GLYPHS NAMES COLORS ACCENT GLYPH_SIZE FALLBACK
"""

import json
import re
import sys
from pathlib import Path

out, glyphs = map(Path, sys.argv[1:3])
names, colors = (json.loads(Path(path).read_text()) for path in sys.argv[3:5])
accent, glyph_size, fallback = colors[sys.argv[5]], int(sys.argv[6]), sys.argv[7]


def draw(path, glyph, color=None, role="Text", size=glyph_size, drawn=None):
    """Write a filled glyph centred on a square canvas, in a KDE palette role or a fixed colour."""
    source = (glyphs / f"{glyph}-fill.svg").read_text()
    x, y, width, _ = map(float, re.search(r'viewBox="([^"]+)"', source)[1].split())
    extent = width * size / (drawn or size)
    corner = (width - extent) / 2
    paint = f'fill="{color}"' if color else f'class="ColorScheme-{role}" fill="currentColor"'
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
        f'viewBox="{x + corner:g} {y + corner:g} {extent:g} {extent:g}">'
        f'<style id="current-color-scheme" type="text/css">.ColorScheme-{role}{{color:#888888}}</style>'
        f'<path {paint} d="{re.search(r" d=.([^>]+?).[/ ]*>", source)[1]}"/></svg>'
    )


for glyph, targets in names["symbolic"].items():
    for name in targets:
        for style in ("", "-symbolic"):
            draw(out / "symbolic" / f"{name}{style}.svg", glyph)
for size in (16, 22):
    sidebar = out / "sidebar" / str(size)
    for glyph, targets in names["sidebar"].items():
        for name in targets:
            draw(sidebar / f"{name}.svg", glyph, role="Highlight", size=size, drawn=glyph_size)
    for name, color in names["folders"].items():
        draw(sidebar / f"folder-{name}.svg", "folder", colors[color], size=size, drawn=glyph_size)

places = out / "places"
for glyph, targets in names["sidebar"].items():
    for name in targets:
        draw(places / f"{name}.svg", glyph, accent, size=64)
for name, color in names["folders"].items():
    draw(places / f"folder-{name}.svg", "folder", colors[color], size=64)

# KDE takes the first directory that fits, so exact sizes come before scalable ones.
sections = {
    **{f"sidebar/{size}": f"Context=Places\nSize={size}\nType=Fixed" for size in (16, 22)},
    "symbolic": f"Context=Actions\nSize={glyph_size}\nMinSize=8\nMaxSize=512\nType=Scalable",
    "places": "Context=Places\nSize=64\nMinSize=32\nMaxSize=512\nType=Scalable",
}
(out / "index.theme").write_text(
    f"[Icon Theme]\nName={out.name}\nComment=Catppuccin Material Symbols\n"
    f"Inherits={fallback},hicolor\nFollowsColorScheme=true\nDirectories={','.join(sections)}\n"
    f"DesktopDefault=48\nPanelDefault=48\nDialogDefault=32\nSmallDefault={glyph_size}\n"
    f"ToolbarDefault={glyph_size}\nMainToolbarDefault={glyph_size}\n"
    + "".join(f"\n[{path}]\n{options}\n" for path, options in sections.items())
)
