import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "stream" as Stream
import "appearance.js" as Appearance

PlasmoidItem {
    id: root
    readonly property string section: Plasmoid.configuration.section
    readonly property bool light: Kirigami.Theme.backgroundColor.r > 0.5
    readonly property var palette: light ? Appearance.latte : Appearance.mocha
    property date now: new Date()

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation

    Connections {
        target: Plasmoid
        function onActivated() {
            if (root.section === "controls" || root.section === "clock")
                root.expanded = !root.expanded;
        }
    }

    Stream.PanelStream {
        id: stream
    }

    function startStream() { stream.start(section); }
    Component.onCompleted: startStream()
    onSectionChanged: Qt.callLater(startStream)

    Timer {
        interval: 1000
        running: root.section === "clock"
        repeat: true
        onTriggered: root.now = new Date()
    }

    function percent(value) {
        return value === undefined || value === null ? "\u2014" : `${value}%`;
    }

    compactRepresentation: Item {
        id: compact
        readonly property int inset: Design.insets[root.section] ?? Design.gap
        property real centerX: width / 2
        Layout.minimumWidth: details.width + inset * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.fillWidth: root.section === "clock"
        Layout.fillHeight: true
        implicitWidth: Layout.minimumWidth
        implicitHeight: Design.panelHeight

        function centerClock() {
            if (root.section === "clock" && Window.window)
                centerX = Window.window.width / 2 - mapToItem(null, 0, 0).x;
        }

        onWidthChanged: Qt.callLater(centerClock)
        onXChanged: Qt.callLater(centerClock)
        Component.onCompleted: Qt.callLater(centerClock)

        Rectangle {
            id: hoverTile
            anchors.fill: details
            anchors.leftMargin: -compact.inset
            anchors.rightMargin: -compact.inset
            anchors.topMargin: -(compact.height - details.height) / 2
            anchors.bottomMargin: anchors.topMargin
            color: root.expanded ? root.palette.surface1 : root.palette.surface0
            visible: hitArea.containsMouse || hitArea.activeFocus || root.expanded
        }

        Row {
            id: details
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter
            x: root.section === "clock"
                ? Math.max(compact.inset, Math.min(compact.width - width - compact.inset, compact.centerX - width / 2))
                : compact.inset

            WorkspacePills {
                visible: root.section === "workspace"
                accentColor: root.palette.pink
                mutedColor: root.palette.overlay0
                onActivate: desktop => stream.activateWorkspace(desktop)
                onOverview: stream.toggleOverview()
            }

            StatusReading {
                visible: root.section === "vitals" && stream.readings.temperature !== undefined &&
                    stream.readings.temperature !== null
                icon: "temperature-symbolic"
                value: `${stream.readings.temperature}\u00b0C`
                readonly property int degrees: stream.readings.temperature ?? 0
                readonly property color heatColor: degrees >= 80 ? root.palette.red
                    : degrees >= 65 ? root.palette.yellow : root.palette.green
                iconColor: textColor
                textColor: root.light ? Qt.darker(heatColor, 1.65) : heatColor
            }
            StatusReading {
                visible: root.section === "vitals"
                icon: "cpu-symbolic"
                value: root.percent(stream.readings.cpu)
                iconColor: root.palette.mauve
                textColor: root.palette.text
            }
            StatusReading {
                visible: root.section === "vitals"
                icon: "memory-symbolic"
                value: root.percent(stream.readings.ram)
                iconColor: root.palette.blue
                textColor: root.palette.text
            }
            StatusReading {
                visible: root.section === "vitals"
                icon: "storage-symbolic"
                value: root.percent(stream.readings.disk)
                iconColor: root.palette.maroon
                textColor: root.palette.text
            }
            Text {
                visible: root.section === "clock"
                text: Qt.formatDateTime(root.now, "MMM d h:mm AP")
                color: root.palette.text
                font: Design.panelFont
            }
            StatusReading {
                visible: root.section === "media"
                icon: "go-down-symbolic"
                value: stream.readings.download ?? "\u2014"
                minimumTextWidth: 62
                iconColor: root.palette.teal
                textColor: root.palette.text
            }
            Spectrum {
                visible: root.section === "media" && stream.readings.playing === true
                width: implicitWidth
                height: implicitHeight
                anchors.verticalCenter: parent.verticalCenter
                levels: stream.readings.levels
                colors: Design.spectrum.map(role => root.palette[role])
            }
            Loader {
                active: root.section === "controls"
                visible: active
                sourceComponent: QuickStatus {
                    readings: stream.readings
                    paletteColors: root.palette
                }
            }
        }

        MouseArea {
            id: hitArea
            anchors.fill: hoverTile
            visible: root.section === "clock" || root.section === "controls"
            hoverEnabled: true
            activeFocusOnTab: visible
            Accessible.role: Accessible.Button
            Accessible.name: root.section === "clock" ? qsTr("Clock and notifications") : qsTr("Quick Settings")
            Accessible.onPressAction: root.expanded = !root.expanded
            Keys.onReturnPressed: root.expanded = !root.expanded
            onClicked: root.expanded = !root.expanded
        }
        Loader {
            active: root.section === "controls"
            sourceComponent: TrayScale { anchor: compact }
        }
    }

    fullRepresentation: Loader {
        readonly property bool controls: root.section === "controls"
        active: controls || root.section === "clock"
        Layout.minimumWidth: controls ? 370 : 600
        Layout.minimumHeight: Math.max(290, item?.implicitHeight ?? 0)
        sourceComponent: controls ? controlCenter : clockPopup
    }
    Component {
        id: clockPopup
        ClockPopup {
            today: root.now
            paletteColors: root.palette
            opened: root.expanded
        }
    }
    Component {
        id: controlCenter
        ControlCenter {
            paletteColors: root.palette
            light: root.light
            readings: stream.readings
            onCommandRequested: action => {
                root.expanded = false;
                stream.sessionAction(action);
            }
        }
    }
}
