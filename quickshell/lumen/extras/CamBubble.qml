import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

// Your camera in a circle while the screen is recorded. The camera is only on while it's shown. Drag it, scroll to size it
Scope {
    id: root
    property bool asked: false       // shown without a recording, to put it in its place
    property bool away: false        // closed for this recording
    readonly property bool on: asked || Sys.recording && !away
    readonly property string film: Quickshell.env("LUMEN_TEST_CAMERA") ?? ""     // tests have no camera
    Connections { target: Sys; function onRecordingChanged() { root.away = false; if (!Sys.recording) root.asked = false } }
    Connections { target: Extras; function onAct(id, what) { if (id === "cambubble") { if (root.on) { root.asked = false; root.away = true } else root.asked = true } } }
    property real size: 220
    property point at: Qt.point(-1, -1)
    Kept { id: file; name: "cam-bubble"; onRead: j => { const v = JSON.parse(j); if (v?.size >= 100 && v.size <= 600) root.size = v.size; if (typeof v?.x === "number" && typeof v.y === "number") root.at = Qt.point(v.x, v.y) } }
    function save() { file.keep({ size: Math.round(size), x: at.x, y: at.y }) }
    LazyLoader {
        active: root.on
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-camera"
            mask: ma.pressed ? null : some
            Region { id: some; item: spot }
            Item {
                id: spot
                width: root.size; height: root.size
                // its place is kept as a part of the screen, so it fits another one too
                x: Math.max(0, Math.min(win.width - width, root.at.x < 0 ? win.width - width - 40 : root.at.x * win.width)); y: Math.max(0, Math.min(win.height - height, root.at.y < 0 ? win.height - height - 40 : root.at.y * win.height))
                ClippingRectangle {
                    anchors.fill: parent; radius: Extras.opt("cambubble", "shape") === "round" ? width / 2 : Theme.r(28); color: Theme.surface
                    VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop; transform: Scale { origin.x: out.width / 2; xScale: Extras.opt("cambubble", "mirror") ? -1 : 1 } }
                    Label { visible: !root.film && (cams.videoInputs.length === 0 || cam.error !== Camera.NoError); anchors.centerIn: parent; width: parent.width * 0.7; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; text: cams.videoInputs.length === 0 ? "No camera" : "Another app has the camera"; color: Theme.subtext }
                }
                Rectangle { anchors.fill: parent; radius: Extras.opt("cambubble", "shape") === "round" ? width / 2 : Theme.r(28); color: "transparent"; border.width: 3; border.color: Theme.accent }
                MouseArea {
                    id: ma
                    property point from
                    anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: e => from = Qt.point(e.x, e.y)
                    onPositionChanged: e => { const p = mapToItem(null, e.x, e.y); root.at = Qt.point(Math.max(0, p.x - from.x) / win.width, Math.max(0, p.y - from.y) / win.height) }
                    onReleased: root.save()
                    onClicked: e => { if (e.button === Qt.RightButton) { root.asked = false; root.away = true } }
                    onWheel: e => { root.size = Math.max(100, Math.min(600, root.size * (e.angleDelta.y > 0 ? 1.08 : 1 / 1.08))); root.save() }
                }
            }
            MediaDevices { id: cams }
            CaptureSession { videoOutput: root.film ? null : out; camera: Camera { id: cam; active: !root.film && cams.videoInputs.length > 0 } }
            MediaPlayer { source: root.film ? "file://" + root.film : ""; videoOutput: root.film ? out : null; loops: MediaPlayer.Infinite; onSourceChanged: if (root.film) play(); Component.onCompleted: if (root.film) play() }
        }
    }
}
