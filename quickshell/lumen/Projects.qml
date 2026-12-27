pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "ProjectRules.js" as Rules

// The folders in ~/Projects and ~/Work, for the launcher. Looked up each time it opens, never in between.
Singleton {
    id: root
    property var list: []            // newest change first
    property string was: "[]"        // the last answer, so the same one changes nothing on screen

    function load() { if (!proc.running) proc.running = true }
    function rows(query, most) { return Rules.rows(list, query, most, new Date()) }
    Process {
        id: proc
        command: ["timeout", "10", Lumen.home + "/.local/bin/lumen-do", "projects"]
        stdout: StdioCollector { id: out }
        onExited: code => {
            if (code !== 0 || out.text === root.was) return;
            try { const l = JSON.parse(out.text); if (Array.isArray(l)) { root.was = out.text; root.list = l } } catch (e) {}
        }
    }
}
