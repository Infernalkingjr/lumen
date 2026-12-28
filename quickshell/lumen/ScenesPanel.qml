import QtQuick
import QtQuick.Layouts

// Super+Z: the scenes in a row. Arrows and Enter, the number keys, or a click.
Item {
    id: root
    property int picked: Math.max(0, Scenes.all.findIndex(s => Scenes.isNow(s)))
    readonly property int count: Scenes.all.length
    readonly property int shown: Math.min(4, count)
    readonly property int cell: 236
    implicitWidth: count ? shown * cell + 28 : 380
    implicitHeight: count ? row.height + 28 : empty.implicitHeight + 40
    focus: true
    Component.onCompleted: { forceActiveFocus(); Lumen.makeThumbs(); row.positionViewAtIndex(picked, ListView.Contain) }
    function go(i) { if (i >= 0 && i < count) { try { Scenes.use(Scenes.all[i].name) } catch (e) {} } }
    Keys.onPressed: e => {
        const by = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 }[e.key];
        if (by !== undefined && count) picked = (picked + by + count) % count;
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) go(picked);
        else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) go(e.key - Qt.Key_1);
        else if (e.key === Qt.Key_Z && Scenes.undoing) { try { Scenes.undo() } catch (e) {} }
        else return;
        e.accepted = true;
    }
    ColumnLayout {
        id: empty
        visible: root.count === 0
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 20 }
        spacing: 8
        Label { text: "No scenes yet"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
        Label { text: "A scene is your whole desktop: the theme, the wallpaper, the widgets and the apps you have open. Set it up the way you like, then save it."
                color: Theme.subtext; wrapMode: Text.Wrap; Layout.fillWidth: true }
        PillButton { Layout.topMargin: 6; text: "Save this one"; icon: "add"; primary: true; onClicked: Lumen.openStudio("scenes") }
    }
    ListView {
        id: row
        visible: root.count > 0
        x: 14; y: 14; width: parent.width - 28; height: 178
        orientation: ListView.Horizontal; clip: true; boundsBehavior: Flickable.StopAtBounds
        model: Scenes.all
        currentIndex: root.picked
        highlightMoveDuration: Theme.ms(180)
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool on: root.picked === index
            width: root.cell; height: 178
            Rectangle {
                anchors { fill: parent; margins: 4 }
                radius: Theme.r(18)
                color: Theme.alpha(Theme.text, cell.on ? 0.1 : 0)
                border.width: cell.on ? 2 : 0; border.color: Theme.accent
                Behavior on color { ColorAnimation { duration: Theme.anim } }
            }
            SceneSketch { id: sk; scene: cell.modelData; playing: cell.on; x: 14; y: 14; width: parent.width - 28; height: 120 }
            RowLayout {
                anchors { left: sk.left; right: sk.right; top: sk.bottom; topMargin: 7; leftMargin: 2; rightMargin: 2 }
                Label { text: cell.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { visible: cell.index < 9; text: cell.index + 1; color: Theme.muted; font.pixelSize: Theme.px(12) }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) root.picked = cell.index }
            TapHandler { onTapped: root.go(cell.index) }
        }
    }
}
