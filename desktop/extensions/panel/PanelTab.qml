import QtQuick

Rectangle {
    property bool highlighted: false
    property bool hovered: false
    height: Design.panel.pill
    radius: height / 2
    color: highlighted ? Design.shade(Design.fill, Design.accent, Design.tone.selected)
        : hovered ? Design.colors.base : Design.colors.mantle
}
