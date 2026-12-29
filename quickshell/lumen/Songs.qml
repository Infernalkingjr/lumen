pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "TimeRules.js" as Rules

// The songs that were played, in ~/.config/lumen/songs.json and nowhere else. One counts after half a minute of it.
// extras/SongHistory.qml keeps it awake, extras/TopSongs.qml shows it.
Singleton {
    id: root
    property var list: []            // oldest first: { t, a, at }
    property bool loaded: false
    readonly property string song: Play.has ? Play.title + "\n" + Play.artist : ""
    property int heard: 0
    property bool noted: false
    onSongChanged: { heard = 0; noted = false }
    Timer {
        interval: 1000; repeat: true; running: Extras.on("songhistory") && root.loaded && Play.playing && root.song !== "" && !root.noted
        onTriggered: if (++root.heard >= 30) { root.noted = true; root.list = Rules.cleanSongs([...root.list, { t: Play.title, a: Play.artist, at: Date.now() - 30000 }]); root.write() }
    }
    // the same song again: it starts over
    Connections { target: Play.player; enabled: root.noted; function onPositionChanged() { if ((Play.player?.position ?? 99) < 2) { root.heard = 0; root.noted = false } } }
    function forget() { list = []; write() }
    function write() { file.setText(JSON.stringify(list) + "\n") }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/songs.json"; printErrors: false; blockLoading: true
        onLoaded: { if (root.loaded) return; try { root.list = Rules.cleanSongs(JSON.parse(text())) } catch (e) { console.warn("lumen: bad songs.json", e) } root.loaded = true }
        onLoadFailed: root.loaded = true
    }
}
