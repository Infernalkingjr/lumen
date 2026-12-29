import QtQuick

// An extra: a number whose digits roll over when they change. Nothing moves in between.
Row {
    id: r
    property string text
    property alias font: like.font
    property color color: Theme.text
    readonly property var parts: Array.from(text)
    Label { id: like; visible: false }
    TextMetrics { id: digit; font: like.font; text: "0" }
    Repeater {
        model: r.parts.length
        Item {
            id: cell
            required property int index
            readonly property string now: r.parts[index] ?? ""
            property string was
            property string is
            readonly property bool num: /\d/.test(is)
            width: num ? Math.ceil(digit.advanceWidth) : one.implicitWidth; height: one.implicitHeight; clip: roll.running
            Component.onCompleted: is = now
            onNowChanged: {
                if (is === "" || is === now) { is = now; return }
                was = is; is = now;
                if (Theme.ms(1) > 0 && /\d/.test(was) && num) roll.restart(); else { roll.stop(); one.y = 0 }
            }
            Label { id: one; width: cell.width; horizontalAlignment: Text.AlignHCenter; text: cell.is; font: like.font; color: r.color; elide: Text.ElideNone }
            Label { visible: roll.running; y: one.y - height; width: cell.width; horizontalAlignment: Text.AlignHCenter; text: cell.was; font: like.font; color: r.color; elide: Text.ElideNone }
            NumberAnimation { id: roll; target: one; property: "y"; from: one.implicitHeight; to: 0; duration: Theme.ms(320); easing.type: Easing.OutCubic }
        }
    }
}
