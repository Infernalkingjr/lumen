pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Whatever is playing, for the music widget.
Singleton {
    id: w
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool has: (player?.trackTitle ?? "") !== ""
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: has ? player.trackTitle : "Nothing playing"
    readonly property string artist: has ? player.trackArtist ?? "" : ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property bool timed: has && (player?.lengthSupported ?? false) && player.length > 0
    readonly property real part: timed ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    function toggle() { player?.togglePlaying() }
    function next() { player?.next() }
    function previous() { player?.previous() }
    Timer { interval: 1000; repeat: true; running: !Desktop.covered && Desktop.on && Desktop.isOn("music") && w.playing; triggeredOnStart: true; onTriggered: w.player.positionChanged() }
}
