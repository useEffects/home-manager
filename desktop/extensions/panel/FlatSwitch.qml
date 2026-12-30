import QtQuick

FlatButton {
    id: toggle
    implicitWidth: 30
    implicitHeight: 18
    radius: height / 2

    contentItem: Item {
        Rectangle {
            width: 12
            height: 12
            radius: 6
            anchors.verticalCenter: parent.verticalCenter
            x: toggle.checked ? toggle.width - width - 3 : 3
            color: toggle.checked ? toggle.ink : Design.colors.overlay2
            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }
}
