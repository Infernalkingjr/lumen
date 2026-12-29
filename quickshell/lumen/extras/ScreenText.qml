import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Pick a part of the screen: the words in it are read here by tesseract, and can then be translated or asked about.
// Only those words are sent, not the picture.
Scope {
    id: root
    property string words: ""
    property bool open: false
    Connections { target: Extras; function onAct(id, what) { if (id === "screentext" && !reader.running) { root.open = false; reader.running = true } } }
    Process {
        id: reader
        command: [Sys.helper, "read-area"]
        stdout: StdioCollector { id: said }
        onExited: code => { if (code === 3) return; root.words = said.text.replace(/\n{3,}/g, "\n\n").trim(); if (root.words) root.open = true; else Action.show("center_focus_strong", "No words found there") }
    }
    LazyLoader {
        active: root.open
        ExtraWindow {
            title: "Words on the screen"; implicitWidth: 600; implicitHeight: 600
            onClosed: root.open = false
            ColumnLayout {
                anchors.fill: parent; spacing: 12; focus: true
                Keys.onEscapePressed: root.open = false
                ToolHead {
                    title: "Words on the screen"; about: "Read here. Letters can be wrong, and you can fix them first"
                    PillButton { property var all: Extras.get("screentext").opts[0].options; icon: "translate"; text: "Into " + Extras.opt("screentext", "to"); onClicked: Extras.set("screentext", "to", all[(all.findIndex(l => l.v === Extras.opt("screentext", "to")) + 1) % all.length].v) }
                }
                ReadIt { Layout.fillWidth: true; Layout.fillHeight: true; text: root.words; asks: true; to: Extras.opt("screentext", "to"); kinds: [{ id: "translate", name: "Translate", icon: "translate" }, { id: "explain", name: "Explain it", icon: "lightbulb" }, { id: "about", name: "Ask", icon: "chat" }] }
            }
        }
    }
}
