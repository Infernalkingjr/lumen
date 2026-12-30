import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules

// The week in focus time, and a number for it. A card at the end of the week, and the window whenever you want
Scope {
    id: root
    readonly property int goal: Extras.opt("focusweek", "goal") * 60
    property string told: ""
    readonly property string monday: Rules.weekOf(FocusLog.today)
    Own { id: kept; name: "focus-week"; onRead: t => { const j = JSON.parse(t); if (typeof j === "string") root.told = j } }
    SystemClock {
        precision: SystemClock.Minutes
        onDateChanged: {
            if (date.getDay() !== 0 || date.getHours() < 18 || root.told === root.monday || !kept.ready || Sys.locked) return;
            root.told = root.monday; kept.keep(root.told); const s = Rules.score(FocusLog.days, root.monday, root.goal);
            if (s.score !== null) School.tell({ key: "week", app: "Focus", icon: "timer", title: "Your week: " + s.score + " of 100", text: Rules.long(s.min) + " of focus, " + s.done + (s.done === 1 ? " timer" : " timers") + " finished", button: "Look", run: () => Extras.open("focusweek") });
        }
    }
    LazyLoader {
        active: Extras.windows.includes("focusweek")
        ExtraWindow {
            id: win
            extra: "focusweek"; title: "Focus week"; implicitWidth: 520; implicitHeight: 480
            property int back: 0
            readonly property string from: Rules.plus(root.monday, -7 * back)
            readonly property var s: Rules.score(FocusLog.days, from, root.goal)
            readonly property real most: Math.max(60, ...s.each)
            ColumnLayout {
                anchors.fill: parent; spacing: 14
                RowLayout {
                    Label { Layout.fillWidth: true; font.pixelSize: Theme.px(17); font.weight: Font.Bold; text: win.back === 0 ? "This week" : win.back === 1 ? "Last week" : Qt.formatDate(Rules.date(win.from), "d MMMM") + " to " + Qt.formatDate(Rules.date(Rules.plus(win.from, 6)), "d MMMM") }
                    IconButton { icon: "chevron_left"; enabled: win.back < 50; onClicked: win.back++ } IconButton { icon: "chevron_right"; enabled: win.back > 0; opacity: enabled ? 1 : 0.3; onClicked: win.back-- }
                }
                RowLayout {
                    spacing: 20
                    Item { implicitWidth: 112; implicitHeight: 112; Ring { anchors.fill: parent; size: 112; line: 9; value: (win.s.score ?? 0) / 100 } Label { anchors.centerIn: parent; text: win.s.score ?? "–"; font.family: Theme.big; font.pixelSize: Theme.px(38); font.weight: Font.Bold } }
                    ColumnLayout {
                        spacing: 4; Layout.fillWidth: true
                        Label { text: win.s.min >= 1 ? Rules.long(win.s.min) : "No focus time yet"; font.pixelSize: Theme.px(22); font.weight: Font.Bold }
                        Label { text: "of the " + Rules.long(root.goal) + " you aim for"; color: Theme.subtext }
                        Label { visible: win.s.done + win.s.stopped > 0; text: win.s.done + " of " + (win.s.done + win.s.stopped) + (win.s.done + win.s.stopped === 1 ? " timer" : " timers") + " finished"; color: Theme.subtext }
                    }
                }
                Item {
                    id: chart
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Repeater {
                        model: 7
                        Item {
                            id: col
                            required property int index
                            readonly property real m: win.s.each[index]
                            readonly property bool now: win.back === 0 && Rules.plus(win.from, index) === FocusLog.today
                            x: index * width; width: chart.width / 7; height: chart.height
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 34; height: Math.max(3, (chart.height - 48) * col.m / win.most); y: chart.height - 26 - height; radius: Theme.r(8); color: col.now ? Theme.accent : Theme.alpha(Theme.accent, 0.42) }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; y: chart.height - 46 - Math.max(3, (chart.height - 48) * col.m / win.most); visible: col.m >= 1; text: col.m < 60 ? Math.round(col.m) + " m" : Rules.one(col.m / 60) + " h"; font.pixelSize: Theme.px(11); color: Theme.subtext }
                            Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: Qt.formatDate(Rules.date(Rules.plus(win.from, col.index)), "ddd"); font.pixelSize: Theme.px(11); font.weight: col.now ? Font.Bold : Font.Medium; color: col.now ? Theme.text : Theme.subtext }
                        }
                    }
                }
                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: "70 points for the time you aimed for, 30 for finishing timers you start. Only on this computer."; color: Theme.muted; font.pixelSize: Theme.px(11) }
            }
        }
    }
}
