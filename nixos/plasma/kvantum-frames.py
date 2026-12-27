import sys
import xml.etree.ElementTree as ET


def replace_frames(theme_path, frame_path):
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")
    theme = ET.parse(theme_path)
    frames = ET.parse(frame_path).getroot()
    for element in frames:
        element.set("id", element.get("id").removesuffix("-center"))

    replacements = {element.get("id") for element in frames}
    removed = set()
    for parent in theme.getroot().iter():
        for element in list(parent):
            name = element.get("id")
            if name in replacements:
                parent.remove(element)
                removed.add(name)
    if removed != replacements:
        raise ValueError(f"Kvantum frame IDs changed: {sorted(replacements - removed)}")

    theme.getroot().extend(frames)
    theme.write(theme_path, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    replace_frames(*sys.argv[1:])
