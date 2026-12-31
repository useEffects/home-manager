import QtQml
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "stream" as Stream

// One applet per bar section, so Plasma's own layout keeps the clock centred.
PlasmoidItem {
    id: root
    // Plasma's Super key looks for a launcher widget, so that part has its own id.
    readonly property string section: Plasmoid.pluginName.endsWith(".launcher") ? "launcher" : Plasmoid.configuration.section
    readonly property var part: parts[section] ?? parts.vitals
    // `before` and `after` are the space beside the content. Plasma adds 4 px between
    // widgets and KDE's tray pads its own cells, which makes every gap in the bar equal.
    readonly property var parts: ({
        launcher: {content: launcherIcon, popup: launcher, before: reach, name: qsTr("Applications")},
        workspace: {content: workspace},
        vitals: {content: vitals, name: qsTr("System Monitor"), run: () => stream.sessionAction("monitor")},
        clock: {content: clock, popup: clockPopup, before: 10, after: 10, name: qsTr("Clock and notifications")},
        media: {content: media, after: 1},
        controls: {content: controls, popup: controlCenter, before: 0, after: reach, width: 292, name: qsTr("Quick Settings")}
    })
    readonly property int reach: Design.space.sm
    property date now: new Date()

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    preloadFullRepresentation: section === "launcher"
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

    // Plasma toggles a popup by itself when a shortcut activates the widget.
    Connections {
        target: Plasmoid
        function onActivated() { root.part.run?.(); }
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
        id: compact
        readonly property int before: root.part.before ?? Design.space.xs
        readonly property int after: root.part.after ?? Design.space.xs
        implicitWidth: before + content.implicitWidth + after
        implicitHeight: Design.panel.height
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: implicitWidth

        // Plasma's compact applet provides a separate expanded highlight beneath our tab.
        Binding {
            target: compact.parent?.parent?.expandedFeedback ?? null
            property: "visible"
            value: false
            when: target !== null
        }

        PanelTab {
            anchors { left: content.left; right: content.right; margins: Design.hairline - Design.space.xs; verticalCenter: parent.verticalCenter }
            visible: root.section !== "workspace" && content.implicitWidth > 0
            highlighted: root.expanded || target.activeFocus || (compact.parent?.activeFocus ?? false)
            color: highlighted || target.containsMouse ? Design.fill : Design.colors.crust
        }
        Loader {
            id: content
            x: compact.before
            anchors.verticalCenter: parent.verticalCenter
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
        id: launcherIcon
        PanelIcon {
            source: "view-app-grid-symbolic"
            color: Design.accent
        }
    }
    Component {
        id: launcher
        Launcher {
            opened: root.expanded
            onFinished: root.expanded = false
        }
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
            spacing: Design.panel.gap + 2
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
            opened: root.expanded
            onCommandRequested: action => {
                root.expanded = false;
                stream.sessionAction(action);
            }
        }
    }
}
