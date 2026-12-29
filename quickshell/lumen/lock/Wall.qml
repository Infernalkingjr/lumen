import QtQuick

// The wallpaper: a picture, a GIF, a video, or one of the live ones.
Item {
    id: wall
    property bool playing: true
    readonly property string url: Look.wallpaper ? "file://" + Look.wallpaper.split("/").map(encodeURIComponent).join("/") : ""
    Image { anchors.fill: parent; visible: Look.kind !== "video"; source: Look.kind === "video" ? "" : wall.url; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(wall.width, wall.height); cache: false }
    Loader { anchors.fill: parent; active: Look.kind === "gif" && Look.moving; sourceComponent: AnimatedImage { source: wall.url; fillMode: Image.PreserveAspectCrop; cache: false; playing: wall.playing } }
    // files of their own: without the video part of Qt, only this one is missing
    Loader { anchors.fill: parent; active: Look.kind === "video"; source: active ? "WallVideo.qml" : ""; onLoaded: { item.url = wall.url; item.playing = Qt.binding(() => wall.playing && Look.moving) } }
    Loader {
        anchors.fill: parent; active: Look.kind === "live"
        sourceComponent: Item {
            layer.enabled: true; layer.smooth: true; layer.textureSize: Qt.size(Math.max(1, width * 0.6), Math.max(1, height * 0.6))
            ShaderEffect {
                id: fx
                anchors.fill: parent; opacity: status === ShaderEffect.Error ? 0 : 1
                property real time: 40
                property size res: Qt.size(width, height)
                fragmentShader: ("file://" + Look.home + "/.config/quickshell/lumen/live/" + Look.wallpaper.split("/").pop().replace(/\.live\.png$/, "") + ".frag.qsb")
            }
            Timer { interval: 33; repeat: true; running: wall.playing && Look.moving; onTriggered: fx.time += 0.033 }
        }
    }
}
