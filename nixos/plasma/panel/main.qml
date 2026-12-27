import QtQml
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "stream" as Stream

// One applet per bar section, so Plasma's own layout keeps the clock centred.
PlasmoidItem {
    id: root
    readonly property string section: Plasmoid.configuration.section
    readonly property var part: parts[section] ?? parts.vitals
    readonly property var parts: ({
        workspace: {content: workspace},
        vitals: {content: vitals, name: qsTr("System Monitor"), run: () => stream.sessionAction("monitor")},
        clock: {content: clock, popup: clockPopup, name: qsTr("Clock and notifications")},
        media: {content: media},
        controls: {content: controls, popup: controlCenter, width: 292, name: qsTr("Quick Settings")}
    })
    property date now: new Date()

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    toolTipMainText: ""
    toolTipSubText: ""

    function percent(value) { return Number.isFinite(value) ? `${value}%` : "\u2014"; }
    onExpandedChanged: () => {
        if (section === "controls")
            NotificationFocus.clearance = expanded ? fullRepresentationItem.height + 2 * Design.popover.padding + Design.space.md : 0;
    }
    function activate() {
        if (part.popup)
            expanded = !expanded;
        else
            part.run?.();
    }

    Connections {
        target: Plasmoid
        function onActivated() { root.activate(); }
    }

    Stream.PanelStream { id: stream }
    function startStream() { stream.start(section); }
    Component.onCompleted: startStream()
    onSectionChanged: Qt.callLater(startStream)

    Timer {
        interval: 1000
        running: root.section === "clock"
        repeat: true
        onTriggered: root.now = new Date()
    }

    Instantiator {
        active: root.section === "clock"
        delegate: Toasts {}
    }

    compactRepresentation: Item {
        implicitWidth: content.implicitWidth + Design.space.lg * 2
        implicitHeight: Design.panel.height
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: implicitWidth

        // Plasma's theme draws the same capsule while a popup is open.
        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: Design.panel.pill
            radius: height / 2
            color: Design.fill
            visible: target.containsMouse || target.activeFocus
        }
        Loader {
            id: content
            anchors.centerIn: parent
            sourceComponent: root.part.content
        }
        MouseArea {
            id: target
            anchors.fill: parent
            visible: !!root.part.name
            hoverEnabled: true
            activeFocusOnTab: visible
            Accessible.role: Accessible.Button
            Accessible.name: root.part.name ?? ""
            Accessible.onPressAction: root.activate()
            Keys.onReturnPressed: root.activate()
            Keys.onSpacePressed: root.activate()
            onClicked: root.activate()
        }
    }

    fullRepresentation: Loader {
        sourceComponent: root.part.popup ?? null
        Layout.minimumWidth: root.part.width ?? item?.implicitWidth ?? 0
        Layout.maximumWidth: Layout.minimumWidth
        Layout.minimumHeight: item?.implicitHeight ?? 0
        Layout.maximumHeight: Layout.minimumHeight
    }

    Component {
        id: workspace
        WorkspacePills {
            onActivate: desktop => stream.activateWorkspace(desktop)
            onOverview: stream.toggleOverview()
        }
    }
    Component {
        id: vitals
        Row {
            readonly property var readings: stream.readings
            readonly property int heat: readings.temperature ?? 0
            spacing: Design.space.lg

            StatusReading {
                visible: Number.isFinite(parent.readings.temperature)
                icon: "temperature-symbolic"
                value: `${parent.heat}\u00b0`
                color: Design.colors[parent.heat >= 80 ? "red" : parent.heat >= 65 ? "yellow" : "green"]
            }
            StatusReading {
                icon: "cpu-symbolic"
                value: root.percent(parent.readings.cpu)
                color: Design.colors.mauve
            }
            StatusReading {
                icon: "memory-symbolic"
                value: root.percent(parent.readings.ram)
                color: Design.colors.blue
            }
            StatusReading {
                icon: "storage-symbolic"
                value: root.percent(parent.readings.disk)
                color: Design.colors.maroon
            }
        }
    }
    Component {
        id: clock
        Text {
            text: Qt.formatDateTime(root.now, "ddd d MMM\u2002h:mm AP")
            color: Design.colors.text
            font: Design.barFont
        }
    }
    Component {
        id: media
        Row {
            spacing: Design.space.md
            StatusReading {
                icon: "go-bottom-symbolic"
                value: stream.readings.download ?? "\u2014"
                color: Design.colors.teal
            }
            Spectrum {
                visible: stream.readings.playing === true
                anchors.verticalCenter: parent.verticalCenter
                levels: stream.readings.levels
            }
        }
    }
    Component {
        id: controls
        QuickStatus {
            readings: stream.readings
            TrayBridge { anchor: parent }
        }
    }

    Component {
        id: clockPopup
        ClockPopup {
            now: root.now
            opened: root.expanded
        }
    }
    Component {
        id: controlCenter
        ControlCenter {
            readings: stream.readings
            onCommandRequested: action => {
                root.expanded = false;
                stream.sessionAction(action);
            }
        }
    }
}
