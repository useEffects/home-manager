import QtQuick

// Stands in for KDE's volume, brightness and status message, so these names are KDE's.
Column {
    id: osd
    property int timeout: 1500
    property var osdValue
    property int osdMaxValue: 100
    property string osdAdditionalText: ""
    property string icon: ""
    property bool showingProgress: false
    property bool animated: true
    spacing: Design.space.xs

    Row {
        visible: !!message.text
        height: Design.size.button
        leftPadding: Design.space.xs
        rightPadding: Design.space.xs
        spacing: Design.space.md + 2

        PanelIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: valid && !osd.showingProgress
            source: osd.icon
            color: StatusIcons.tint(osd.icon)
        }
        Text {
            id: message
            anchors.verticalCenter: parent.verticalCenter
            text: (osd.showingProgress ? osd.osdAdditionalText : osd.osdValue) ?? ""
            textFormat: Text.PlainText
            color: Design.colors.text
            font: Design.labelFont
        }
    }
    Level {
        visible: osd.showingProgress
        label: message.text
        iconName: osd.icon
        accent: StatusIcons.tint(osd.icon)
        to: osd.osdMaxValue
        value: Number(osd.osdValue) || 0
        percent: value
        animated: osd.animated
    }
}
