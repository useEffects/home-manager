"""Build the icon theme: Material Symbols under standard names, plus tinted macOS folders.

Usage: icons.py OUT GLYPHS BASE NAMES COLORS ACCENT GLYPH_SIZE
"""

import json
import re
import sys
from pathlib import Path

out, glyphs, base = map(Path, sys.argv[1:4])
names, colors = (json.loads(Path(path).read_text()) for path in sys.argv[4:6])
accent, glyph_size = colors[sys.argv[6]], int(sys.argv[7])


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


def shade(color, amount):
    """Mix a colour towards Crust."""
    channels = zip(*(bytes.fromhex(value[1:]) for value in (color, colors["shade"])))
    return "#" + "".join(f"{round(a + (b - a) * amount):02x}" for a, b in channels)


def tint(source, color):
    """Swap WhiteSur's blues for one flat colour, a darker tab and a darker emblem."""
    tints = {"#60c0f0": color, "#83d4fb": color, "#46a2d7": shade(color, 0.18), "#008ea2": shade(color, 0.6)}
    return re.sub("|".join(tints), lambda match: tints[match[0].lower()], source, flags=re.I)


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
places.mkdir(parents=True)
for path in (base / "places/scalable").glob("*.svg"):
    source = path.read_text()
    if (tinted := tint(source, accent)) != source:
        (places / path.name).write_text(tinted)
for name, color in names["folders"].items():
    (places / f"folder-{name}.svg").write_text(tint((base / "places/scalable/folder.svg").read_text(), colors[color]))

# KDE takes the first directory that fits, so exact sizes come before scalable ones.
sections = {
    **{f"sidebar/{size}": f"Context=Places\nSize={size}\nType=Fixed" for size in (16, 22)},
    "symbolic": f"Context=Actions\nSize={glyph_size}\nMinSize=8\nMaxSize=512\nType=Scalable",
    "places": "Context=Places\nSize=64\nMinSize=32\nMaxSize=512\nType=Scalable",
}
(out / "index.theme").write_text(
    f"[Icon Theme]\nName={out.name}\nComment=Material Symbols with macOS apps and folders\n"
    f"Inherits={base.name},hicolor\nFollowsColorScheme=true\nDirectories={','.join(sections)}\n"
    f"DesktopDefault=48\nPanelDefault=48\nDialogDefault=32\nSmallDefault={glyph_size}\n"
    f"ToolbarDefault={glyph_size}\nMainToolbarDefault={glyph_size}\n"
    + "".join(f"\n[{path}]\n{options}\n" for path, options in sections.items())
)
