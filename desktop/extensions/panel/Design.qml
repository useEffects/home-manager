pragma Singleton

import QtQuick
import "tokens.js" as Tokens

// Flat design system: solid fills, no borders or shadows. Depth comes from tone.
QtObject {
    property bool light: Application.styleHints.colorScheme === Qt.ColorScheme.Light
    readonly property var colors: light ? Tokens.palettes.latte : Tokens.palettes.mocha
    readonly property color accent: colors[Tokens.accent]
    readonly property color fill: colors.surface0

    readonly property var space: Tokens.design.space
    readonly property var radius: Tokens.design.radius
    readonly property int hairline: Tokens.design.hairline
    readonly property var size: Tokens.design.size
    // Icons line up in one column across tiles and sliders.
    readonly property real inset: space.lg + 2
    readonly property var popover: Tokens.design.popover
    readonly property var icon: Tokens.design.icon
    readonly property var panel: Tokens.design.panel
    readonly property var dock: Tokens.design.dock
    readonly property var tone: Tokens.design.tone

    readonly property var text: Tokens.design.text
    readonly property font barFont: face(text.label, Font.DemiBold, 0, {tnum: 1})
    readonly property font titleFont: face(text.title, Font.Bold, -0.1)
    readonly property font labelFont: face(text.label, Font.DemiBold)
    readonly property font bodyFont: face(text.body)
    readonly property font captionFont: face(text.caption, Font.Medium)
    readonly property font displayFont: face(text.display, Font.Bold, -0.4)
    readonly property font clockFont: face(text.clock, Font.Bold, -1, {tnum: 1})

    function face(size, weight = Font.Normal, spacing = 0, features = {}) {
        return Qt.font({family: Tokens.sans, pointSize: size, weight, letterSpacing: spacing, features});
    }

    // Hover and press move a fill towards its text colour.
    function shade(color, ink, amount) {
        return color.a === 0 ? Qt.alpha(ink, amount) : Qt.tint(color, Qt.alpha(ink, amount));
    }

    // Whichever of white and Crust reads better on a solid accent (WCAG contrast).
    function ink(color) {
        const channel = value => value <= 0.03928 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
        const luminance = 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
        return luminance > 0.19 ? Tokens.palettes.mocha.crust : "#ffffff";
    }
}
