import QtQuick
import QtQuick.Layouts

// The top of a tool's window: its name, a few words, and what's put in it on the right
RowLayout {
    id: h
    property string title
    property string about
    property bool warn: false
    default property alias more: slot.data
    Layout.fillWidth: true; spacing: 12
    ColumnLayout {
        spacing: 1; Layout.fillWidth: true
        Label { text: h.title; font.pixelSize: Theme.px(18); font.weight: Font.Bold; Layout.fillWidth: true }
        Label { text: h.about; visible: text !== ""; color: h.warn ? Theme.yellow : Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
    }
    RowLayout { id: slot; Layout.fillWidth: false; spacing: 6 }
}
