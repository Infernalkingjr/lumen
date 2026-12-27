import QtQuick
import QtQuick.Layouts

ColumnLayout {
    spacing: 8
    WidgetTitle { icon: "calendar_month"; text: "Coming up"; Layout.fillWidth: true }
    Label { visible: Events.shown.length === 0; text: Events.empty; color: Theme.subtext; font.pixelSize: 12 }
    Repeater {
        model: Events.shown
        RowLayout {
            id: ev
            required property var modelData
            Layout.fillWidth: true
            spacing: 10
            Rectangle { implicitWidth: 3; implicitHeight: 30; radius: 2; color: ev.modelData.isToday ? Theme.accent : Theme.overlay }
            ColumnLayout {
                spacing: 1
                Layout.fillWidth: true
                Label { text: ev.modelData.title; font.weight: Font.Medium; Layout.fillWidth: true }
                Label { text: Events.when(ev.modelData); color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
            }
        }
    }
}
