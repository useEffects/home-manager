(() => {
    const bar = panels().find(panel => panel.widgets("org.useeffects.catppuccin.status").length);
    if (!bar || panels().some(panel => panel.location === "bottom" && panel.screen === bar.screen))
        return;

    const dock = new Panel;
    dock.location = "bottom";
    dock.screen = bar.screen;
    dock.alignment = "center";
    dock.height = @height@;
    dock.lengthMode = "fit";
    dock.floating = true;
    dock.opacity = "opaque";
    dock.hiding = "none";
    if (!dock.addWidget("org.useeffects.office.dock")) {
        dock.remove();
        throw new Error("Office Dock is not installed");
    }
})();
