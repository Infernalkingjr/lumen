import QtQuick
import QtQuick.Layouts

// Pick a font for one part of Lumen: every font is shown in itself.
ColumnLayout {
    id: root
    property string part: "barFont"      // barFont | font | bigFont | everything
    property string kind: "clean"
    readonly property var parts: [{ v: "everything", name: "All of it" }, { v: "barFont", name: "The island" }, { v: "font", name: "Menus and widgets" }, { v: "bigFont", name: "Big clocks" }]
    readonly property string now: part === "everything" ? (Prefs.barFont === Prefs.font && Prefs.font === Prefs.bigFont ? Prefs.font : "") : Prefs.all[part]
    spacing: 8
    Component.onCompleted: { Fonts.readInstalled(); kind = Fonts.find(now)?.kind ?? (now ? "all" : "clean") }

    component Row_: Flow {
        id: fl
        property var options
        property string value
        signal picked(string v)
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: fl.options
            PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: fl.value === modelData.v; onClicked: fl.picked(modelData.v) }
        }
    }
    Label { text: "Change the font of"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.leftMargin: 4 }
    Row_ { options: root.parts; value: root.part; onPicked: v => root.part = v }
    RowLayout {
        Layout.fillWidth: true; Layout.topMargin: 6
        Row_ { options: Fonts.kinds; value: root.kind; onPicked: v => root.kind = v }
        Rectangle {
            implicitWidth: 170; implicitHeight: 30; radius: Theme.r(15); color: Theme.alpha(Theme.text, 0.06)
            TextInput {
                id: find
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(12)
                onTextEdited: if (text.trim()) root.kind = "all"
                Label { visible: !find.text; anchors.fill: parent; text: "Search"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
            }
        }
    }
    GridView {
        id: grid
        readonly property int cols: 3
        Layout.fillWidth: true; Layout.preferredHeight: 312
        clip: true; boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / cols); cellHeight: 78
        model: Fonts.list(root.kind, find.text)
        delegate: Item {
            id: cell
            required property var modelData
            readonly property bool on: root.now === modelData.family
            width: grid.cellWidth; height: grid.cellHeight
            Rectangle {
                anchors { fill: parent; rightMargin: 6; bottomMargin: 6 }
                radius: Theme.r(14); color: cell.on ? Theme.alpha(Theme.accent, 0.16) : Theme.surface
                border.width: cell.on ? 2 : 1; border.color: cell.on ? Theme.accent : Theme.alpha(Theme.text, fm.containsMouse ? 0.2 : 0.08)
                Column {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 8 }
                    spacing: 4
                    Label { width: parent.width; text: "12:48 Lumen"; font.family: Fonts.use(cell.modelData.family); font.pixelSize: 19 * (cell.modelData.scale ?? 1) }
                    Label { width: parent.width; text: cell.modelData.name ?? cell.modelData.family; color: Theme.subtext; font.pixelSize: Theme.px(11); font.family: "Inter" }
                }
                MouseArea {
                    id: fm
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { for (const p of root.part === "everything" ? ["barFont", "font", "bigFont"] : [root.part]) Prefs.set(p, cell.modelData.family) }
                }
            }
        }
    }
}
