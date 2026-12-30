import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "PieceRules.js" as Pieces

// Build your own bar: the pieces on the island in a picture of it, and the others under it.
// Drag one to where it should be, or out of the picture to take it off.
Item {
    id: b
    // a MacBook's camera is in the picture too, where the first space is. It stays, and the pieces go around it
    readonly property bool camera: Prefs.place !== "bottom" && !Extras.on("standing") && Hyprland.monitors.values.some(m => Pieces.camera(m.width, m.height) !== null)
    readonly property var list: camera ? Pieces.around(Pieces.now(Prefs.all)) : Pieces.now(Prefs.all)
    readonly property int eye: camera ? list.indexOf("gap") : -1
    readonly property int real: list.length - (eye >= 0 ? 1 : 0)
    readonly property var rest: Pieces.LIST.concat(Extras.pieces.map(e => ({ id: "x." + e.id, name: e.name, icon: e.icon }))).filter(p => p.id === "gap" || !list.includes(p.id))
    function about(id) { return Pieces.get(id) ?? Extras.pieces.find(e => "x." + e.id === id) ?? { name: "", icon: "" } }
    property string held: ""         // the piece on the pointer
    property int from: -1            // where it was, -1: not on the bar
    property int at: -1              // where it would go, -1: off the bar
    property point spot
    implicitHeight: col.implicitHeight
    function save(l) { Prefs.set("pieces", l) }
    function move(p) {
        spot = p;
        const q = bar.mapFromItem(b, p.x, p.y);
        if (q.x < 0 || q.y < -8 || q.x > bar.width || q.y > bar.height + 8) { at = -1; return }
        const f = flow.mapFromItem(b, p.x, p.y);
        let i = 0;
        for (; i < on.count; i++) { const c = on.itemAt(i); if (f.y < c.y - 3 || (f.y < c.y + c.height + 3 && f.x < c.x + c.width / 2)) break }
        at = i;
    }
    function drop() {
        const id = held, f = from, to = at; held = ""; from = -1; at = -1;
        if (to >= 0) save(Pieces.put(list, id, to, f)); else if (f >= 0 && f !== eye && real > 1) save(Pieces.take(list, f));
    }

    component Chip: Rectangle {
        id: chip
        required property string piece
        property int place: -1
        readonly property bool eye: place >= 0 && place === b.eye
        readonly property var p: eye ? { name: "Camera", icon: "photo_camera" } : b.about(piece)
        readonly property bool lifted: b.held === piece && b.from === place && (place >= 0 || piece !== "gap")
        width: words.implicitWidth + 20; height: 30; radius: Theme.r(15)
        color: eye ? "#000000" : m.containsMouse ? Theme.surface2 : Theme.alpha(Theme.text, 0.07)
        opacity: lifted ? 0.3 : 1
        Row {
            id: words
            anchors.centerIn: parent; spacing: 6
            Icon { anchors.verticalCenter: parent.verticalCenter; name: chip.p.icon; size: 15; color: chip.place >= 0 ? Theme.accent : Theme.subtext }
            Label { anchors.verticalCenter: parent.verticalCenter; text: chip.p.name; font.pixelSize: Theme.px(12); color: chip.eye ? "#ffffff" : Theme.text }
        }
        MouseArea {
            id: m
            property point start
            anchors.fill: parent; hoverEnabled: true; preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: e => start = Qt.point(e.x, e.y)
            onPositionChanged: e => {
                if (!pressed) return;
                if (b.held === "" && Math.abs(e.x - start.x) + Math.abs(e.y - start.y) < 8) return;
                if (b.held === "") { b.from = chip.place; b.held = chip.piece }
                b.move(mapToItem(b, e.x, e.y));
            }
            onReleased: if (b.held !== "") b.drop(); else if (chip.place < 0) b.save(Pieces.add(b.list, chip.piece, b.camera))
            onCanceled: { b.held = ""; b.from = -1; b.at = -1 }
        }
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 10
        Rectangle {
            id: bar
            Layout.fillWidth: true; implicitHeight: flow.height + 20; radius: Theme.r(24)
            color: Theme.ground; border.width: b.held !== "" ? 2 : 1; border.color: b.at >= 0 ? Theme.accent : Theme.alpha(Theme.text, 0.15)
            Flow {
                id: flow
                x: 12; y: 10; width: parent.width - 24; height: implicitHeight; spacing: 6
                Repeater { id: on; model: b.list; Chip { required property string modelData; required property int index; piece: modelData; place: index } }
            }
            Rectangle {     // where it would go
                readonly property Item next: b.at >= 0 && b.at < on.count ? on.itemAt(b.at) : null
                readonly property Item last: b.at >= 0 && on.count > 0 ? on.itemAt(on.count - 1) : null
                visible: b.held !== "" && b.at >= 0
                width: 3; height: 26; radius: 1.5; color: Theme.accent
                x: 12 + (next ? next.x - 4.5 : last ? last.x + last.width + 2 : 0); y: 12 + (next ? next.y : last ? last.y : 0)
            }
        }
        Label { text: b.held !== "" && b.from >= 0 && b.at < 0 ? (b.from === b.eye ? "The camera stays" : b.real > 1 ? "Let go to take it off" : "One has to stay") : b.eye >= 0 ? "Pieces go left or right of the camera. Click one to add it to the emptier side, or drag it. Drag it out to take it off." : "Click one to add it, or drag it to its place. Drag it out to take it off." + (Extras.on("thirds") ? " The first two spaces cut it in three." : Extras.on("fullbar") ? " A space pushes things apart." : ""); color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.leftMargin: 4 }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater { model: b.rest; Chip { required property var modelData; piece: modelData.id } }
        }
    }
    Rectangle {     // the one on the pointer
        visible: b.held !== ""; z: 5
        readonly property var p: b.from >= 0 && b.from === b.eye ? { name: "Camera", icon: "photo_camera" } : b.about(b.held)
        x: b.spot.x - width / 2; y: b.spot.y - height / 2; width: g.implicitWidth + 20; height: 30; radius: Theme.r(15); color: Theme.accent
        Row {
            id: g
            anchors.centerIn: parent; spacing: 6
            Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.parent.p.icon; size: 15; color: Theme.accentFg }
            Label { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.p.name; font.pixelSize: Theme.px(12); color: Theme.accentFg }
        }
    }
}
