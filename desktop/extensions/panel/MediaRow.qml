import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

RowLayout {
    id: media
    required property var player
    spacing: Design.space.md + 1

    Rectangle {
        implicitWidth: 34
        implicitHeight: 34
        radius: Design.radius.control
        color: Design.colors.mauve

        PanelIcon {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            source: "view-media-track-symbolic"
            color: Design.ink(parent.color)
        }
        Image {
            id: art
            anchors.fill: parent
            source: media.player.artUrl ?? ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: corners
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
        Rectangle {
            id: corners
            anchors.fill: parent
            radius: parent.radius
            visible: false
            layer.enabled: true
        }
    }
    Column {
        Layout.fillWidth: true
        Text {
            width: parent.width
            text: media.player.track || (media.player.identity ?? "")
            color: Design.colors.text
            font: Design.labelFont
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            visible: !!text
            text: media.player.artist ?? ""
            color: Design.colors.subtext0
            font: Design.captionFont
            elide: Text.ElideRight
        }
    }
    Repeater {
        model: [
            {name: qsTr("Previous"), icon: "media-skip-backward-symbolic", on: media.player.canGoPrevious, run: "Previous"},
            {name: media.player.playing ? qsTr("Pause") : qsTr("Play"), on: media.player.canControl, run: "PlayPause",
                icon: media.player.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"},
            {name: qsTr("Next"), icon: "media-skip-forward-symbolic", on: media.player.canGoNext, run: "Next"}
        ]
        delegate: RoundButton {
            required property var modelData
            Layout.leftMargin: -Design.space.sm
            fill: "transparent"
            accent: Design.colors.text
            text: modelData.name
            icon.name: modelData.icon
            enabled: modelData.on ?? false
            onClicked: media.player.control(modelData.run)
        }
    }
}
