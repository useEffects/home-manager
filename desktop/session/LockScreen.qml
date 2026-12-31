import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T

// The lock screen. KDE loads it by name from a shell package and puts the artwork behind it.
// If this file fails to load, KDE's emergency screen appears, and that one can't unlock.
// So anything that needs KDE's private modules belongs in LockExtras.
FocusScope {
    id: screen
    property date now: new Date()
    focus: true

    // While a button has the keyboard, typing still goes into the password and Enter submits it.
    Keys.enabled: !field.activeFocus
    Keys.onReturnPressed: field.accepted()
    Keys.onEnterPressed: field.accepted()
    Keys.onPressed: event => {
        if (!event.text.trim())
            return;
        field.forceActiveFocus();
        Unlock.password += event.text;
        event.accepted = true;
    }
    TapHandler { onTapped: field.forceActiveFocus() }
    HoverHandler {
        readonly property point place: point.position
        cursorShape: resting.running ? Qt.ArrowCursor : Qt.BlankCursor
        onPlaceChanged: resting.restart()
    }
    Timer { id: resting; interval: 3000 }
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: screen.now = new Date()
    }
    Loader {
        id: extras
        anchors.fill: parent
        Component.onCompleted: setSource("LockExtras.qml", {field})
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(screen.height * 0.25)
        spacing: Design.space.xs
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(screen.now, "h:mm AP")
            color: Design.colors.text
            font: Design.clockFont
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(screen.now, "dddd d MMMM")
            color: Design.colors.subtext1
            font: Design.labelFont
        }
    }

    T.TextField {
        id: field
        property bool revealed: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(screen.height * 0.4)
        width: 260
        height: Design.size.level
        leftPadding: Design.inset
        rightPadding: width - reveal.x
        verticalAlignment: TextInput.AlignVCenter
        focus: true
        text: Unlock.password
        echoMode: revealed ? TextInput.Normal : TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        color: Design.colors.text
        // Entering selects the text: it dims while it is checked, and typing replaces it.
        selectionColor: Design.fill
        selectedTextColor: Design.colors.overlay1
        font: Design.labelFont
        Accessible.name: hint.text

        onTextEdited: {
            forceActiveFocus();
            Unlock.message = "";
            Unlock.password = text;
        }
        onAccepted: {
            revealed = false;
            selectAll();
            Unlock.submit();
        }
        Keys.onEscapePressed: Unlock.password = ""
        // Undo would bring a cleared password back.
        Keys.onPressed: event => event.accepted = event.matches(StandardKey.Undo)

        background: Rectangle {
            radius: Design.radius.tile
            color: Design.fill
            Text {
                id: hint
                x: field.leftPadding + 3
                anchors.verticalCenter: parent.verticalCenter
                visible: !field.text
                text: qsTr("Password")
                color: Design.colors.subtext0
                font: Design.bodyFont
            }
        }

        RoundButton {
            id: reveal
            anchors { right: enter.left; verticalCenter: parent.verticalCenter }
            extent: enter.extent
            visible: !!field.text
            focusPolicy: Qt.TabFocus
            fill: "transparent"
            accent: Design.colors.subtext0
            text: field.revealed ? qsTr("Hide password") : qsTr("Show password")
            icon.name: field.revealed ? "view-hidden-symbolic" : "view-visible-symbolic"
            onClicked: field.revealed = !field.revealed
        }
        RoundButton {
            id: enter
            anchors { right: parent.right; rightMargin: Design.space.xs; verticalCenter: parent.verticalCenter }
            extent: Design.size.level - 2 * Design.space.xs
            focusPolicy: Qt.TabFocus
            checked: !!field.text && !Unlock.busy
            fill: "transparent"
            accent: checked ? Design.accent : Design.colors.subtext0
            text: qsTr("Unlock")
            icon.name: "go-next-symbolic"
            onClicked: field.accepted()
        }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: field.bottom; topMargin: Design.space.md }
        text: Unlock.message || (extras.item?.capsLocked ? qsTr("Caps Lock is on") : "")
        textFormat: Text.PlainText
        color: Unlock.message ? Design.colors.red : Design.colors.subtext0
        font: Design.captionFont
    }

    // Volume and brightness. KDE finds this by name and sets the properties it does on the desktop.
    Rectangle {
        id: osd
        objectName: "onScreenDisplay"
        property alias osdValue: level.osdValue
        property alias osdMaxValue: level.osdMaxValue
        property alias osdAdditionalText: level.osdAdditionalText
        property alias icon: level.icon
        property alias showingProgress: level.showingProgress
        function show() {
            visible = true;
            shown.restart();
        }
        visible: false
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 * Design.panel.height }
        width: level.implicitWidth + 2 * Design.popover.padding
        height: level.implicitHeight + 2 * Design.popover.padding
        radius: Design.popover.radius
        color: Design.colors.base
        border.width: Design.hairline
        border.color: Design.colors.surface0

        RectangularShadow {
            anchors.fill: parent
            z: -1
            radius: osd.radius
            blur: Design.space.sm
            offset: Qt.vector2d(0, Design.hairline)
            color: Qt.alpha(osd.border.color, Design.tone.track)
        }

        OsdItem { id: level; anchors.centerIn: parent }
        Timer { id: shown; interval: level.timeout; onTriggered: parent.visible = false }
    }
}
