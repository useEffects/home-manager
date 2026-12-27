import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    property int extent: Design.icon.control
    implicitWidth: extent
    implicitHeight: extent
    width: extent
    height: extent
    isMask: true
    color: Design.colors.text
}
