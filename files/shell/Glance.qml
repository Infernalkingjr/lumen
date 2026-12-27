import QtQuick
import Quickshell.Widgets

// Space: one file, large. The arrows go to the next.
Rectangle {
    id: g
    required property var flow
    readonly property bool on: flow.looking && d !== null
    readonly property var d: flow.room ? (flow.room.rev, flow.room.info[flow.cursor] ?? null) : null
    readonly property string path: d ? flow.pathOf(d.name) : ""
    readonly property var weight: flow.weights[path] ?? null
    property string words: ""
    property string thumb: ""
    visible: opacity > 0; opacity: on ? 1 : 0; scale: on ? 1 : 0.94; radius: 30; color: Look.mix(Look.bg, Look.surface, 0.5)
    Behavior on opacity { NumberAnimation { duration: 130 } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    onPathChanged: load()
    onOnChanged: load()
    function load() {
        words = ""; thumb = ""; if (!on) return;
        if (d.kind === "t") { words = flow.texts[path] ?? ""; if (!words) flow.send({ q: "text", path: path }) }
        else if (d.kind === "d") flow.send({ q: "weigh", dir: path });
        else { thumb = flow.thumbs[path] ?? ""; if ("vpajz".indexOf(d.kind) >= 0) flow.ask(path, d.kind, d.mt) }
    }
    Connections { target: g.flow; function onGotText(p) { if (p === g.path) g.words = g.flow.texts[p] } function onGotThumb(p) { if (p === g.path) g.thumb = g.flow.thumbs[p] } }
    MouseArea { anchors.fill: parent; enabled: g.on; hoverEnabled: true; onClicked: g.flow.looking = false; onWheel: e => { g.flow.step(e.angleDelta.y > 0 ? -1 : 1, false) } }

    Item {
        id: stage
        anchors { fill: parent; margins: 26; bottomMargin: 84 }
        Image {
            id: full
            visible: g.d?.kind === "i"; anchors.fill: parent; fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true; autoTransform: true; cache: false
            source: g.on && visible ? g.flow.uri(g.path) : ""; sourceSize: Qt.size(2560, 2560)
        }
        Image { visible: source != "" && g.d?.kind !== "i"; anchors.fill: parent; fillMode: Image.PreserveAspectFit; source: g.thumb && g.d?.kind !== "i" ? "file://" + g.thumb : ""; asynchronous: true; mipmap: true }
        Loader { active: g.on && g.d?.kind === "v"; anchors.fill: parent; sourceComponent: Item { Clip { anchors.centerIn: parent; path: g.path; width: Math.min(parent.width, parent.height * 16 / 9); height: width * 9 / 16 } } }
        Flickable {
            visible: g.words !== ""; anchors.fill: parent; clip: true; contentHeight: page.implicitHeight; contentWidth: width
            Text { id: page; width: parent.width; text: g.words; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: Look.text; lineHeight: 1.3; font { family: Look.mono; pixelSize: 14 } }
        }
        Icon { visible: g.d !== null && (g.d.kind === "d" || (g.words === "" && g.thumb === "" && "iv".indexOf(g.d.kind) < 0)); anchors.centerIn: parent; name: g.flow.icon(g.d?.kind); filled: true; size: 170; color: Look.mix(Look.surface, g.flow.hue(g.path), 0.7) }
        Text { visible: full.visible && full.status === Image.Error; anchors.centerIn: parent; text: "This picture can't be opened"; color: Look.muted; font { family: Look.font; pixelSize: 17 } }
    }
    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 26; bottomMargin: 20 }
        spacing: 3
        Text { width: parent.width; elide: Text.ElideMiddle; horizontalAlignment: Text.AlignHCenter; text: g.d?.name ?? ""; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 17; weight: Font.DemiBold } }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Look.subtext; font { family: Look.font; pixelSize: 13 }
               text: !g.d ? "" : (g.d.kind === "d" ? (g.weight ? (g.weight.more ? "More than " : "") + g.flow.size(g.weight.size) + "   " + g.flow.things(g.weight.n) : "Counting") : g.flow.size(g.d.size)) + (full.visible && full.status === Image.Ready ? "   " + full.implicitWidth + " × " + full.implicitHeight : "") + "   " + g.flow.when(g.d.mt) }
    }
}
