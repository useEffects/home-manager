"""Draw opaque Plasma surfaces and their borders and shadows from shared tokens.

Shapes use KDE colour roles so one theme follows the active Catppuccin scheme.
"""

import json
import sys
from pathlib import Path

ROLES = ("Text", "Highlight", "HighlightedText", "ViewBackground", "ButtonBackground", "HeaderBackground")
SIDES = ("top", "right", "bottom", "left")


def paint(role=None, opacity=1.0):
    """A fill in a colour role, or an invisible one that still reserves space."""
    if role is None:
        return 'fill="#000" fill-opacity="0"'
    return f'class="ColorScheme-{role}" fill="currentColor" fill-opacity="{opacity:g}"'


def rect(x, y, width, height, fill, name=None):
    tag = f'id="{name}" ' if name else ""
    return f'<rect {tag}x="{x:g}" y="{y:g}" width="{width:g}" height="{height:g}" {fill}/>'


def hints(prefix, margins):
    name = f"{prefix}-" if prefix else ""
    return [
        rect(0, 0, size if side in ("left", "right") else 1, size if side in ("top", "bottom") else 1, paint(), f"{name}hint-{side}-margin")
        for side, size in zip(SIDES, margins)
        if size
    ]


def frame(prefix, radius, fill, inset=(0, 0), margins=None, ring=None, edge=None):
    """Nine tiles of a rounded rectangle, optionally inset from the frame's edges."""
    dx, dy = inset
    name = f"{prefix}-" if prefix else ""
    x = (0, dx + radius, dx + radius + 1, 2 * (dx + radius) + 1)
    y = (0, dy + radius, dy + radius + 1, 2 * (dy + radius) + 1)
    result = []
    for row, vertical in enumerate(("top", "", "bottom")):
        for column, horizontal in enumerate(("left", "", "right")):
            tile = vertical + horizontal or "center"
            shapes = [rect(x[column], y[row], x[column + 1] - x[column], y[row + 1] - y[row], paint())]
            if vertical and horizontal:
                cx, cy = x[1] if column == 0 else x[2], y[1] if row == 0 else y[2]
                sx, sy = 1 if column else -1, 1 if row else -1
                sweep = 1 if (row == 0) == (column == 0) else 0
                # Filled arcs stay within each tile's bounds; a stroke changes
                # the rendered tile size and leaves seams at the joins.
                arcs = [(radius, paint(edge[0])), (radius - edge[1], fill)] if edge else [(radius, fill)]
                for r, color in arcs:
                    ox, oy = cx + sx * r, cy + sy * r
                    shapes.append(f'<path d="M{ox:g} {cy:g}A{r:g} {r:g} 0 0 {sweep} {cx:g} {oy:g}L{cx:g} {cy:g}Z" {color}/>')
                if ring:
                    inner = radius - ring[1] / 2
                    ix, iy = cx + sx * inner, cy + sy * inner
                    shapes.append(
                        f'<path d="M{ix:g} {cy:g}A{inner:g} {inner:g} 0 0 {sweep} {cx:g} {iy:g}" class="ColorScheme-{ring[0]}" '
                        f'fill="none" stroke="currentColor" stroke-width="{ring[1]:g}"/>'
                    )
            else:
                left = dx if column == 0 else x[column]
                top = dy if row == 0 else y[row]
                width, height = 1 if column == 1 else radius, 1 if row == 1 else radius
                shapes.append(rect(left, top, width, height, fill))
                line = edge or ring
                if line and tile != "center":
                    thick = line[1]
                    shapes.append(rect(
                        left + (width - thick if column == 2 else 0), top + (height - thick if row == 2 else 0),
                        width if column == 1 else thick, height if row == 1 else thick, paint(line[0]),
                    ))  # fmt: skip
            result.append(f'<g id="{name}{tile}">{"".join(shapes)}</g>')
    return result + hints(prefix, margins or ())


def blank(prefix, margins=None):
    return frame(prefix, 1, paint(), margins=margins)


def shadow(radius, spread, role, opacity):
    """KWin paints these eight tiles outside the window, without adding content margins."""
    result = []

    def tile(name, gradient, attributes, w, h, start=0):
        identifier = f"shade-{name}"
        stops = "".join(
            f'<stop offset="{offset:g}" class="ColorScheme-{role}" stop-color="currentColor" stop-opacity="{alpha:g}"/>'
            for offset, alpha in ((start, opacity), ((1 + start) / 2, opacity / 4), (1, 0))
        )
        result.append(f'<defs><{gradient} id="{identifier}" gradientUnits="userSpaceOnUse" {attributes}>{stops}</{gradient}></defs>')
        result.append(rect(0, 0, w, h, f'fill="url(#{identifier})"', f"shadow-{name}"))

    for side, (x, y, w, h) in zip(SIDES, ((0, spread, 1, spread), (0, 0, spread, 1), (0, 0, 1, spread), (spread, 0, spread, 1))):
        tile(side, "linearGradient", f'x1="{x}" y1="{y}" x2="{w - x if w > 1 else 0}" y2="{h - y if h > 1 else 0}"', w, h)

    extent = radius + spread
    for vertical in ("top", "bottom"):
        for horizontal in ("left", "right"):
            cx, cy = extent if horizontal == "left" else 0, extent if vertical == "top" else 0
            tile(vertical + horizontal, "radialGradient", f'cx="{cx}" cy="{cy}" r="{extent}"', extent, extent, radius / extent)
    return result + hints("shadow", (spread,) * 4)


def dot(name, size, diameter, fill):
    centre = size / 2
    circle = f'<circle cx="{centre:g}" cy="{centre:g}" r="{diameter / 2:g}" {fill}/>'
    return f'<g id="{name}">{rect(0, 0, size, size, paint())}{circle}</g>'


def write(root, name, *groups):
    style = "".join(f".ColorScheme-{role}{{color:#888}}" for role in ROLES)
    body = "".join(element for group in groups for element in group)
    path = root / f"{name}.svg"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200"><style type="text/css" id="current-color-scheme">{style}</style>'
        f'{rect(0, 0, 1, 1, paint(), "hint-stretch-borders")}{body}</svg>'
    )


def build(tokens, root):
    radius, tone, panel, popover = (tokens[key] for key in ("radius", "tone", "panel", "popover"))
    control, fill, accent = radius["control"], paint("ButtonBackground"), paint("Highlight")
    hover, pressed = paint("Text", tone["hover"]), paint("Text", tone["pressed"])
    ring = ("Highlight", 2)
    popup_margins = (popover["padding"],) * 4
    popup_fill = paint("ViewBackground")
    popup_edge = ("ButtonBackground", tokens["hairline"])
    active_edge = ("Highlight", tokens["hairline"])
    spread = tokens["space"]["sm"]
    dialog = frame("", popover["radius"], popup_fill, margins=popup_margins, edge=active_edge)
    dialog += shadow(popover["radius"], spread, active_edge[0], tone["selected"])
    # A single-line tooltip is shorter than a dialog's full corner diameter.
    tooltip = frame("", radius["tile"], popup_fill, margins=popup_margins, edge=popup_edge)
    tooltip += shadow(radius["tile"], spread, popup_edge[0], tone["track"])

    # "solid" backs menus and drop-downs; "translucent" replaces the plain files when blur is on.
    for variant in ("", "solid/", "opaque/", "translucent/"):
        write(root, variant + "dialogs/background", dialog)
        write(root, variant + "widgets/background", frame("", popover["radius"], paint("ViewBackground"), margins=popup_margins))
        write(root, variant + "widgets/tooltip", tooltip)
        write(root, variant + "widgets/panel-background", blank("center-only"),
              frame("", 1, paint("HeaderBackground")))

    # An open panel item is marked by a capsule centred in the bar.
    gap = (panel["height"] - panel["pill"]) / 2
    write(root, "widgets/tabbar", *(
        frame(f"{side}-active-tab", panel["pill"] / 2, fill, inset=(0, gap) if side in ("north", "south") else (gap, 0), margins=(4, 8, 4, 8))
        for side in ("north", "south", "east", "west")
    ))  # fmt: skip

    selected = paint("Highlight", tone["selected"])
    write(root, "widgets/viewitem", blank("normal"), frame("hover", control, hover), frame("selected", control, selected), frame("selected+hover", control, selected))
    row = (4, 8, 4, 8)
    write(root, "widgets/listitem", blank("normal", row), blank("section", row), frame("hover", control, hover, margins=row),
          frame("pressed", control, pressed, margins=row), [rect(0, 0, 1, 1, paint(), "separator")])  # fmt: skip

    pads = (4, 8, 4, 8)
    write(root, "widgets/button", frame("normal", control, fill, margins=pads), frame("hover", control, hover, margins=pads),
          frame("pressed", control, pressed, margins=pads), frame("focus", control, paint(), margins=pads, ring=ring),
          frame("focus-background", control, fill, margins=pads), frame("toolbutton-hover", control, hover, margins=pads),
          frame("toolbutton-pressed", control, pressed, margins=pads), frame("toolbutton-focus", control, paint(), margins=pads, ring=ring),
          blank("shadow"), frame("mask-normal", control, fill))  # fmt: skip
    write(root, "widgets/lineedit", frame("base", control, fill, margins=pads), frame("hover", control, hover, margins=pads),
          frame("focus", control, hover, margins=pads), frame("focusframe", control, hover, margins=pads))  # fmt: skip
    write(root, "widgets/plasmoidheading", blank("header"), blank("footer"), hints("", (popover["padding"], 4, 4, 4)))
    write(root, "widgets/frame", blank("plain", pads), frame("raised", control, fill, margins=pads), frame("sunken", control, fill, margins=pads), blank("border"))
    write(root, "widgets/line", [rect(0, 0, 8, 1, paint(), "horizontal-line"), rect(0, 0, 1, 8, paint(), "vertical-line")])

    # Tracks are solid; knobs only exist where Plasma needs something to drag.
    track, bar, meter = paint("Text", tone["track"]), radius["bar"], radius["meter"]
    knob = paint("HighlightedText")
    axes = ("horizontal", "vertical")
    write(root, "widgets/slider", frame("groove", bar, track), frame("groove-highlight", bar, accent), [rect(0, 0, 12, 12, paint(), "hint-handle-size")],
          *([dot(f"{axis}-slider-{part}", 12, 12 if part != "shadow" else 1, accent if part != "shadow" else paint())
             for part in ("handle", "hover", "focus", "shadow")] for axis in axes))  # fmt: skip
    write(root, "widgets/switch", frame("inactive", 9, track), frame("active", 9, accent), [rect(0, 0, 30, 18, paint(), "hint-bar-size")],
          [dot(f"handle{part}", 18, 12, knob) for part in ("", "-hover", "-pressed", "-focus")], [dot("handle-shadow", 18, 1, paint())])  # fmt: skip
    write(root, "widgets/scrollbar", blank("background-vertical"), blank("background-horizontal"), frame("slider", 3, track),
          frame("mouseover-slider", 3, paint("Text", 2 * tone["track"])), [rect(0, 0, 6, 6, paint(), "hint-scrollbar-size")])  # fmt: skip
    for axis in axes:
        write(root, f"widgets/bar_meter_{axis}", frame("bar-inactive", meter, track), frame("bar-active", meter, accent), [rect(0, 0, 2 * meter, 2 * meter, paint(), "hint-bar-size")])


if __name__ == "__main__":
    build(json.loads(Path(sys.argv[1]).read_text()), Path(sys.argv[2]))
