pragma Singleton
import QtQuick
import Quickshell

// The sleep timer: the music gets quieter for the last half minute, stops, and the player gets its own volume back.
// Its window is extras/SleepTimer.qml, and there's a button on the music card.
Singleton {
    id: root
    property real end: 0             // when it's over, in ms
    property bool song: false        // at the end of this song instead
    property string title: ""
    property var player: null
    property real was: -1            // the volume before it got quieter
    readonly property bool on: end > 0 || song
    readonly property int fade: 30000
    property real now: 0
    readonly property string left: song ? "This song" : Math.max(1, Math.ceil((end - now) / 60000)) + " min"
    function start(min) { stop(); player = Play.player; if (!player) return; if (min) end = Date.now() + min * 60000; else { song = true; title = Play.title } now = Date.now() }
    function stop() { back(); end = 0; song = false; player = null }
    function back() { if (was >= 0 && player?.volumeSupported) player.volume = was; was = -1 }
    readonly property bool allowed: Extras.on("sleeptimer")
    onAllowedChanged: if (!allowed) stop()
    // the player was closed
    onPlayerChanged: if (!player) { end = 0; song = false; was = -1 }
    Timer {
        interval: root.end && root.end - root.now < root.fade + 5000 ? 250 : 2000; repeat: true; running: root.on
        onTriggered: {
            root.now = Date.now();
            const p = root.player; if (!p) { root.stop(); return }
            const left = root.song ? (p.trackTitle !== root.title ? 0 : p.lengthSupported && p.length > 0 ? (p.length - p.position) * 1000 : root.fade * 9) : root.end - root.now;
            if (root.song) interval = left < root.fade ? 250 : 1000;
            if (left <= (root.song ? 600 : 0)) { if (p.isPlaying) p.pause(); done.restart(); root.end = 0; root.song = false; return }
            if (left < root.fade && p.volumeSupported) { if (root.was < 0) root.was = p.volume; p.volume = root.was * Math.max(0, left / root.fade) }
        }
    }
    // only once it's really quiet, or the last note would come back loud
    Timer { id: done; interval: 700; onTriggered: root.stop() }
}
