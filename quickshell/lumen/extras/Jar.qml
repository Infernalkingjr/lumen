import QtQuick
import QtQuick.Layouts
import ".."
import "StudyRules.js" as Rules

// Good things on small notes, folded into a jar. It stays shut until December, then they come out one at a time. In ~/.config/lumen/jar.json
ExtraWindow {
    id: win
    extra: "jar"; title: "Jar"; implicitWidth: 460; implicitHeight: 600
    property var notes: []           // [{ day, text, read }]
    readonly property string today: Rules.key(new Date())
    readonly property bool open: today.slice(5, 7) === "12"
    readonly property int left: Rules.until(today.slice(0, 4) + "-12-01", today)
    property int at: -1
    readonly property var inks: [Theme.accent, Theme.yellow, Theme.green, Theme.magenta, Theme.cyan, Theme.red]
    readonly property var fresh: notes.map((n, i) => i).filter(i => !notes[i].read)
    function put(l) { notes = l; kept.keep(l) }
    function add(t) { t = Rules.line(t, 200); if (!t) return; put([...notes, { day: today, text: t, read: false }].slice(-1000)); fall.restart() }
    function take() { if (!fresh.length) return; const i = fresh[Math.floor(Math.random() * fresh.length)]; put(notes.map((n, k) => k === i ? Object.assign({}, n, { read: true }) : n)); at = i }
    Own { id: kept; name: "jar"; onRead: t => { const j = JSON.parse(t); if (Array.isArray(j)) win.notes = j.filter(n => typeof n?.text === "string" && Rules.real(n.day)).map(n => ({ day: n.day, text: Rules.line(n.text, 200), read: n.read === true })) } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead { title: "Jar"; about: win.open ? (win.fresh.length ? "It's December. Click the jar" : win.notes.length ? "All of them are out" : "Nothing in it yet") : "Opens on 1 December, in " + win.left + (win.left === 1 ? " day" : " days") }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            Item {
                id: jar
                anchors.centerIn: parent; width: 230; height: Math.min(330, parent.height)
                Item {                  // the notes, lying in it
                    x: 16; y: 52; width: jar.width - 32; height: jar.height - 62; clip: true
                    Repeater {
                        model: Math.min(130, win.fresh.length)
                        Rectangle {
                            required property int index
                            readonly property int row: Math.floor(index / 8)
                            readonly property bool last: index === Math.min(130, win.fresh.length) - 1
                            function rnd(k) { const v = Math.sin((index + 1) * k) * 9973; return v - Math.floor(v) }
                            width: 30; height: 17; radius: 3; rotation: rnd(12.9) * 90 - 45; color: Theme.alpha(win.inks[index % 6], 0.85)
                            x: (index % 8) * 21 + rnd(7.7) * 12 - 4; y: jar.height - 62 - 26 - row * 13 - rnd(3.1) * 7 - (last ? fall.up : 0)
                        }
                    }
                }
                NumberAnimation { id: fall; property real up: 0; target: fall; property: "up"; from: 260; to: 0; duration: Theme.ms(700); easing.type: Easing.InQuad }
                Rectangle { y: 34; width: parent.width; height: parent.height - 34; radius: Theme.r(38); color: Theme.alpha(Theme.text, 0.05); border.width: 3; border.color: Theme.alpha(Theme.text, 0.35); Rectangle { x: 20; y: 26; width: 6; height: parent.height * 0.5; radius: 3; color: Theme.alpha(Theme.text, 0.16) } }
                Rectangle { id: lid; x: win.open ? jar.width - 60 : 28; y: win.open ? -4 : 10; width: jar.width - 56; height: 26; radius: 8; color: Theme.mix(Theme.bg, Theme.accent, 0.6); rotation: win.open ? 24 : 0 }
                MouseArea { anchors.fill: parent; enabled: win.open; cursorShape: Qt.PointingHandCursor; onClicked: win.take() }
            }
            Rectangle {              // one that's out
                visible: win.open && win.at >= 0; anchors.centerIn: parent; width: parent.width - 30; height: out.implicitHeight + 76; radius: Theme.r(16); color: Theme.mix(Theme.bg, win.inks[Math.max(0, win.at) % 6], 0.35); rotation: -1.5
                Label { id: out; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 } text: win.notes[win.at]?.text ?? ""; wrapMode: Text.Wrap; font.pixelSize: Theme.px(19); font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter }
                Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 } text: win.notes[win.at] ? Qt.formatDate(Rules.date(win.notes[win.at].day), "d MMMM") : ""; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.at = -1 }
            }
        }
        Label { Layout.alignment: Qt.AlignHCenter; text: win.fresh.length === 1 ? "1 note in it" : win.fresh.length + " notes in it"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        Entry { Layout.fillWidth: true; implicitHeight: 44; size: 14; most: 200; focus: true; hint: "Something good from today"; Component.onCompleted: input.forceActiveFocus(); onEnter: t => { win.add(t); text = "" } }
    }
}
