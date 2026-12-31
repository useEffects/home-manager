(() => {
    const plugin = "org.useeffects.office.dock";

    for (const panel of panels()) {
        // Plasma keeps the plugin ID even when it restores a missing applet.
        const widgets = panel.widgets(plugin);
        if (!widgets.length)
            continue;

        if (widgets.length === panel.widgets().length) {
            panel.remove();
        } else {
            for (const widget of widgets)
                widget.remove();
        }
    }

    for (const desktop of desktops()) {
        for (const widget of desktop.widgets(plugin))
            widget.remove();
    }
})();
