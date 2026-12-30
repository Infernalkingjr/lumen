import QtQuick
import QtQuick.Layouts

ColumnLayout {
    // homework and tests for today and tomorrow, while that extra is on
    readonly property var due: Extras.on("homework") ? School.soon.map(w => ({ title: (w.subject ? w.subject + ": " : "") + w.text, isToday: w.day <= School.today, words: (w.day < School.today ? "Late" : w.day === School.today ? "Today" : "Tomorrow") + (w.test ? ", test" : ", homework") })) : []
    readonly property var shown: due.length ? due.concat(Events.shown).slice(0, 6) : Events.shown
    spacing: 8
    WidgetTitle { icon: "calendar_month"; text: "Coming up"; Layout.fillWidth: true }
    Label { visible: shown.length === 0; text: Events.empty; color: Theme.subtext; font.pixelSize: 12 }
    Repeater {
        model: shown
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
                Label { text: ev.modelData.words ?? Events.when(ev.modelData); color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
            }
        }
    }
}
