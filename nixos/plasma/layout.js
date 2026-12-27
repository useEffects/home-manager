for (const desktop of desktops()) {
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file://@wallpaper@");
}

const panel = new Panel;
panel.location = "top";
panel.height = 38;
panel.lengthMode = "fill";
panel.floating = false;
panel.floatingApplets = false;
panel.opacity = "opaque";
panel.hiding = "none";

function add(id, options = {}) {
    const widget = panel.addWidget(id);
    widget.currentConfigGroup = ["Configuration", "General"];
    for (const key of Object.keys(options))
        widget.writeConfig(key, options[key]);
    widget.reloadConfig();
    return widget;
}

const status = "org.useeffects.catppuccin.status";
add(status, {section: "workspace"});
add(status, {section: "vitals"});
add(status, {section: "clock"});
add(status, {section: "media"});
const tray = add("org.kde.plasma.systemtray", {scaleIconsToFit: false, iconSpacing: 1});
tray.currentConfigGroup = ["General"];
// Applications appear through Plasma's native StatusNotifier model. Only hide
// the built-in controls that already have equivalents in the status strip.
tray.writeConfig("hiddenItems", [
    "org.kde.plasma.volume", "org.kde.plasma.networkmanagement", "org.kde.plasma.bluetooth",
    "org.kde.plasma.battery", "org.kde.plasma.brightness",
].join(","));
tray.reloadConfig();
add(status, {section: "controls"}).globalShortcut = "Meta+Shift+Q";
