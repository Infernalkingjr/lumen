import QtQuick
import QtMultimedia
import Quickshell.Widgets

// The video you're looking at plays in its place, without sound until you click the speaker.
ClippingRectangle {
    id: c
    property string path: ""
    property bool loud: false
    readonly property bool ready: player.hasVideo && player.position > 0
    radius: 26; color: "black"; opacity: ready ? 1 : 0; visible: path !== ""
    Behavior on opacity { NumberAnimation { duration: 200 } }
    onPathChanged: loud = false
    MediaPlayer {
        id: player
        source: c.path ? "file://" + c.path.split("/").map(encodeURIComponent).join("/") : ""
        videoOutput: out; loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { muted: !c.loud }
        onSourceChanged: if (source != "") play(); else stop()
    }
    VideoOutput { id: out; anchors.fill: parent }
    Rectangle {
        anchors { right: parent.right; bottom: parent.bottom; margins: 14 }
        width: 38; height: 38; radius: 19; color: Look.alpha(Look.bg, 0.8)
        Icon { anchors.centerIn: parent; name: c.loud ? "volume_up" : "volume_off"; size: 20 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: c.loud = !c.loud }
    }
    Rectangle { anchors { left: parent.left; bottom: parent.bottom } height: 4; color: Look.accent; width: player.duration > 0 ? parent.width * player.position / player.duration : 0 }
}
