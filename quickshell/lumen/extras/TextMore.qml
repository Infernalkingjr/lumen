import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

// More to do with what's selected: points, three lines, questions about it, or an answer that sounds like you
ExtraWindow {
    id: win
    extra: "textmore"; title: "Points, quiz and replies"; implicitWidth: 660; implicitHeight: 600
    readonly property string mine: Extras.opt("textmore", "style").trim()
    Process { running: true; command: ["sh", "-c", "wl-paste -p --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint || wl-paste -p -n -t text 2>/dev/null | head -c 20000"]; stdout: StdioCollector { onStreamFinished: if (!read.text) read.text = text.trim() } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead { title: "Points, quiz and replies"; about: "Sent when you press one. " + (win.mine ? "A reply sends your examples too" : "For replies like yours, type examples in Settings") }
        ReadIt { id: read; Layout.fillWidth: true; Layout.fillHeight: true; empty: "Nothing is selected. Type or paste something here"; style: win.mine
                 kinds: [{ id: "points", name: "Points", icon: "format_list_bulleted" }, { id: "three", name: "Three lines", icon: "short_text" }, { id: "quiz", name: "Quiz me", icon: "quiz" }, { id: "reply", name: "Draft a reply", icon: "reply" }] }
    }
}
