for (const desktop of desktops()) {
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file://@wallpaper@");
}

const panel = new Panel;
panel.location = "top";
panel.height = @height@;
panel.lengthMode = "fill";
panel.floating = false;
// Popups detach from the bar instead of growing out of it.
panel.floatingApplets = true;
panel.opacity = "opaque";
panel.hiding = "none";

function add(id, group, options = {}) {
    const widget = panel.addWidget(id);
    widget.currentConfigGroup = group;
    for (const [key, value] of Object.entries(options))
        widget.writeConfig(key, value);
    widget.reloadConfig();
    return widget;
}
const status = section => add("org.useeffects.catppuccin.status", ["Configuration", "General"], {section});
const spacer = () => add("org.kde.plasma.panelspacer", ["Configuration", "General"], {expanding: true});

add("org.useeffects.catppuccin.launcher", ["Configuration", "General"]);
status("workspace");
status("vitals");
spacer();
status("clock");
spacer();
status("media");
// Apps appear through Plasma's own tray. Quick Settings and the clock already
// cover these built-in entries, and clipboard history opens with Super+V.
const covered = ["battery", "bluetooth", "brightness", "clipboard", "mediacontroller", "networkmanagement", "volume"]
    .map(name => `org.kde.plasma.${name}`);
const tray = add("org.kde.plasma.systemtray", ["General"], {
    scaleIconsToFit: false, iconSpacing: 1, hiddenItems: covered.join(","),
});
// The panel shows notifications itself, so leave KDE's popups out.
tray.writeConfig("extraItems", String(tray.readConfig("extraItems", "")).split(",")
    .filter(name => name && name !== "org.kde.plasma.notifications").join(","));
tray.reloadConfig();
status("controls").globalShortcut = "Meta+Shift+Q";
