pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "extras" as Bits

// The picture of the song that's on: its colours, and the ones before it. Only looks while an extra wants it
Singleton {
    id: c
    readonly property bool wanted: Extras.on("albumtheme") || Desktop.isOn("albumwall") || Extras.on("songwall")
    readonly property string url: wanted && Play.has ? Play.art : ""
    readonly property string dir: Lumen.home + "/.cache/lumen/covers"
    property var colours: []         // [[how many, "#rrggbb"], …] of the one that's on
    property string of: ""           // the address those are from
    property bool on: false          // something plays, or did a moment ago
    property var wall: []            // newest first: { file, title, artist }
    onUrlChanged: { if (url && url !== of) soon.restart() }
    Component.onCompleted: if (url) soon.restart()
    readonly property bool playing: wanted && Play.playing
    onPlayingChanged: if (playing) { rest.stop(); on = true } else rest.restart()
    Timer { id: rest; interval: 8000; onTriggered: c.on = false }
    Timer { id: soon; interval: 350; onTriggered: { if (!c.url || c.url === c.of) return; if (get.running) { restart(); return } get.url = c.url; get.running = true } }
    Process {
        id: get
        property string url
        command: ["timeout", "30", "python3", "-I", Quickshell.shellPath("extras/cover.py"), url, c.dir]
        stdout: StdioCollector { id: out }
        onExited: code => {
            c.of = url;
            let j = null; try { if (code === 0) j = JSON.parse(out.text) } catch (e) {}
            c.colours = j?.colours ?? [];
            if (j && Desktop.isOn("albumwall") && c.url === url && !c.wall.some(w => w.file === j.file)) { const gone = c.wall.slice(59); c.wall = [{ file: j.file, title: Play.title.slice(0, 120), artist: Play.artist.slice(0, 120) }, ...c.wall].slice(0, 60); kept.keep(c.wall); if (gone.length) Quickshell.execDetached(["rm", "-f", "--", ...gone.map(w => w.file)]) }
            if (c.url && c.url !== c.of) soon.restart();
        }
    }
    function forget() { wall = []; kept.keep([]); of = ""; Quickshell.execDetached(["sh", "-c", 'rm -f -- "$1"/*.jpg', "sh", dir]) }
    Bits.Kept { id: kept; name: "covers"; onRead: t => { const l = JSON.parse(t); if (Array.isArray(l)) c.wall = l.filter(w => w && typeof w.file === "string" && /^[0-9a-f]{24}\.jpg$/.test(w.file.replace(c.dir + "/", ""))).slice(0, 60).map(w => ({ file: w.file, title: String(w.title ?? ""), artist: String(w.artist ?? "") })) } }
}
