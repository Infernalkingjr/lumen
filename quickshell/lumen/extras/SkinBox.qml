import QtQuick
import ".."

// Where the island is, for what a style draws around it. Island.qml leaves `head` pixels for a title while something is open
Item {
    id: b
    property var win
    property Item island
    readonly property bool open: win.panel !== ""
    readonly property bool hangs: win.attached
    readonly property bool shut: win.mode === "compact" || win.mode === "hover"
    readonly property real head: win.inset
    readonly property string title: ({ control: "Controls", launcher: "Launcher", studio: "Looks", power: "Leaving", overview: "Workspaces", scenes: "Scenes", ask: "Ask", forum: "Forum", switcher: "Windows", whatsnew: "What's new", welcome: "Welcome" })[win.panel] ?? "Lumen"
    default property alias inside: at.data
    visible: win.bodied
    Item { id: at; x: b.island.x; width: b.island.width; height: b.island.bodyHeight
           y: b.hangs ? (b.win.bottom ? b.win.height - height - b.win.edge + b.win.slide : b.win.edge - b.win.slide) : b.island.y }
}
