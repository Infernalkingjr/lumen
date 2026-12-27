import QtQuick
import Quickshell.Widgets

// One file. From far away a coloured block, then a small picture, then the thing itself.
// There can be hundreds, so each part only exists once it's big enough to see.
Item {
    id: f
    property var node: null
    property color hue: Look.accent
    property real age: 1
    property bool sel: false
    property bool dim: false
    property bool hot: false
    property bool fresh: false
    property string thumb: ""        // "" not there (yet)
    property string words: ""
    property int level: 0            // 0 a block, 1 an icon, 2 a name, 3 words, 4 the real picture
    readonly property string kind: node?.kind ?? "o"
    readonly property string path: node ? node.path : ""
    readonly property real round: Math.min(26, width * 0.054)
    readonly property bool shown: pic.status === Image.Ready && thumb !== ""
    readonly property bool whole: shown && kind !== "j" && kind !== "z"      // a picture that fills it
    opacity: dim ? 0.07 : 0.42 + 0.58 * age
    Behavior on opacity { NumberAnimation { duration: 160 } }

    Rectangle { anchors.fill: parent; visible: !f.whole; radius: f.round; antialiasing: true; color: Look.mix(Look.surface, f.hue, 0.16) }
    Loader {
        active: f.level > 0 && !f.shown && !(f.words && f.level > 2)
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: f.level > 1 ? -f.height * 0.09 : 0 }
        sourceComponent: Icon {
            size: 64; scale: Math.max(10, Math.min(90, f.width * 0.24)) / 64; color: Look.mix(Look.surface, f.hue, 0.75)
            name: ({ i: "image", v: "movie", a: "music_note", p: "picture_as_pdf", t: "description", j: "extension", z: "folder_zip", m: "deployed_code" })[f.kind] ?? "draft"
        }
    }
    Loader {   // the first lines, as they'd look on paper
        active: f.level > 2 && f.words !== ""
        anchors { fill: parent; margins: f.width * 0.045; bottomMargin: Math.max(18, f.height * 0.1) }
        sourceComponent: Item {
            clip: true
            Text {
                readonly property real type: {   // a short note is written bigger
                    const l = f.words.split("\n"); let w = 1; for (const x of l) w = Math.max(w, x.length);
                    return Math.max(0.0165, Math.min(0.036, 0.5 / (l.length * 1.25), 0.88 / (w * 0.6)));
                }
                text: f.words; textFormat: Text.PlainText; color: Look.alpha(Look.text, 0.8); lineHeight: 1.25
                font { family: Look.mono; pixelSize: 16 }
                scale: Math.min(20, f.width * type) / 16; transformOrigin: Item.TopLeft
            }
        }
    }
    Image { id: pic; anchors.fill: parent; visible: hero.item?.ready !== true; source: f.thumb ? "file://" + f.thumb : ""; asynchronous: true; mipmap: true; smooth: true }
    // near enough: the picture itself, not the small copy
    Loader {
        id: hero
        anchors.fill: parent
        active: f.level > 3 && f.kind === "i" && f.path !== ""
        sourceComponent: ClippingRectangle {
            readonly property bool ready: full.status === Image.Ready
            radius: f.round; color: Look.mix(Look.surface, f.hue, 0.06); visible: ready
            Image { id: full; anchors.fill: parent; asynchronous: true; mipmap: true; fillMode: Image.PreserveAspectFit; autoTransform: true
                    source: "file://" + f.path.split("/").map(encodeURIComponent).join("/"); sourceSize: Qt.size(1920, 1920) }
        }
    }
    Loader {
        active: f.level > 1 && !(f.level > 3 && f.kind !== "o")
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: f.width * 0.025 }
        sourceComponent: Rectangle {
            height: Math.min(26, label.height + 5); radius: Math.min(9, f.width * 0.04); color: f.whole ? Look.alpha(Look.bg, 0.72) : "transparent"
            Label { id: label; anchors.centerIn: parent; room: parent.width - 10; size: Math.max(8, Math.min(13, f.width * 0.075)); text: f.node?.name ?? ""; elide: Text.ElideMiddle; color: Look.text; font.weight: Font.Medium }
        }
    }
    Loader { active: f.fresh || f.hot; anchors { fill: parent; margins: -4 } sourceComponent: Ring { round: f.round + 4 } }
    Loader { active: f.sel && !f.fresh && !f.hot; anchors { fill: parent; margins: -3 } sourceComponent: Rectangle { radius: f.round + 3; color: "transparent"; border.width: 2.5; border.color: Look.accent; antialiasing: true } }
}
