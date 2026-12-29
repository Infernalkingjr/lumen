import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

// What's selected in any app right now: sum it up, explain it, or check the English in it
ExtraWindow {
    id: win
    extra: "seltext"; title: "Selected text"; implicitWidth: 600; implicitHeight: 560
    Process { running: true; command: ["sh", "-c", "wl-paste -p --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint || wl-paste -p -n -t text 2>/dev/null | head -c 20000"]; stdout: StdioCollector { onStreamFinished: if (!read.text) read.text = text.trim() } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead { title: "Selected text"; about: "Nothing leaves the computer until you press one" }
        ReadIt { id: read; Layout.fillWidth: true; Layout.fillHeight: true; empty: "Nothing is selected. Type or paste something here"
                 kinds: [{ id: "sum", name: "Sum it up", icon: "short_text" }, { id: "explain", name: "Explain it", icon: "lightbulb" }, { id: "english", name: "Check my English", icon: "spellcheck" }] }
    }
}
