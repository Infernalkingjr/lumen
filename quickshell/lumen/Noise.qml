pragma Singleton
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io

// The noise mixer's sounds. extras/noise.py makes them the first time, and they go on when the window is closed.
Singleton {
    id: root
    readonly property var list: [{ id: "rain", name: "Rain", icon: "rainy" }, { id: "waves", name: "Waves", icon: "waves" }, { id: "wind", name: "Wind", icon: "air" }, { id: "fire", name: "Fire", icon: "local_fire_department" }, { id: "deep", name: "Deep hum", icon: "blur_on" }]
    readonly property string dir: Quickshell.env("HOME") + "/.cache/lumen/noise"
    property var made: []            // which are there
    property bool failed: false
    property var loud: ({})          // id → 0 to 1
    property bool playing: false
    readonly property bool allowed: Extras.on("noise")
    readonly property bool making: maker.running
    onAllowedChanged: if (!allowed) playing = false
    function set(id, v) { loud = Object.assign({}, loud, { [id]: v < 0.02 ? 0 : v }); if (v >= 0.02) playing = true; save.restart() }
    function make() { if (made.length < list.length && !maker.running) { made = []; maker.running = true } }
    Process {
        id: maker
        command: ["nice", "python3", "-I", Quickshell.shellDir + "/extras/noise.py", root.dir]
        stdout: SplitParser { onRead: l => { if (root.list.some(s => s.id === l)) root.made = [...root.made, l] } }
        onExited: code => root.failed = code !== 0
    }
    Variants {
        model: root.allowed && root.playing ? root.list.filter(s => root.made.includes(s.id) && (root.loud[s.id] ?? 0) > 0).map(s => s.id) : []
        Scope {
            id: one
            required property string modelData
            SoundEffect { source: "file://" + root.dir + "/" + one.modelData + ".wav"; loops: SoundEffect.Infinite; volume: Math.pow(root.loud[one.modelData] ?? 0, 1.7); Component.onCompleted: play() }
        }
    }
    FileView { id: file; path: Quickshell.env("HOME") + "/.config/lumen/noise.json"; printErrors: false; blockLoading: true; onLoaded: { try { const j = JSON.parse(text()), l = {}; for (const s of root.list) if (j[s.id] > 0 && j[s.id] <= 1) l[s.id] = j[s.id]; root.loud = l } catch (e) {} } }
    Timer { id: save; interval: 500; onTriggered: file.setText(JSON.stringify(root.loud) + "\n") }
}
