import QtQuick
import QtQuick.Layouts
import ".."

// One thing on the morning and the evening page: a sign, a name, and lines
Rectangle {
    id: p
    property string icon
    property string name
    property var lines: []           // [{ text, more }]
    property color tint: Theme.accent
    property string empty: ""
    default property alias more: extra.data
    visible: lines.length > 0 || empty !== ""
    Layout.fillWidth: true; implicitHeight: col.implicitHeight + 28; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 } spacing: 5
        RowLayout { spacing: 8; Icon { name: p.icon; size: 18; filled: true; color: p.tint } Label { text: p.name; color: Theme.subtext; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.fillWidth: true } }
        Repeater { model: p.lines; RowLayout { id: l; required property var modelData; spacing: 10; Label { text: l.modelData.text; Layout.fillWidth: true; font.pixelSize: Theme.px(14); font.weight: Font.Medium } Label { visible: !!l.modelData.more; text: l.modelData.more ?? ""; color: l.modelData.bad ? Theme.yellow : Theme.subtext; font.pixelSize: Theme.px(12) } } }
        Label { visible: !p.lines.length && p.empty !== ""; text: p.empty; color: Theme.muted }
        RowLayout { id: extra; visible: children.length > 0; spacing: 6 }
    }
}
