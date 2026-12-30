import QtQuick
import QtMultimedia
import ".."

// Plays a voice note. It's fetched once somebody presses play
Row {
    id: v
    property var card
    property string file: ""
    property bool busy: false
    readonly property bool on: player.playbackState === MediaPlayer.PlayingState
    spacing: 10
    MediaPlayer { id: player; source: v.file ? "file://" + v.file : ""; audioOutput: AudioOutput {} }
    PillButton {
        icon: v.on ? "pause" : "play_arrow"; primary: true; busy: v.busy
        onClicked: {
            if (v.on) { player.pause(); return }
            if (v.file) { player.play(); return }
            v.busy = true;
            Forum.send({ do: "media", id: v.card.id, kind: "voice" }, a => { if (!v) return; v.busy = false; if (a.path) { v.file = a.path; player.play() } else Forum.error = a.error });
        }
    }
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 150; height: 5; radius: Theme.r(3); color: Theme.alpha(Theme.text, 0.14); Rectangle { height: parent.height; radius: parent.radius; color: Theme.accent; width: player.duration > 0 ? parent.width * player.position / player.duration : 0 } }
    Label { anchors.verticalCenter: parent.verticalCenter; text: (v.card?.secs ?? 0) + " s"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
}
