import QtQuick
import Quickshell
import ".."

// While an app uses the microphone, the music stops or gets quiet. After that it's as it was, unless somebody changed it in between.
Scope {
    id: root
    readonly property bool talking: Sys.micUsers.length > 0
    property var player: null
    property real was: -1
    property real to: -1
    onTalkingChanged: wait.restart()
    // an app that only tries the microphone for a moment doesn't count
    Timer { id: wait; interval: 700; onTriggered: root.talking ? root.quiet() : root.back() }
    function quiet() {
        if (player || !Play.playing) return;
        player = Play.player;
        if (Extras.opt("callquiet", "how") === "quiet" && player.volumeSupported) { was = player.volume; to = was * 0.25; player.volume = to } else { was = -1; player.pause() }
    }
    function back() {
        const p = player; if (!p) return; player = null;
        if (was >= 0) { if (Math.abs(p.volume - to) < 0.03) p.volume = was; was = -1 } else if (!p.isPlaying) p.play();
    }
    Component.onDestruction: back()
}
