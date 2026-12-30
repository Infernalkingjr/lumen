import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// What somebody left on the lock screen, shown once it's open again. The button on the lock screen is in lock/shell.qml
Scope {
    id: root
    property var list: []            // [{ at, text }]
    readonly property string file: Lumen.home + "/.cache/lumen/lock/notes"
    Connections { target: Sys; function onLockedChanged() { if (!Sys.locked) soon.restart() } }
    Timer { id: soon; interval: 1800; running: true; onTriggered: if (!Sys.locked) take.running = true }
    // taken out of the file only when they were read
    Process {
        id: take
        command: ["sh", "-c", 'cd "$HOME/.cache/lumen/lock" 2>/dev/null && [ -s notes ] && mv notes notes.read && head -c 60000 notes.read && rm -f notes.read']
        stdout: StdioCollector { id: out }
        onExited: {
            const l = []; for (const x of out.text.split("\n")) { try { const j = JSON.parse(x); if (typeof j.text === "string" && j.text && typeof j.at === "number") l.push({ at: j.at, text: j.text.replace(/[\x00-\x1f\u202a-\u202e\u2066-\u2069]+/g, " ").slice(0, 300) }) } catch (e) {} }
            for (const n of l.slice(-10)) Notifs.note({ app: "Lock screen", key: "locknote " + n.at, icon: "edit_note", title: "A note from " + Theme.time(new Date(n.at)), text: n.text, seconds: 30, actions: [{ label: "To my to-do list", run: () => Todo.add(n.text) }, { label: "Copy", run: () => { Quickshell.clipboardText = n.text } }] });
        }
    }
}
