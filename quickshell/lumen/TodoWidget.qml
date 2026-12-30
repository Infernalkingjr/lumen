import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: w
    spacing: 6
    signal typing(bool on)

    RowLayout {
        Layout.fillWidth: true
        WidgetTitle { icon: "checklist"; text: "To-do"; Layout.fillWidth: true }
        Label {
            visible: Todo.done > 0
            text: "Clear done"; font.pixelSize: 11; color: Theme.accent
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Todo.clearDone() }
        }
    }
    readonly property var few: Todo.rows.slice(0, 8)
    readonly property bool smooth: Motion.on && new Set(few.map(r => r.text)).size === few.length
    GlideAll { row: w; down: true }
    ScriptModel { id: same; objectProp: "text"; values: w.smooth ? w.few : [] }
    Repeater {
        model: w.smooth ? same : w.few
        RowLayout {
            id: row
            required property var modelData
            required property int index
            Layout.fillWidth: true
            spacing: 8
            Icon { name: row.modelData.done ? "check_circle" : "radio_button_unchecked"; filled: row.modelData.done; size: 18
                   color: row.modelData.done ? Theme.accent : Theme.muted; TodoTap { row: row.modelData } }
            Label { text: row.modelData.text; Layout.fillWidth: true; font.strikeout: row.modelData.done
                    color: row.modelData.done ? Theme.muted : Theme.text; TodoTap { row: row.modelData; title: true } }
            Label { visible: text !== ""; text: row.modelData.when; font.pixelSize: 11; color: row.modelData.late ? Theme.red : Theme.subtext }
        }
    }
    Label { visible: Todo.rows.length > 8; text: "and " + (Todo.rows.length - 8) + " more"; color: Theme.subtext; font.pixelSize: 11 }
    AddBox { Layout.fillWidth: true; Layout.topMargin: 2; onAdd: text => Todo.add(text); onTyping: on => w.typing(on) }
}
