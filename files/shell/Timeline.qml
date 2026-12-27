import QtQuick

// The last few months, a bar for each day. The day you're on stays lit on the map, and everything else goes dark.
Rectangle {
    id: t
    required property var map
    property bool open: false
    readonly property int count: map.bars.length || 120
    readonly property real most: Math.log(1 + Math.max(1, ...map.bars))
    function toggle() { open = !open; if (open) { map.ask({ q: "days" }); map.day(0) } else map.day(-1) }
    function date(ago) { const d = new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() - ago); return d }
    function named(ago) { return ago === 0 ? "Today" : ago === 1 ? "Yesterday" : Qt.formatDate(date(ago), ago < 7 ? "dddd" : "dddd d MMMM") }

    height: 132; radius: 26; visible: opacity > 0; opacity: open ? 1 : 0
    color: Look.alpha(Look.bg, 0.94); border.width: 1; border.color: Look.alpha(Look.text, 0.12)
    Behavior on opacity { NumberAnimation { duration: 160 } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: e => t.map.day(Math.max(0, Math.min(t.count - 1, t.map.ago + (e.angleDelta.y > 0 ? 1 : -1)))) }

    Row {
        id: head
        x: 22; y: 14; spacing: 12; height: 28
        Text { anchors.verticalCenter: parent.verticalCenter; text: t.named(Math.max(0, t.map.ago)); color: Look.text; font { family: Look.font; pixelSize: 17; weight: Font.DemiBold } }
        Text {
            readonly property int n: t.map.bars[t.map.ago] ?? 0
            anchors.verticalCenter: parent.verticalCenter; color: Look.subtext; font { family: Look.font; pixelSize: 13 }
            text: !t.map.bars.length ? "Reading the dates" : n === 0 ? "Nothing changed" : n.toLocaleString(Qt.locale("en_US"), "f", 0) + (n === 1 ? " file" : " files")
        }
    }
    // where most of it happened
    Row {
        anchors { right: parent.right; rightMargin: 16; verticalCenter: head.verticalCenter } spacing: 6
        Repeater {
            model: t.map.busy.slice(0, t.width > 860 ? 4 : 2)
            Rectangle {
                id: chip
                required property var modelData
                width: Math.min(170, label.implicitWidth + 24); height: 28; radius: 14; color: Look.alpha(Look.accent, over.hovered ? 0.32 : 0.16)
                Text { id: label; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } verticalAlignment: Text.AlignVCenter; elide: Text.ElideMiddle; text: chip.modelData.name; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.Medium } }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { t.map.goPath(chip.modelData.dir, chip.modelData.name); t.map.forceActiveFocus() } }
            }
        }
    }
    Item {
        id: plot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 20; rightMargin: 20; bottomMargin: 28 }
        height: 50
        readonly property real step: width / t.count
        Repeater {
            model: t.count
            Rectangle {
                required property int index
                readonly property int ago: t.count - 1 - index
                readonly property bool on: ago === t.map.ago
                readonly property int n: t.map.bars[ago] ?? 0
                x: index * plot.step + 1; width: Math.max(2, plot.step - 2); radius: width / 2
                height: Math.max(width, n > 0 ? plot.height * (0.16 + 0.84 * Math.log(1 + n) / t.most) : 0); y: plot.height - height
                color: on ? Look.accent : n > 0 ? Look.alpha(Look.text, 0.36) : Look.alpha(Look.text, 0.10)
            }
        }
        Repeater {
            model: t.count
            Text {
                required property int index
                readonly property int ago: t.count - 1 - index
                readonly property var d: t.date(ago)
                visible: d.getDate() === 1; x: index * plot.step; y: plot.height + 6
                text: visible ? Qt.formatDate(d, "MMMM") : ""; color: Look.subtext; font { family: Look.font; pixelSize: 11 }
            }
        }
        MouseArea {
            anchors { fill: parent; topMargin: -8; bottomMargin: -22 }
            cursorShape: Qt.PointingHandCursor
            function pick(x) { t.map.day(Math.max(0, Math.min(t.count - 1, t.count - 1 - Math.floor(x / plot.step)))) }
            onPressed: e => { t.map.forceActiveFocus(); pick(e.x) }
            onPositionChanged: e => pick(e.x)
        }
    }
}
