import QtQuick
import Quickshell.Io
import ".."

// Asks the phone-link command one thing: PhoneDo { onSaid: j => … }, then ask(["devices"]). `j` is { error } when it didn't work. `give` goes in on
// stdin, so nobody can read it in the list of processes
Process {
    id: a
    signal said(var j)
    property string give: ""
    property var next: null          // asked while it was busy: the newest one goes after it
    readonly property string to: Phone.phone ? "--to=" + Phone.phone.name : ""
    function ask(args, give) {
        if (running) { next = [args, give]; return }
        a.give = give ?? ""; command = ["timeout", "130", "phone-link", args[0], "--json", ...args.slice(1)]; running = true;
    }
    stdinEnabled: true
    onStarted: { if (give) write(give); give = ""; stdinEnabled = false }
    stdout: StdioCollector { id: out }
    stderr: StdioCollector { id: err }
    onExited: code => {
        stdinEnabled = true;
        let j = null; try { if (code === 0) j = JSON.parse(out.text) } catch (e) {}
        const why = err.text.trim().split("\n").pop();
        a.said(j ?? { error: /invalid choice|unrecognized/.test(why) ? "That needs the newer Phone Link" : why.startsWith("phone-link: ") ? why.slice(12, 200) : "Phone Link didn't answer" });
        if (next) { const n = next; next = null; ask(n[0], n[1]) }
    }
}
