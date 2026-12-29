import QtQuick
import ".."

// The island as a window from 1998. Island.qml leaves 26 pixels for the title bar while something is open
Item {
    id: w
    property var win
    property Item island
    readonly property bool open: win.panel !== ""
    readonly property var names: ({ control: "Control Panel", launcher: "Run", studio: "Display Properties", power: "Shut Down Lumen", overview: "Workspaces", scenes: "Scenes", ask: "Help", forum: "Network Neighborhood", switcher: "Task Switcher", whatsnew: "What's New", welcome: "Welcome to Lumen" })
    Item {
        x: w.island.x; width: w.island.width; height: w.island.bodyHeight; y: w.win.bottom ? w.win.height - height - w.win.away : w.win.away
        Bevel { anchors.fill: parent }
        Rectangle {
            visible: w.open; x: 3; y: 3; width: parent.width - 6; height: 20
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#000080" } GradientStop { position: 1; color: "#1084d0" } }
            // four little panes
            Grid { x: 4; anchors.verticalCenter: parent.verticalCenter; columns: 2; spacing: 1; Repeater { model: ["#f35325", "#81bc06", "#05a6f0", "#ffba08"]; Rectangle { required property string modelData; width: 6; height: 6; color: modelData } } }
            Label { x: 22; anchors.verticalCenter: parent.verticalCenter; text: w.names[w.win.panel] ?? "Lumen"; color: "white"; font.pixelSize: 12; font.weight: Font.Bold }
            Rectangle {
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter } width: 16; height: 15; color: "#c3c3c3"
                Bevel { anchors.fill: parent; down: x.pressed }
                Canvas { anchors.centerIn: parent; width: 8; height: 7; onPaint: { const c = getContext("2d"); c.fillStyle = "#000"; for (let i = 0; i < 7; i++) { c.fillRect(i, i, 2, 1); c.fillRect(6 - i, i, 2, 1) } } }
                MouseArea { id: x; anchors.fill: parent; onClicked: Lumen.close() }
            }
        }
    }
}
