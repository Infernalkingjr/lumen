import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules
import "IslandRules.js" as Clock

// What goes into the bag for tomorrow's classes, in the evening. Its list is in ~/.config/lumen/bag.json
Scope {
    id: root
    property var needs: ({})         // subject → "calculator, book"
    property string always: ""
    property var ticked: ({ day: "", list: [] })
    property string told: ""
    readonly property string today: Rules.key(clock.date)
    // before noon it's still about today
    readonly property string day: clock.date.getHours() < 12 ? today : Rules.plus(today, 1)
    readonly property int weekday: Rules.date(day).getDay() || 7
    readonly property var classes: [...new Set(Classes.list.filter(c => c.day === weekday).map(c => c.name))]
    readonly property bool school: Classes.list.length ? classes.length > 0 : weekday < 6
    readonly property var list: Rules.pack(needs, classes, always)
    readonly property var due: School.open.filter(w => w.day === day)
    readonly property var done: ticked.day === day ? ticked.list : []
    function keep() { kept.keep({ needs: needs, always: always, ticked: ticked, told: told }) }
    function tick(n) { ticked = { day: day, list: done.includes(n) ? done.filter(x => x !== n) : [...done, n] }; keep() }
    function look() {
        const at = Clock.minute(Extras.opt("packbag", "at")), now = clock.date.getHours() * 60 + clock.date.getMinutes(); if (at < 0 || now < at || now < 720 || told === today || !kept.ready || Sys.locked) return;
        told = today; keep(); if (!school || !list.length && !due.length) return;
        School.tell({ key: "bag", app: "Your bag", icon: "backpack", title: "Pack your bag for tomorrow", text: [...list.map(x => x.name), ...due.map(w => (w.test ? "test: " : "") + (w.subject ? w.subject + ", " : "") + w.text)].slice(0, 6).join(", "), button: "The list", run: () => Extras.open("packbag") });
    }
    Own { id: kept; name: "bag"; onRead: t => { const j = JSON.parse(t); root.needs = Rules.clean(j.needs, v => typeof v === "string" && v.length <= 300); root.always = Rules.line(j.always, 300); root.told = Rules.line(j.told, 10); if (Array.isArray(j.ticked?.list)) root.ticked = { day: Rules.line(j.ticked.day, 10), list: j.ticked.list.filter(x => typeof x === "string").slice(0, 60) } } }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: root.look() }
    Connections { target: Extras; function onAct(id) { if (id === "packbag") Extras.open("packbag") } }
    LazyLoader {
        active: Extras.windows.includes("packbag")
        ExtraWindow {
            id: win
            extra: "packbag"; title: "Your bag"; implicitWidth: 460; implicitHeight: 560
            property bool edit: !root.list.length && !root.due.length
            readonly property var subjects: [...new Set([...Classes.list.map(c => c.name), ...Object.keys(root.needs)])].slice(0, 30)
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead {
                    title: win.edit ? "What each class needs" : "Your bag for " + Qt.formatDate(Rules.date(root.day), "dddd"); about: win.edit ? "With commas in between" : root.classes.length ? root.classes.join(", ") : root.school ? "" : "No classes"
                    PillButton { implicitHeight: 30; icon: win.edit ? "check" : "edit"; text: win.edit ? "Done" : "Change"; primary: win.edit; onClicked: win.edit = !win.edit }
                }
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: win.edit ? form.implicitHeight : things.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: things
                        visible: !win.edit; width: parent.width; spacing: 5
                        Repeater {
                            model: root.list
                            Rectangle {
                                id: it
                                required property var modelData
                                readonly property bool on: root.done.includes(modelData.name)
                                Layout.fillWidth: true; implicitHeight: 44; radius: Theme.r(14); color: Theme.alpha(Theme.text, tm.containsMouse ? 0.08 : 0.045)
                                Icon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: it.on ? "check_circle" : "radio_button_unchecked"; filled: it.on; color: it.on ? Theme.accent : Theme.muted }
                                Label { x: 44; anchors.verticalCenter: parent.verticalCenter; text: Rules.cap(it.modelData.name); font.pixelSize: Theme.px(14); font.strikeout: it.on; color: it.on ? Theme.muted : Theme.text }
                                Label { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: it.modelData.why.join(", "); color: Theme.muted; font.pixelSize: Theme.px(11) }
                                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.tick(it.modelData.name) }
                            }
                        }
                        Label { visible: root.due.length > 0; text: "Due that day"; color: Theme.subtext; font.weight: Font.DemiBold; font.pixelSize: Theme.px(12); Layout.topMargin: 8; Layout.leftMargin: 4 }
                        Repeater { model: root.due; Label { required property var modelData; Layout.leftMargin: 4; Layout.fillWidth: true; wrapMode: Text.Wrap; text: (modelData.test ? "Test: " : "") + (modelData.subject ? modelData.subject + ", " : "") + modelData.text } }
                        Label { visible: !root.list.length && !root.due.length; text: "Nothing to pack"; color: Theme.muted }
                    }
                    ColumnLayout {
                        id: form
                        visible: win.edit; width: parent.width; spacing: 8
                        RowLayout { Label { text: "Always"; Layout.preferredWidth: 130; font.weight: Font.DemiBold } Entry { Layout.fillWidth: true; most: 300; text: root.always; hint: "Laptop, charger, water"; onTyped: t => { root.always = t; root.keep() } } }
                        Repeater { model: win.subjects; RowLayout { id: s; required property string modelData; Label { text: s.modelData; Layout.preferredWidth: 130 } Entry { Layout.fillWidth: true; most: 300; Component.onCompleted: text = root.needs[s.modelData] ?? ""; hint: "Calculator, blue folder"; onTyped: t => { root.needs = Object.assign({}, root.needs, { [s.modelData]: t }); root.keep() } } } }
                        Label { visible: !Classes.list.length; Layout.fillWidth: true; wrapMode: Text.Wrap; text: "Type your classes into the timetable, and each gets a line here"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                        PillButton { visible: !Classes.list.length; text: "Timetable"; onClicked: { Extras.setOn("timetable", true); Extras.open("timetable") } }
                    }
                }
            }
        }
    }
}
