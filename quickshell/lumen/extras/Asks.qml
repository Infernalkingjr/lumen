import QtQuick
import Quickshell
import Quickshell.Io

// Asks round3.py (or another `file`) one thing: Asks { onSaid: j => … }, then ask(["health"]). `j` is never null: { error } when it didn't work
Process {
    id: a
    signal said(var j)
    property string give: ""
    property string file: "round3.py"
    function ask(args, give) { if (running) return false; a.give = give ?? ""; command = ["python3", "-I", Quickshell.shellPath("extras/" + a.file), ...args]; running = true; return true }
    stdinEnabled: true
    onStarted: { if (give) write(give); stdinEnabled = false }
    stdout: StdioCollector { id: o }
    onExited: code => { stdinEnabled = true; if (code === 15 || code === 143) return; let j = null; try { j = JSON.parse(o.text) } catch (e) {} a.said(j ?? { error: "That didn't work" }) }
}
