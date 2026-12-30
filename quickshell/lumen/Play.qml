pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Whatever is playing, for everything in Lumen that shows music.
Singleton {
    id: w
    // hum comes first for as long as it's open with a song in it, also while that's paused
    readonly property var hum: Mpris.players.values.find(p => p.desktopEntry === "local.hum.Player" && (p.trackTitle ?? "") !== "") ?? null
    readonly property var player: hum ?? Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool has: (player?.trackTitle ?? "") !== ""
    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool shown: playing || hum !== null     // in the island
    readonly property string title: has ? player.trackTitle : "Nothing playing"
    readonly property string artist: has ? player.trackArtist ?? "" : ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property bool timed: has && (player?.lengthSupported ?? false) && player.length > 0
    readonly property real part: timed ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    function toggle() { player?.togglePlaying() }
    function next() { player?.next() }
    function previous() { player?.previous() }
    readonly property bool watched: Zen.alone || ["music", "recordplayer", "cassette"].some(id => Desktop.isOn(id))
    Timer { interval: 1000; repeat: true; running: !Desktop.covered && (Desktop.on || Zen.alone) && w.watched && w.playing; triggeredOnStart: true; onTriggered: w.player.positionChanged() }
}
