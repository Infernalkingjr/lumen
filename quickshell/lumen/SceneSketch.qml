import QtQuick
import Quickshell
import Quickshell.Widgets

// A scene as a small desktop: its wallpaper, its island in its colours, its widgets and the icons of its apps.
ClippingRectangle {
    id: sk
    property var scene
    readonly property var screen: scene.layout?.screen ?? [1920, 1080]
    readonly property real part: width / screen[0]
    readonly property var look: Object.assign({ place: "top", side: "center", attach: true, barSize: 36, corners: "round", ink: "theme" }, scene.prefs ?? {})
    readonly property color bg: look.ink === "black" ? "#000000" : scene.colours?.bg ?? Theme.bg
    readonly property color accent: scene.colours?.accent ?? Theme.accent
    readonly property color ink: scene.colours?.text ?? Theme.text
    readonly property bool named: (scene.wallpaper ?? "").startsWith(Lumen.wallDir + "/")
    implicitHeight: width * screen[1] / screen[0]
    radius: Theme.r(12)
    color: scene.colours?.surface ?? Theme.surface
    opacity: 1

    Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop; asynchronous: true
        sourceSize: Qt.size(480, 270)
        // a small copy, made again when there are new ones
        source: !sk.scene.wallpaper || !Scenes.has(sk.scene, "look") ? "" : sk.named ? Lumen.thumb(sk.scene.wallpaper) + (Lumen.thumbsVersion ? "#" + Lumen.thumbsVersion : "")
              : Lumen.wallKind(sk.scene.wallpaper) === "video" ? "" : "file://" + sk.scene.wallpaper
    }
    // its moving wallpaper, while the mouse is on it
    property bool playing: false
    Loader { anchors.fill: parent; active: sk.playing && Lumen.wallKind(sk.scene.wallpaper ?? "") === "live"; sourceComponent: WallLayer { path: sk.scene.wallpaper; decode: Qt.size(480, 270) } }
    // widgets
    Repeater {
        model: Scenes.has(sk.scene, "widgets") && sk.scene.widgetsOn ? Object.values(sk.scene.layout.widgets).filter(w => w.on && (w.x !== undefined || w.at)) : []
        Rectangle {
            required property var modelData
            readonly property var size: modelData.size ?? [320, 160]
            readonly property bool bare: modelData.look === "bare"
            x: (modelData.x ?? modelData.at[0]) * sk.part; y: (modelData.y ?? modelData.at[1]) * sk.part
            width: size[0] * sk.part; height: size[1] * sk.part
            radius: 4; color: bare ? "transparent" : Theme.alpha(sk.bg, 0.72)
            Rectangle { x: 5; y: 5; width: Math.min(parent.width - 10, 22); height: 3; radius: 1.5; color: parent.bare ? "#ffffff" : sk.accent; visible: parent.height > 14 }
            Rectangle { x: 5; y: 11; width: Math.max(0, parent.width - 14); height: 2; radius: 1; color: Theme.alpha(parent.bare ? "#ffffff" : sk.ink, 0.45); visible: parent.height > 20 }
        }
    }
    // the island
    Rectangle {
        readonly property bool low: sk.look.place === "bottom"
        readonly property real away: sk.look.attach ? 0 : 4
        width: Math.max(44, 260 * sk.part); height: Math.max(8, sk.look.barSize * sk.part * 1.15)
        x: sk.look.side === "left" ? 6 : sk.look.side === "right" ? parent.width - width - 6 : (parent.width - width) / 2
        y: low ? parent.height - height - away : away
        color: sk.bg
        readonly property real r: sk.look.corners === "square" ? 0 : height / 2.2
        topLeftRadius: sk.look.attach && !low ? 0 : r; topRightRadius: topLeftRadius
        bottomLeftRadius: sk.look.attach && low ? 0 : r; bottomRightRadius: bottomLeftRadius
        Row {
            anchors.centerIn: parent; spacing: 2.5
            Rectangle { width: 7; height: 3; radius: 1.5; color: sk.accent }
            Repeater { model: 3; Rectangle { width: 3; height: 3; radius: 1.5; color: Theme.alpha(sk.ink, 0.5) } }
        }
    }
    // the apps it opens
    Rectangle {
        visible: icons.count > 0
        anchors { bottom: parent.bottom; left: parent.left; margins: 7 }
        width: line.width + 10; height: 26; radius: Theme.r(13); color: Theme.alpha(sk.bg, 0.8)
        Row {
            id: line
            anchors.centerIn: parent; spacing: 4
            Repeater {
                id: icons
                model: Scenes.has(sk.scene, "apps") ? [...new Set(sk.scene.apps.map(a => a.app))].slice(0, 6) : []
                IconImage { required property string modelData; implicitSize: 18; source: Hidden.icon(modelData) }
            }
        }
    }
}
