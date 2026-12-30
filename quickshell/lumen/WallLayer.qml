import QtQuick
import QtMultimedia

// One wallpaper: a picture, a GIF, a video (muted, looping), or a live
// shader wallpaper (a "<name>.live.png" preview with live/<name>.frag.qsb).
Item {
    id: wl
    property string path: ""
    property bool playing: true
    property size decode
    readonly property string kind: Lumen.wallKind(path)
    readonly property real aspect: kind === "image" && loader.item?.ready ? loader.item.implicitWidth / Math.max(1, loader.item.implicitHeight) : 0      // how wide the picture is, for one long one across the workspaces
    readonly property bool ready: loader.item ? loader.item.ready === true : false

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: !wl.path ? null
                       : wl.kind === "live" ? liveC
                       : wl.kind === "video" ? videoC
                       : wl.kind === "gif" ? gifC : imageC
    }

    Component {
        id: imageC
        Image {
            readonly property bool ready: status === Image.Ready
            source: "file://" + wl.path
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; cache: false
            sourceSize: wl.decode
        }
    }

    Component {
        id: gifC
        AnimatedImage {
            readonly property bool ready: status === AnimatedImage.Ready
            source: "file://" + wl.path
            fillMode: Image.PreserveAspectCrop
            cache: false
            playing: wl.playing
        }
    }

    Component {
        id: videoC
        Item {
            id: vid
            property bool ready: false
            MediaPlayer {
                id: player
                source: "file://" + wl.path
                loops: MediaPlayer.Infinite
                videoOutput: out
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.BufferedMedia || mediaStatus === MediaPlayer.LoadedMedia) vid.ready = true;
                    if (mediaStatus === MediaPlayer.InvalidMedia) vid.ready = true; // show the theme colour, not the old wall
                }
                Component.onCompleted: if (wl.playing) play()
            }
            VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
            Connections {
                target: wl
                function onPlayingChanged() { wl.playing ? player.play() : player.pause() }
            }
        }
    }

    Component {
        id: liveC
        Item {
            readonly property bool ready: still.status === Image.Ready
            // The preview still sits underneath, so a broken shader still shows something.
            Image {
                id: still
                anchors.fill: parent
                source: "file://" + wl.path
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; cache: false
                sourceSize: wl.decode
            }
            Item {
                anchors.fill: parent
                // Drawn at 60% resolution and scaled up: soft gradients don't
                // need more, and it keeps the GPU cool.
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: Qt.size(Math.max(1, width * 0.6), Math.max(1, height * 0.6))
                ShaderEffect {
                    id: fx
                    anchors.fill: parent
                    opacity: status === ShaderEffect.Error ? 0 : 1 // broken shader: show the still
                    property real time: 40.0
                    property size res: Qt.size(width, height)
                    fragmentShader: Qt.resolvedUrl("live/" + wl.path.split("/").pop().replace(/\.live\.png$/, "") + ".frag.qsb")
                }
            }
            // 30 fps is plenty for slow-moving wallpapers.
            Timer { interval: 33; repeat: true; running: wl.playing; onTriggered: fx.time += 0.033 }
        }
    }
}
