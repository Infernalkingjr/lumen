import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules

// Letters to yourself. Each stays shut until its day, then a card says so. In ~/.config/lumen/capsules.json: shut, not locked
Scope {
    id: root
    property var list: []            // [{ text, made, day, told }]
    readonly property string today: School.today
    readonly property var here: list.filter(c => c.day <= today)
    onTodayChanged: look()
    onListChanged: Qt.callLater(look)
    function put(l) { list = l; kept.keep(l) }
    function look() {
        const n = here.filter(c => !c.told); if (!n.length || Sys.locked) return;
        put(list.map(c => c.day <= today ? Object.assign({}, c, { told: true }) : c));
        School.tell({ key: "capsule", app: "Time capsule", icon: "mail", title: "A letter from you", text: "You wrote it on " + Qt.formatDate(Rules.date(n[0].made), "d MMMM yyyy"), button: "Open it", run: () => Extras.open("capsule") });
    }
    Connections { target: Sys; function onLockedChanged() { if (!Sys.locked) root.look() } }
    Own { id: kept; name: "capsules"; onRead: t => { const j = JSON.parse(t); if (Array.isArray(j)) root.list = j.filter(c => typeof c?.text === "string" && Rules.real(c.day) && Rules.real(c.made)).map(c => ({ text: c.text.slice(0, 20000), made: c.made, day: c.day, told: c.told === true })) } }
    LazyLoader {
        active: Extras.windows.includes("capsule")
        ExtraWindow {
            id: win
            extra: "capsule"; title: "Time capsule"; implicitWidth: 520; implicitHeight: 560
            property int at: root.here.length ? root.list.indexOf(root.here[root.here.length - 1]) : -1      // the one that's read
            readonly property var c: root.list[at] ?? null
            readonly property string next: Rules.plus(root.today, 365)
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead { title: win.c ? "From " + Qt.formatDate(Rules.date(win.c.made), "d MMMM yyyy") : "Time capsule"; about: win.c ? "" : "Write to yourself. You can't read it again before its day"; PillButton { visible: win.c !== null; implicitHeight: 30; icon: "edit"; text: "Write one"; onClicked: win.at = -1 } }
                Flickable { visible: win.c !== null; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: letter.implicitHeight; boundsBehavior: Flickable.StopAtBounds; Label { id: letter; width: parent.width; text: win.c?.text ?? ""; textFormat: Text.PlainText; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.3; font.pixelSize: Theme.px(16) } }
                Area { id: box; visible: !win.c; Layout.fillWidth: true; Layout.fillHeight: true; hint: "How is it now? What do you hope for?" }
                RowLayout {
                    visible: !win.c; spacing: 8
                    readonly property string day: Rules.due("x " + when.text, root.today).day
                    id: foot
                    Label { text: "Opens on"; color: Theme.subtext }
                    Entry { id: when; Layout.fillWidth: true; most: 30; text: Qt.formatDate(Rules.date(win.next), "d MMMM yyyy"); wrong: !foot.day || foot.day <= root.today }
                    PillButton { implicitHeight: 38; icon: "lock"; text: "Close it"; primary: true; enabled: box.text.trim() !== "" && foot.day > root.today; opacity: enabled ? 1 : 0.4; onClicked: { root.put([...root.list, { text: box.text.trim(), made: root.today, day: foot.day, told: false }]); box.text = "" } }
                }
                Flow {
                    visible: root.list.length > 0; Layout.fillWidth: true; spacing: 6
                    Repeater { model: root.list; PillButton { required property var modelData; required property int index; readonly property bool shut: modelData.day > root.today; implicitHeight: 30; enabled: !shut; icon: shut ? "lock" : "mail"; primary: win.at === index; text: Qt.formatDate(Rules.date(shut ? modelData.day : modelData.made), "d MMM yyyy"); onClicked: win.at = index } }
                }
            }
        }
    }
}
