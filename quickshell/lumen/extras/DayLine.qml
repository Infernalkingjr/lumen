import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../TimeRules.js" as Rules

// A dot for how the day was, and one line about it. In ~/.config/lumen/days.json, only for your own eyes
ExtraWindow {
    id: win
    extra: "dayline"; title: "A line a day"; implicitWidth: 560; implicitHeight: 560
    property var days: ({})
    property bool loaded: false
    readonly property string today: Rules.day(new Date())
    property string day: today
    readonly property var moods: ["Bad", "Meh", "Okay", "Good", "Great"]
    function tone(m) { return m ? [Theme.red, Theme.mix(Theme.red, Theme.yellow, 0.6), Theme.yellow, Theme.mix(Theme.yellow, Theme.green, 0.6), Theme.green][m - 1] : Theme.alpha(Theme.text, 0.09) }
    function put(change) { if (!loaded) return; const e = Object.assign({}, days[day], change), d = Object.assign({}, days); d[day] = e; days = Rules.cleanDays(d); save.restart() }
    function name(d) { return d === today ? "Today" : Qt.formatDate(Rules.date(d), "dddd d MMMM") }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/days.json"; printErrors: false; blockLoading: true
        onLoaded: { if (win.loaded) return; try { win.days = Rules.cleanDays(JSON.parse(text())) } catch (e) { console.warn("lumen: bad days.json", e) } win.loaded = true }
        onLoadFailed: win.loaded = true
        onSaved: Quickshell.execDetached(["chmod", "600", path])
    }
    Timer { id: save; interval: 500; onTriggered: file.setText(JSON.stringify(win.days, null, 1) + "\n") }
    Component.onDestruction: if (save.running) { file.setText(JSON.stringify(days, null, 1) + "\n"); file.waitForJob() }
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        RowLayout {
            Layout.fillWidth: true
            Label { text: win.name(win.day); font.family: Theme.big; font.pixelSize: Theme.px(24); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { visible: win.day !== win.today; text: "Today"; onClicked: win.day = win.today }
        }
        RowLayout {
            spacing: 6
            Repeater {
                model: win.moods
                Rectangle {
                    id: m
                    required property string modelData
                    required property int index
                    readonly property bool on: (win.days[win.day]?.mood ?? 0) === index + 1
                    implicitWidth: 98; implicitHeight: 42; radius: Theme.r(21); color: on ? Theme.alpha(win.tone(index + 1), 0.26) : Theme.alpha(Theme.text, over.containsMouse ? 0.1 : 0.05)
                    RowLayout { anchors.centerIn: parent; spacing: 8; Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: win.tone(m.index + 1) } Label { text: m.modelData; font.weight: m.on ? Font.Bold : Font.Medium } }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.put({ mood: m.on ? 0 : m.index + 1 }) }
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 46; radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.07)
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 300; focus: true
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                readonly property string day: win.day
                onDayChanged: text = win.days[win.day]?.line ?? ""
                Component.onCompleted: text = win.days[win.day]?.line ?? ""
                onTextEdited: win.put({ line: text })
                onAccepted: Extras.shut("dayline")
                Label { visible: !field.text; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "One line about it"; color: Theme.muted; font.pixelSize: Theme.px(14) }
            }
        }
        // the last half year, a week in every column
        Grid {
            id: grid
            readonly property int weeks: 26
            readonly property int late: (new Date().getDay() + 6) % 7      // Monday first
            Layout.alignment: Qt.AlignHCenter; rows: 7; flow: Grid.TopToBottom; spacing: 5
            Repeater {
                model: grid.weeks * 7
                Rectangle {
                    required property int index
                    readonly property int ago: (grid.weeks - 1) * 7 + grid.late - index
                    readonly property string d: ago >= 0 ? Rules.day(Rules.back(new Date(), ago)) : ""
                    width: 15; height: 15; radius: Theme.r(7.5); color: win.tone(win.days[d]?.mood ?? 0); opacity: ago < 0 ? 0 : 1
                    border.width: d === win.day || win.days[d]?.line && !win.days[d]?.mood ? 2 : 0; border.color: d === win.day ? Theme.text : Theme.subtext
                    MouseArea { anchors.fill: parent; anchors.margins: -2; enabled: parent.ago >= 0; cursorShape: Qt.PointingHandCursor; onClicked: win.day = parent.d }
                }
            }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: Object.keys(win.days).filter(d => win.days[d].line && d !== win.day).sort().reverse().slice(0, 200)
            delegate: Item {
                id: old
                required property string modelData
                width: ListView.view.width; height: words.implicitHeight + 12
                Rectangle { y: 10; width: 8; height: 8; radius: 4; color: win.tone(win.days[old.modelData]?.mood ?? 0) }
                Label { x: 18; y: 5; width: 86; text: Qt.formatDate(Rules.date(old.modelData), "ddd d MMM"); color: Theme.subtext; font.pixelSize: Theme.px(12) }
                Label { id: words; x: 108; y: 4; width: parent.width - 108; wrapMode: Text.Wrap; text: win.days[old.modelData]?.line ?? "" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.day = old.modelData }
            }
        }
    }
}
