import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker
import "stream" as Stream

// Every app in a grid. Typing searches apps and settings; Enter opens the first match.
ColumnLayout {
    id: launcher
    required property var configuration
    property bool opened: false
    readonly property string query: field.text.trim().replace(/\s+/g, " ")
    readonly property string searchKey: query.toLowerCase()
    readonly property int columns: 5
    readonly property int cell: 74
    signal finished()
    spacing: Design.space.md

    onOpenedChanged: {
        field.clear();
        grid.positionViewAtBeginning();
        if (opened)
            field.forceActiveFocus();
    }
    onQueryChanged: {
        grid.currentIndex = query ? 0 : -1;
        grid.positionViewAtBeginning();
    }

    function preferredResult() {
        if (!searchKey)
            return "";
        const choices = configuration.searchChoices;
        for (let i = 0; i + 1 < choices.length; i += 2)
            if (choices[i] === searchKey)
                return choices[i + 1];
        return "";
    }

    function remember(result) {
        // Keep the 64 most recent query/result pairs in this applet's config.
        const choices = configuration.searchChoices;
        const updated = [searchKey, result];
        for (let i = 0; i + 1 < choices.length && updated.length < 128; i += 2)
            if (choices[i] !== searchKey)
                updated.push(choices[i], choices[i + 1]);
        configuration.searchChoices = updated;
    }

    function open(index) {
        if (index < 0 || index >= grid.count)
            return;
        if (!query) {
            if (grid.model.trigger(index, "", null))
                finished();
        } else if (!matches.querying) {
            const id = ranked.resultId(index);
            if (!ranked.sourceModel.trigger(ranked.sourceRow(index), "", null))
                return;
            if (id)
                remember(id);
            finished();
        }
    }

    Kicker.RootModel {
        id: installed
        autoPopulate: false
        flat: true
        sorted: true
        showSeparators: false
        showRootSeparator: false
        showFavoritesPlaceholder: false
        showAllApps: true
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        Component.onCompleted: refresh()
    }
    Kicker.RunnerModel {
        id: matches
        mergeResults: true
        runners: ["krunner_services", "krunner_systemsettings"]
        query: launcher.query
    }
    Stream.LauncherResults {
        id: ranked
        sourceModel: matches.count > 0 ? matches.modelForRow(0) : null
        preferredId: launcher.preferredResult()
    }

    T.TextField {
        id: field
        Layout.fillWidth: true
        implicitHeight: Design.size.level
        leftPadding: 2 * Design.space.lg + Design.icon.glyph
        rightPadding: Design.space.lg
        verticalAlignment: TextInput.AlignVCenter
        color: Design.colors.text
        selectionColor: Design.accent
        selectedTextColor: Design.ink(Design.accent)
        font: Design.labelFont
        Accessible.name: hint.text

        background: Item {
            PanelIcon {
                x: Design.space.lg
                anchors.verticalCenter: parent.verticalCenter
                source: "search-symbolic"
                color: Design.colors.subtext0
            }
            Text {
                id: hint
                x: field.leftPadding
                anchors.verticalCenter: parent.verticalCenter
                visible: !field.text
                text: qsTr("Search apps and settings")
                color: Design.colors.subtext0
                font: Design.bodyFont
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Design.hairline
                color: Design.accent
                visible: field.visualFocus
            }
        }

        // The field keeps the keyboard, so arrows move through the grid from here.
        Keys.onPressed: event => {
            const atEnd = cursorPosition === length;
            const move = {[Qt.Key_Down]: 1, [Qt.Key_Up]: 1, [Qt.Key_Right]: atEnd, [Qt.Key_Left]: atEnd && grid.currentIndex > 0}[event.key];
            if (event.key === Qt.Key_Escape && text)
                clear();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                launcher.open(Math.max(0, grid.currentIndex));
            else if (!move)
                return;
            else if (grid.currentIndex < 0)
                grid.currentIndex = 0;
            else if (event.key === Qt.Key_Down)
                grid.moveCurrentIndexDown();
            else if (event.key === Qt.Key_Up)
                grid.moveCurrentIndexUp();
            else if (event.key === Qt.Key_Right)
                grid.moveCurrentIndexRight();
            else
                grid.moveCurrentIndexLeft();
            event.accepted = true;
        }
    }

    GridView {
        id: grid
        Layout.preferredWidth: launcher.columns * launcher.cell
        Layout.preferredHeight: 5 * cellHeight
        cellWidth: launcher.cell
        cellHeight: Design.icon.launcher + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        model: launcher.query ? ranked : installed.count > 0 ? installed.modelForRow(0) : null
        // Nothing is picked until you type or press an arrow.
        onModelChanged: currentIndex = launcher.query ? 0 : -1
        onCountChanged: if (launcher.query) currentIndex = 0

        T.ScrollIndicator.vertical: T.ScrollIndicator {
            contentItem: Rectangle {
                implicitWidth: 3
                radius: 1.5
                color: Design.colors.surface2
                opacity: grid.moving ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }

        delegate: FlatButton {
            id: app
            required property int index
            required property var model
            width: grid.cellWidth
            height: grid.cellHeight
            radius: Design.radius.tile
            focusPolicy: Qt.NoFocus
            text: model.display ?? ""
            fill: GridView.isCurrentItem ? Design.shade(Design.colors.base, Design.accent, Design.tone.selected) : "transparent"
            onClicked: launcher.open(index)

            contentItem: Item {
                Kirigami.Icon {
                    id: picture
                    y: Design.space.sm
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Design.icon.launcher
                    height: width
                    source: app.model.decoration
                }
                Text {
                    anchors { top: picture.bottom; topMargin: Design.space.xs; left: parent.left; right: parent.right; leftMargin: 3; rightMargin: 3 }
                    text: app.text
                    textFormat: Text.PlainText
                    color: Design.colors.text
                    font: Design.captionFont
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    lineHeight: 0.9
                    elide: Text.ElideRight
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: !!launcher.query && grid.count === 0 && !matches.querying
            text: qsTr("Nothing found")
            color: Design.colors.subtext0
            font: Design.bodyFont
        }
    }
}
