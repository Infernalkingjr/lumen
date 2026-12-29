import QtQuick

// Text where only what changes moves: the old letter goes up, the new one comes from below.
Row {
    id: root
    property string text
    property real size: 100
    property color color: Look.text
    TextMetrics { id: wide; font.family: Look.big; font.pixelSize: root.size; font.weight: Font.Bold; text: "0" }
    TextMetrics { id: thin; font: wide.font; text: ":" }
    Repeater {
        model: root.text.length
        Item {
            id: cell
            required property int index
            readonly property string want: root.text[index] ?? ""
            readonly property bool colon: want === ":"
            property string was: ""
            property string now: ""
            width: Math.ceil(colon ? thin.advanceWidth : wide.advanceWidth); height: root.size * 1.16; clip: roll.running
            onWantChanged: { was = now; now = want; if (was && was !== now) roll.restart() }
            Component.onCompleted: now = want
            NumberAnimation { id: roll; target: cell; property: "at"; from: 0; to: 1; duration: Look.ms(520); easing.type: Easing.OutBack; easing.overshoot: 0.8 }
            property real at: 1
            component One: Text { width: cell.width; height: cell.height; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font: wide.font; color: root.color; textFormat: Text.PlainText; renderType: Text.CurveRendering }
            One { text: cell.was; visible: roll.running; y: -cell.at * cell.height; opacity: 1 - cell.at }
            One { text: cell.now; opacity: Math.min(1, cell.at * 1.4); y: (1 - cell.at) * cell.height + (cell.colon ? -root.size * 0.05 : 0) }
        }
    }
}
