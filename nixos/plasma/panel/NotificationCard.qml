import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: card
    property string application: ""
    property var iconSource: ""
    property date created
    property date now
    property string summary: ""
    property string body: ""
    property var actions: []
    property real progress: -1
    property color fill: Design.fill
    readonly property alias hovered: hover.hovered
    property bool activatable: false
    property bool closable: true
    signal activated()
    signal dismissed()

    implicitHeight: content.implicitHeight + Design.space.md * 2 + 2
    radius: Design.radius.tile
    color: hover.hovered ? Design.shade(fill, Design.colors.text, Design.tone.hover / 2) : fill

    function age() {
        const minutes = Math.max(0, Math.floor((now - created) / 60000));
        return minutes < 1 ? qsTr("now") : minutes < 60 ? qsTr("%1m").arg(minutes)
            : minutes < 1440 ? qsTr("%1h").arg(Math.floor(minutes / 60)) : Qt.formatDate(created, "d MMM");
    }

    HoverHandler { id: hover }
    TapHandler {
        enabled: card.activatable
        onTapped: card.activated()
    }

    RowLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Design.space.md + 1; rightMargin: Design.space.lg - 2 }
        spacing: Design.space.md + 1

        Kirigami.Icon {
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 2
            implicitWidth: Design.icon.application
            implicitHeight: Design.icon.application
            source: card.iconSource || fallback
            fallback: "preferences-system-notifications"
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: card.application
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Design.colors.subtext0
                    font: Design.captionFont
                }
                // The close button takes the time's place while pointing at the card.
                Item {
                    implicitWidth: Math.max(time.implicitWidth, 16)
                    implicitHeight: time.implicitHeight
                    Text {
                        id: time
                        anchors.right: parent.right
                        visible: !close.visible
                        text: card.age()
                        color: Design.colors.subtext0
                        font: Design.captionFont
                    }
                    RoundButton {
                        id: close
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: -4 }
                        visible: card.closable && (hover.hovered || visualFocus)
                        extent: 20
                        icon.width: 12
                        text: qsTr("Dismiss")
                        icon.name: "window-close-symbolic"
                        fill: "transparent"
                        accent: Design.colors.text
                        onClicked: card.dismissed()
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: card.summary
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Design.colors.text
                font: Design.labelFont
            }
            Text {
                Layout.fillWidth: true
                visible: !!card.body
                text: card.body
                // KDE's notification model sanitizes client markup.
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Design.colors.subtext1
                font: Design.bodyFont
            }
            Rectangle {
                visible: card.progress >= 0
                Layout.fillWidth: true
                Layout.topMargin: Design.space.sm
                implicitHeight: Design.radius.bar * 2
                radius: Design.radius.bar
                color: Design.shade(card.fill, Design.colors.text, Design.tone.track)
                Rectangle {
                    width: parent.width * Math.min(1, card.progress)
                    height: parent.height
                    radius: parent.radius
                    color: Design.accent
                }
            }
            RowLayout {
                visible: card.actions.length > 0
                Layout.topMargin: Design.space.xs
                spacing: Design.space.sm
                Repeater {
                    model: card.actions
                    delegate: FlatButton {
                        id: action
                        required property var modelData
                        text: modelData.label
                        fill: Design.shade(card.fill, Design.colors.text, Design.tone.pressed)
                        horizontalPadding: Design.space.md
                        verticalPadding: Design.space.xs
                        contentItem: Text {
                            text: action.text
                            color: Design.colors.text
                            font: Design.captionFont
                        }
                        onClicked: modelData.run()
                    }
                }
            }
        }
    }
}
