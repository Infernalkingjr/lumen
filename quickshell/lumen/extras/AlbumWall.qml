import QtQuick
import ".."

// The covers of the songs that played, like sleeves on a wall. A new one flips in
Item {
    id: a
    readonly property int across: Extras.opt("albumwall", "size")
    readonly property int down: Extras.opt("albumwall", "size")
    readonly property real side: Math.floor((288 - (across - 1) * 5) / across)
    readonly property var list: Covers.wall
    readonly property bool live: !Desktop.covered && !Sys.locked && !LowPower.on
    property var shown: []           // which one hangs in each place
    property var over: null
    implicitWidth: across * side + (across - 1) * 5; implicitHeight: down * side + (down - 1) * 5
    // a full wall, also when there are only a few: then some places stay empty
    function hang() { shown = Array.from({ length: across * down }, (_, i) => list[i]?.file ?? "") }
    onAcrossChanged: hang()
    onListChanged: {
        const n = across * down, first = list[0]?.file ?? "";
        if (shown.length !== n || !list.length || list.length <= n) { hang(); return }
        if (!shown.includes(first)) { const s = shown.slice(); s[Math.floor(Math.random() * n)] = first; shown = s }
    }
    Component.onCompleted: hang()
    // now and then one makes way for another
    Timer { interval: 20000; repeat: true; running: a.live && a.list.length > a.across * a.down; onTriggered: { const free = a.list.filter(w => !a.shown.includes(w.file)); if (!free.length) return; const s = a.shown.slice(); s[Math.floor(Math.random() * s.length)] = free[Math.floor(Math.random() * free.length)].file; a.shown = s } }
    Grid {
        columns: a.across; spacing: 5
        Repeater {
            model: a.across * a.down
            Item {
                id: cell
                required property int index
                readonly property string want: a.shown[index] ?? ""
                property string file: ""
                width: a.side; height: a.side
                onWantChanged: if (file === "" || Theme.ms(1) === 0) file = want; else if (want !== file) flip.restart()
                Component.onCompleted: file = want
                transform: Rotation { id: turn; axis { x: 0; y: 1; z: 0 } origin.x: a.side / 2; origin.y: a.side / 2 }
                SequentialAnimation { id: flip; NumberAnimation { target: turn; property: "angle"; to: 90; duration: 260; easing.type: Easing.InQuad } ScriptAction { script: { cell.file = cell.want; turn.angle = -90 } } NumberAnimation { target: turn; property: "angle"; to: 0; duration: 320; easing.type: Easing.OutQuad } }
                Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.text, 0.06); radius: Theme.r(4) }
                Image { anchors.fill: parent; source: cell.file ? "file://" + cell.file : ""; asynchronous: true; sourceSize: Qt.size(200, 200) }
                HoverHandler { id: hov; onHoveredChanged: { const w = a.list.find(x => x.file === cell.file); if (hovered) a.over = w ?? null; else if (a.over?.file === cell.file) a.over = null } }
                Rectangle { anchors.fill: parent; visible: hov.hovered && cell.file; color: "transparent"; border.width: 2; border.color: Theme.accent }
            }
        }
    }
    Label { visible: !a.list.length; anchors.centerIn: parent; text: "Play something with a cover"; color: Theme.subtext; font.pixelSize: 12 }
    Rectangle {
        visible: a.over !== null; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 40; color: Theme.alpha(Theme.bg, 0.92)
        Label { x: 10; y: 4; width: parent.width - 20; text: a.over?.title ?? ""; font.pixelSize: 12; font.weight: Font.DemiBold }
        Label { x: 10; y: 20; width: parent.width - 20; text: a.over?.artist ?? ""; color: Theme.subtext; font.pixelSize: 11 }
    }
}
