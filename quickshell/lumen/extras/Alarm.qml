import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "StudyRules.js" as Rules
import "IslandRules.js" as Clock

// An alarm that starts with light. The computer has to stay on for it: nothing without a password can wake one that sleeps, so it's kept awake
Scope {
    id: root
    property int at: 420             // minutes of the day
    property var days: []            // weekdays, Sunday is 0. None: only the next time
    property bool on: false
    property real next: 0            // when it rings, in ms
    property bool night: false       // the dark screen is up
    property real now: Date.now()
    readonly property int lead: Extras.opt("alarm", "lead") * 60000
    readonly property bool rings: on && next > 0 && now >= next
    readonly property bool soon: on && next > 0 && now >= next - lead
    function plan(from) { next = on ? Rules.nextAlarm(at, days, new Date(from ?? Date.now())) : 0; now = Date.now() }
    function keep() { kept.keep({ at: at, days: days, on: on, next: next }) }
    function set(change) { if (change.at !== undefined) at = change.at; if (change.days) days = change.days; if (change.on !== undefined) on = change.on; plan(); keep() }
    function up() { night = false; if (next - now > lead) return; if (days.length) plan(next + 60000); else { on = false; next = 0 } keep() }
    function later() { next = Date.now() + 600000; now = Date.now(); keep() }
    Own { id: kept; name: "alarm"; onRead: t => { const j = JSON.parse(t); if (j.at >= 0 && j.at < 1440) root.at = Math.round(j.at); if (Array.isArray(j.days)) root.days = j.days.filter(d => Number.isInteger(d) && d >= 0 && d < 7); root.on = j.on === true; const late = Date.now() - j.next; root.next = j.next > 0 && late < 600000 ? j.next : 0; if (root.on && !root.next) { if (!root.days.length && j.next > 0 && late > 0) { root.on = false; root.keep(); School.tell({ key: "alarm", app: "Alarm", icon: "alarm_off", title: "The alarm was missed", text: "Lumen or the computer was off at " + root.name(root.at) }) } else root.plan() } } }
    function name(m) { return Theme.time(new Date(2000, 0, 1, 0, m)) }
    Timer { interval: root.soon ? 1000 : Math.max(500, Math.min(60000, root.next - root.lead - root.now)); repeat: true; running: root.on && root.next > 0; onTriggered: root.now = Date.now() }
    // it gives up after a quarter of an hour, and unlocking the screen is being up
    onNowChanged: if (rings && now - next > 900000) up()
    Connections { target: Sys; enabled: root.soon; function onLockedChanged() { if (!Sys.locked) root.up() } }
    // the lid still puts it to sleep
    Process { running: root.on && root.next > 0 && root.next - root.now < 50400000; command: ["systemd-inhibit", "--what=sleep", "--who=Lumen", "--why=The alarm is on", "--mode=block", "sleep", "infinity"] }
    WakeUp { dark: root.night; light: root.soon ? Math.max(0.02, Math.min(1, 1 - (root.next - root.now) / root.lead)) : 0; loud: root.rings; words: root.rings ? "Good morning" : root.on ? "" : "No alarm is set"; until: root.on ? "Alarm at " + Theme.time(new Date(root.next)) : ""; onStop: root.up(); onLater: root.later() }
    Connections { target: Extras; function onAct(id) { if (id === "alarm") root.night = true } }
    LazyLoader {
        active: Extras.windows.includes("alarm")
        ExtraWindow {
            extra: "alarm"; title: "Alarm"; implicitWidth: 440; implicitHeight: 400
            ColumnLayout {
                anchors.fill: parent; spacing: 14
                ToolHead { title: "Alarm"; about: !root.on ? "Off" : "Rings " + Qt.formatDate(new Date(root.next), "dddd") + " at " + Theme.time(new Date(root.next)) + ", light from " + Theme.time(new Date(root.next - root.lead)); Switch { on: root.on; onToggled: root.set({ on: !root.on }) } }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter; spacing: 10
                    component Step: IconButton { property int by; implicitWidth: 40; implicitHeight: 40; icon: by > 0 ? "add" : "remove"; onClicked: root.set({ at: (root.at + by + 1440) % 1440, on: true }) }
                    Step { by: -5 }
                    Entry { id: f; Layout.preferredWidth: 200; implicitHeight: 84; size: 46; most: 8; input.horizontalAlignment: TextInput.AlignHCenter; text: root.name(root.at); wrong: input.activeFocus && Clock.minute(text) < 0; onEnter: t => { const m = Clock.minute(t); if (m >= 0) root.set({ at: m, on: true }); text = Qt.binding(() => root.name(root.at)) } }
                    Step { by: 5 }
                }
                RowLayout { Layout.alignment: Qt.AlignHCenter; spacing: 5; Repeater { model: [1, 2, 3, 4, 5, 6, 0]; PillButton { required property int modelData; implicitHeight: 34; implicitWidth: 50; text: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][modelData]; primary: root.days.includes(modelData); onClicked: root.set({ days: primary ? root.days.filter(d => d !== modelData) : [...root.days, modelData] }) } } }
                Label { Layout.alignment: Qt.AlignHCenter; text: root.days.length ? "Every week on these days" : "Only once"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                Item { Layout.fillHeight: true }
                PillButton { Layout.alignment: Qt.AlignHCenter; implicitHeight: 40; icon: "dark_mode"; text: "Dark screen for the night"; onClicked: { Extras.shut("alarm"); root.night = true } }
                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; text: "Leave the lid open and the charger in. The dark screen isn't locked. On a locked one only the backlight and the sound come."; color: Theme.muted; font.pixelSize: Theme.px(11) }
            }
        }
    }
}
