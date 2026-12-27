import QtQuick

// Text that's laid out once and then only scaled, so zooming doesn't have to set it again on every frame.
Item {
    id: l
    property alias text: t.text
    property alias color: t.color
    property alias elide: t.elide
    property alias font: t.font
    property alias style: t.style
    property alias styleColor: t.styleColor
    property real size: 13           // how big it looks
    property real room: 1e6          // how wide it may look
    readonly property real k: size / 24
    // in steps, so a small change in room doesn't mean new dots at the end
    readonly property real cut: Math.floor(room / k / 12) * 12
    width: t.width * k; height: t.height * k
    Text { id: t; font { family: Look.font; pixelSize: 24 } textFormat: Text.PlainText; width: Math.min(implicitWidth, Math.max(12, l.cut)); elide: Text.ElideRight; scale: l.k; transformOrigin: Item.TopLeft }
}
