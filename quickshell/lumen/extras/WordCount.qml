import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "StudyRules.js" as Rules

// Words of what's selected, in any app. It follows the selection for as long as the card is there
Scope {
    id: root
    property bool open: false
    property var n: Rules.count("")
    Connections { target: Extras; function onAct(id) { if (id === "wordcount") root.open = !root.open } }
    // it says when the selection changes, so nothing has to ask. Passwords are left alone
    Process { running: root.open; command: ["wl-paste", "-p", "--watch", "echo"]; stdout: SplitParser { onRead: soon.restart() } onRunningChanged: if (running) soon.restart() }
    Timer { id: soon; interval: 120; onTriggered: { if (look.running) restart(); else if (root.open) look.running = true } }
    Process { id: look; command: ["sh", "-c", "wl-paste -p --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint || wl-paste -p -n -t text 2>/dev/null | head -c 2000000"]; stdout: StdioCollector { onStreamFinished: root.n = Rules.count(text) } }
    LazyLoader {
        active: root.open
        Nudge {
            name: "wordcount"; wide: 520
            RowLayout {
                width: parent.width; spacing: 18
                ColumnLayout { spacing: -2; Label { text: root.n.words.toLocaleString(Qt.locale("en"), "f", 0); font.family: Theme.big; font.pixelSize: Theme.px(34); font.weight: Font.Bold; font.features: { "tnum": 1 } } Label { text: root.n.words === 1 ? "word" : "words"; color: Theme.subtext; font.pixelSize: Theme.px(12) } }
                ColumnLayout {
                    spacing: 3; Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: root.n.words ? root.n.all + " characters, " + root.n.letters + " without spaces" : "Select some text"; font.weight: Font.DemiBold }
                    Label { Layout.fillWidth: true; color: Theme.subtext; font.pixelSize: Theme.px(12); text: root.n.words ? root.n.sentences + (root.n.sentences === 1 ? " sentence, " : " sentences, ") + Rules.minutes(root.n.read) + " to read, " + Rules.minutes(root.n.speak) + " to say" : "Ctrl+A selects all of it" }
                }
                IconButton { icon: "close"; onClicked: root.open = false }
            }
        }
    }
}
