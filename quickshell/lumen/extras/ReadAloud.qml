import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Reads the selected text out loud with a voice on this computer. The text goes in through its input, never as a command
Scope {
    id: root
    Connections { target: Extras; function onAct(id) { if (id === "readaloud") { if (say.running) say.running = false; else get.running = true } } }
    Process { id: get; command: ["sh", "-c", "wl-paste -p --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint || wl-paste -p -n -t text 2>/dev/null | head -c 200000"]
              stdout: StdioCollector { onStreamFinished: { const t = text.trim(); if (!t) { School.tell({ key: "read", app: "Read out loud", icon: "text_to_speech", title: "Nothing is selected", text: "Select some text first" }); return } say.stdinEnabled = true; say.running = true; say.write(t + "\n"); say.stdinEnabled = false } } }
    Process { id: say; command: ["espeak-ng", "-v", Extras.opt("readaloud", "voice"), "-s", String(Extras.opt("readaloud", "speed")), "--stdin"]
              onRunningChanged: Extras.dot("readaloud", running ? { icon: "volume_up", tone: "accent", what: "read" } : null)
              onExited: code => { if (code > 0 && code < 128) School.tell({ key: "read", app: "Read out loud", icon: "text_to_speech", title: "It couldn't read that" }) } }
    Component.onDestruction: Extras.dot("readaloud", null)
}
