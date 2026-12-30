import QtQuick
import QtQuick.Layouts
import QtMultimedia
import Quickshell
import ".."

// A few seconds of a video as a small square GIF
ExtraWindow {
    id: win
    extra: "gifface"; title: "Video as a profile picture"; implicitWidth: 720; implicitHeight: 620
    property string path: ""
    property real from: 0
    property real length: 3
    property real across: 0.5
    property int side: 256
    property string problem: ""
    property var made: null
    Asks { id: ask; file: "round5.py"; onSaid: j => { win.problem = j.error ?? ""; if (j.saved) win.made = j } }
    function open(p) { if (!/\.(mp4|m4v|mov|webm|mkv|avi|gif)$/i.test(p)) { problem = "That isn't a video"; return } problem = ""; made = null; from = 0; path = p.startsWith("~/") ? Lumen.home + p.slice(1) : p }
    // no sound: only the pictures are used
    MediaPlayer { id: player; source: win.path ? "file://" + encodeURI(win.path).replace(/[#?]/g, encodeURIComponent) : ""; videoOutput: view; onErrorOccurred: win.problem = "That video can't be played"; onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia) { play() } }
    Timer { interval: 60; repeat: true; running: win.path !== "" && !win.made; onTriggered: if (player.position > (win.from + win.length) * 1000 || player.position < win.from * 1000 - 400 || player.playbackState === MediaPlayer.StoppedState && player.duration > 0) { player.position = win.from * 1000; player.play() } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Video as a profile picture"; warn: win.problem !== ""; about: win.problem || (win.made ? "Saved in Pictures, " + (win.made.size / 1048576).toFixed(1) + " MB" : win.path ? "Pull the square, and pick when it starts" : "Drop a video here")
            PillButton { visible: !!win.made; icon: "undo"; text: "Again"; onClicked: win.made = null }
            PillButton { visible: win.path !== "" && !win.made; icon: "gif_box"; text: "Make it"; primary: true; busy: ask.running; onClicked: ask.ask(["gif", win.path, String(win.from), String(win.length), String(win.side), String(win.across)]) }
            PillButton { visible: !!win.made; icon: "folder_open"; text: "Show it"; onClicked: Quickshell.execDetached(["xdg-open", Lumen.home + "/Pictures"]) }
        }
        FileSpot { Layout.fillWidth: true; about: "A video, like ~/Videos/clip.mp4"; onGiven: p => win.open(p) }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            DropHere { visible: win.path === ""; icon: "movie"; text: "Drop it here" }
            DropArea { anchors.fill: parent; onDropped: d => { const u = d.urls.map(String).find(u => u.startsWith("file://")); if (u) win.open(decodeURIComponent(u.slice(7))) } }
            VideoOutput { id: view; anchors.fill: parent; visible: win.path !== "" && !win.made }
            Rectangle {
                id: square
                readonly property rect r: view.contentRect
                readonly property real s: Math.min(r.width, r.height)
                visible: view.visible && s > 0; x: r.x + (r.width - s) * win.across; y: r.y + (r.height - s) * win.across; width: s; height: s; color: "transparent"; border.width: 2; border.color: Theme.accent
                MouseArea { anchors.fill: parent; cursorShape: Qt.SizeAllCursor; preventStealing: true; property real x0; property real was; onPressed: e => { const p = mapToItem(view, e.x, e.y); x0 = p.x + p.y; was = win.across }
                            onPositionChanged: e => { const p = mapToItem(view, e.x, e.y), room = Math.max(square.r.width, square.r.height) - square.s; if (room > 1) win.across = Math.max(0, Math.min(1, was + (p.x + p.y - x0) / room)) } }
            }
            AnimatedImage { anchors.centerIn: parent; width: Math.min(parent.height, win.side * 1.3); height: width; cache: false; visible: !!win.made; source: win.made ? "file://" + encodeURI(win.made.saved).replace(/[#?]/g, encodeURIComponent) : ""; playing: visible }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 10; visible: win.path !== "" && !win.made
            Slider { readonly property real room: Math.max(0.1, player.duration / 1000 - 0.5); Layout.fillWidth: true; icon: "schedule"; value: win.from / room; text: "From " + win.from.toFixed(1) + " s"; onMoved: v => { win.from = Math.round(v * room * 10) / 10; player.position = win.from * 1000 } }
            Slider { Layout.preferredWidth: 200; icon: "timer"; value: (win.length - 1) / 7; text: win.length + " s"; onMoved: v => win.length = Math.round((1 + v * 7) * 2) / 2 }
            PillButton { text: win.side + " px"; onClicked: win.side = win.side === 128 ? 256 : win.side === 256 ? 512 : 128 }
        }
    }
}
