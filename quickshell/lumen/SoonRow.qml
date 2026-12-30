import QtQuick
import QtQuick.Layouts

// Extra: the next hour, when the island is pointed at. The mouse on a mark says what it is; without one it's the first
Item {
    id: r
    readonly property bool any: Soon.list.length > 0
    property int at: -1
    readonly property var m: Soon.list[at] ?? Soon.list[0] ?? null
    implicitHeight: 58
    Icon { id: ic; x: 10; y: 6; name: r.m?.icon ?? ""; size: 17; filled: true; color: r.m ? Soon.tint(r.m) : Theme.accent }
    Label { x: 34; y: 5; width: parent.width - 44 - when.implicitWidth - 8; text: r.m?.title ?? ""; font.weight: Font.DemiBold }
    Label { id: when; anchors { right: parent.right; rightMargin: 10 } y: 5; text: r.m ? (r.m.min < 1 ? "now" : "in " + r.m.min + " min") : ""; color: Theme.subtext; font.features: { "tnum": 1 } }
    Item {
        id: line
        x: 12; y: 32; width: parent.width - 24; height: 20
        Rectangle { y: 6; width: parent.width; height: 2; radius: 1; color: Theme.alpha(Theme.text, 0.14) }
        Repeater { model: 5; Rectangle { required property int index; x: line.width * index / 4 - 1; y: 4; width: 2; height: 6; radius: 1; color: Theme.alpha(Theme.text, 0.22) } }
        Repeater { model: Soon.list; Rectangle { id: k; required property var modelData; required property int index; readonly property bool lit: r.m === modelData; x: line.width * modelData.min / 60 - width / 2; y: 7 - height / 2; width: lit ? 8 : 6; height: lit ? 16 : 12; radius: width / 2; color: Soon.tint(modelData) } }
        HoverHandler { onPointChanged: { let b = -1, d = 22; Soon.list.forEach((m, i) => { const x = Math.abs(point.position.x - line.width * m.min / 60); if (x < d) { d = x; b = i } }); r.at = b } onHoveredChanged: if (!hovered) r.at = -1 }
    }
}
