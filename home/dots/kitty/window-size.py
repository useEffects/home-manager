import json
import os
import subprocess
import sys


def initial_size(state):
    _, monitors, logical_monitors, _ = state["data"]
    for _, _, scale, transform, primary, specs, _ in logical_monitors:
        if not primary:
            continue
        if scale <= 0:
            raise ValueError("Mutter reported an invalid monitor scale")
        for spec, modes, _ in monitors:
            if spec not in specs:
                continue
            for _, width, height, _, _, _, props in modes:
                if props.get("is-current", {}).get("data") is True:
                    # The odd transform values rotate the mode by 90 or 270 degrees.
                    if transform % 2:
                        width, height = height, width
                    return round(width * 0.75 / scale), round(height * 0.75 / scale)
    raise ValueError("Mutter did not report an active primary monitor")


def main():
    desktops = os.environ.get("XDG_CURRENT_DESKTOP", "").casefold().split(":")
    if "gnome" not in desktops or not os.environ.get("WAYLAND_DISPLAY"):
        return

    try:
        reply = subprocess.run(
            [
                "busctl",
                "--user",
                "--json=short",
                "call",
                "org.gnome.Mutter.DisplayConfig",
                "/org/gnome/Mutter/DisplayConfig",
                "org.gnome.Mutter.DisplayConfig",
                "GetCurrentState",
            ],
            capture_output=True,
            check=True,
            text=True,
            timeout=1,
        )
        width, height = initial_size(json.loads(reply.stdout))
    except (OSError, subprocess.SubprocessError, KeyError, TypeError, ValueError) as error:
        print(f"Kitty startup size: {error}; using configured fallback.", file=sys.stderr)
        return

    print(f"initial_window_width {width}\ninitial_window_height {height}")


if __name__ == "__main__":
    main()
