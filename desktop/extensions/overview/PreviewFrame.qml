import QtQuick
import QtQuick.Effects

Item {
    id: frame
    default property alias preview: viewport.data
    property bool selected: false
    property bool hovered: false
    property real progress: 1
    readonly property real radius: Design.radius.control
    // At 45 degrees the inset has to clear the inside edge of the rounded stroke.
    readonly property real padding: Math.ceil(radius - (radius - Design.hairline) * Math.SQRT1_2)

    RectangularShadow {
        anchors.fill: parent
        visible: frame.progress === 1
        radius: frame.radius
        blur: Design.space.sm
        offset: Qt.vector2d(0, Design.hairline)
        color: Qt.alpha("black", frame.selected ? Design.tone.selected : Design.tone.track)
    }

    Rectangle {
        anchors.fill: parent
        visible: frame.progress === 1
        radius: frame.radius
        color: frame.hovered ? Design.shade(Design.colors.base, Design.colors.text, Design.tone.hover) : Design.colors.base
        border.width: Design.hairline
        border.color: frame.selected ? Design.accent : Design.fill
    }

    Item {
        id: viewport
        anchors.fill: parent
        anchors.margins: Math.min(frame.padding, frame.width / 4, frame.height / 4) * frame.progress
    }
}
