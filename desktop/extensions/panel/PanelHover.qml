import QtQuick

Rectangle {
    required property bool hovered
    visible: hovered
    height: Design.panel.hoverHeight
    radius: Design.radius.control
    color: Design.colors.base
}
