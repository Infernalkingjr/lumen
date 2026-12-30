import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../TimeRules.js" as Rules

// Today's screen time on the wallpaper. The counting is Times.qml, this only shows it
ColumnLayout {
    id: w
    readonly property bool counts: Extras.on("screentime")
    readonly property string today: Rules.day(clock.date)
    readonly property var day: Times.all.days[today] ?? {}
    readonly property var apps: Rules.top(day).filter(a => a.seconds >= 60).slice(0, 4)
    SystemClock { id: clock; precision: SystemClock.Hours }
    spacing: 8
    RowLayout { Layout.fillWidth: true; WidgetTitle { icon: "hourglass_bottom"; text: "Screen time"; Layout.fillWidth: true } Label { visible: w.counts; text: Rules.long(Rules.total(w.day)); font.weight: Font.Bold; color: Theme.accent } }
    Repeater {
        model: w.apps.length
        RowLayout {
            id: row
            required property int index
            readonly property var a: w.apps[index] ?? { id: "", seconds: 0 }
            Layout.fillWidth: true; spacing: 10
            Image { source: Hidden.icon(row.a.id); sourceSize: Qt.size(44, 44); Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
            ColumnLayout {
                spacing: 4; Layout.fillWidth: true
                RowLayout { Label { text: Times.name(row.a.id); font.pixelSize: 12; font.weight: Font.Medium; Layout.fillWidth: true } Label { text: Rules.long(row.a.seconds); font.pixelSize: 11; color: Theme.subtext } }
                Rectangle { Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: Theme.alpha(Theme.text, 0.1); Rectangle { height: 4; radius: 2; width: parent.width * row.a.seconds / Math.max(1, w.apps[0]?.seconds ?? 1); color: Theme.accent } }
            }
        }
    }
    Label { visible: w.counts && !w.apps.length; text: "Counting. Come back in a minute"; color: Theme.subtext; font.pixelSize: 12 }
    Label { visible: !w.counts; Layout.fillWidth: true; wrapMode: Text.Wrap; text: "It has to count first: how long each app is in front. Only the app's name, only on this computer"; color: Theme.subtext; font.pixelSize: 12 }
    PillButton { visible: !w.counts; implicitHeight: 30; text: "Start counting"; primary: true; onClicked: Extras.setOn("screentime", true) }
}
