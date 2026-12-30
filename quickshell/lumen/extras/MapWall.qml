import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// A Minecraft world from above, as a wallpaper. round5.py reads the world's own files and never writes to them
ExtraWindow {
    id: win
    extra: "mapwall"; title: "Wallpaper from a game map"; implicitWidth: 900; implicitHeight: 680
    property var worlds: null
    property var world: null
    property int zoom: 4
    property real mx: 0
    property real mz: 0
    property var made: null
    property int turns: 0
    property string problem: ""
    readonly property var size: { const s = win.screen, d = s ? s.devicePixelRatio || 1 : 1; return s ? [Math.round(s.width * d), Math.round(s.height * d)] : [1920, 1080] }
    readonly property string out: Lumen.home + "/.cache/lumen/map-wall.png"
    Asks { id: list; file: "round5.py"; Component.onCompleted: ask(["worlds"]); onSaid: j => { win.problem = j.error ?? ""; win.worlds = j.list ?? []; if (win.worlds.length) win.pick(win.worlds[0]) } }
    Asks { id: draw; file: "round5.py"; property bool again: false; onSaid: j => { if (again) { again = false; Qt.callLater(win.go); return } win.problem = j.error ?? ""; win.made = j.error ? null : j; win.turns++ } }
    function pick(w) { world = w; mx = w.x; mz = w.z; go() }
    function go() { if (!draw.ask(["map", world.path, String(size[0]), String(size[1]), String(zoom), String(Math.round(mx)), String(Math.round(mz)), out])) draw.again = true }
    function move(x, z) { const w = size[0] / zoom, h = size[1] / zoom; mx += x * w * 0.4; mz += z * h * 0.4; go() }
    function use() { keep.command = ["sh", "-c", 'n=1; f="$2/$3.png"; while [ -e "$f" ]; do n=$((n + 1)); f="$2/$3 $n.png"; done; mkdir -p "$2" && cp -n -- "$1" "$f" && printf %s "$f"', "sh", out, Lumen.wallDir, "Map of " + world.name.replace(/[^\p{L}\p{N} _-]/gu, "").trim().slice(0, 50)]; keep.running = true }
    Job { id: keep; onDone: text => { if (text) { Lumen.setWallpaper(text); Lumen.makeThumbs(); Action.show("wallpaper", "That's your wallpaper now") } } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: win.world ? win.world.name : "Your worlds"; warn: win.problem !== ""
            about: win.problem || (!win.worlds ? "Looking" : !win.worlds.length ? "No Minecraft worlds here" : draw.running ? "Drawing. It takes a few seconds" : "Around " + Math.round(win.mx) + ", " + Math.round(win.mz))
            Repeater { model: [["chevron_left", -1, 0], ["keyboard_arrow_up", 0, -1], ["keyboard_arrow_down", 0, 1], ["chevron_right", 1, 0]]; IconButton { required property var modelData; visible: win.world !== null; icon: modelData[0]; onClicked: win.move(modelData[1], modelData[2]) } }
            IconButton { visible: win.world !== null; icon: "remove"; enabled: win.zoom > 2; opacity: enabled ? 1 : 0.3; onClicked: { win.zoom = win.zoom / 2; win.go() } }
            IconButton { visible: win.world !== null; icon: "add"; enabled: win.zoom < 16; opacity: enabled ? 1 : 0.3; onClicked: { win.zoom = win.zoom * 2; win.go() } }
            PillButton { visible: !!win.made; enabled: !draw.running; icon: "wallpaper"; text: "Use it"; primary: true; onClicked: win.use() }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
            Image { id: pic; anchors { fill: parent; margins: 8 } fillMode: Image.PreserveAspectFit; cache: false; asynchronous: true; smooth: false; source: win.made ? "file://" + win.out + "?" + win.turns : ""; opacity: draw.running ? 0.5 : 1 }
        }
        Flickable {
            visible: (win.worlds?.length ?? 0) > 1; Layout.fillWidth: true; implicitHeight: 36; contentWidth: names.implicitWidth; clip: true
            Row { id: names; spacing: 6; Repeater { model: win.worlds ?? []; PillButton { required property var modelData; text: modelData.name; primary: win.world?.path === modelData.path; onClicked: win.pick(modelData) } } }
        }
    }
}
