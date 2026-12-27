pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "FlowRules.js" as Rules

// Relay's workflows, for the launcher. Asked for each time it opens, never in between.
// Without Relay, or if it doesn't answer properly, there just aren't any.
Singleton {
    id: root
    readonly property string relay: Lumen.home + "/.local/bin/relay"
    property var list: []
    property var runs: []
    property string was: "[][]"      // what both answers said, so the same answer changes nothing on screen
    property bool fresh: false       // the answer is from after the launcher opened, so what it says is running is running
    property bool again: false       // something changed while Relay was answering
    property int starting: 0         // a run is only listed once `relay run` is done
    property real asked: 0
    property var want: null          // Enter was pressed on this one before the answer came

    function load() { fresh = false; again = flows.running || past.running || starting > 0; ask() }
    function ask() { if (!flows.running && !past.running) { flows.said = past.said = ""; asked = Date.now(); flows.running = past.running = true } }
    // the old list stays until both have answered
    function done() {
        if (flows.running || past.running) return;
        let l = [], r = [];
        try { l = JSON.parse(flows.said); r = JSON.parse(past.said) } catch (e) { l = [] }
        if (!Array.isArray(l) || !Array.isArray(r)) l = r = [];
        const now = JSON.stringify(l) + JSON.stringify(r);
        if (now !== was) { was = now; runs = r; list = l }
        if (!again) { fresh = true; settle() }
        else if (!starting) { again = false; ask() }
    }
    component Ask: Process {
        id: ask
        property string said
        stdout: StdioCollector { id: out }
        onExited: code => { said = code === 0 ? out.text : ""; Qt.callLater(root.done) }
    }
    Ask { id: flows; command: ["timeout", "10", root.relay, "list", "--json"] }
    Ask { id: past; command: ["timeout", "10", root.relay, "runs", "--limit", "20", "--json"] }

    function rows(query) {
        return Rules.rows(list, fresh ? runs : [], query).map(f => ({
            name: f.name, file: f.file, icon: f.runId ? "stop_circle" : "account_tree",
            comment: want?.file === f.file && !want.runId ? "Starts if it isn't running already" : !fresh ? "Checking if it's running" : f.runId ? "Running. Enter stops it" : f.asks ? "Asks you something first" : "Run this workflow",
            run: () => root.press(f)
        }));
    }
    // Only does what the row said. Without a new answer it waits for one, with the launcher open.
    function press(f) {
        if (fresh && Date.now() - asked < 15000) { Lumen.close(); go(f); return }
        want = f; if (fresh) load();
    }
    function settle() {
        const f = want; want = null;
        const now = f && Rules.rows(list.filter(x => x?.file === f.file), runs, "")[0];
        if (now && now.runId === f.runId) { Lumen.close(); go(now) }   // else the row now says what Enter does
    }
    Connections { target: Lumen; function onPanelChanged() { root.want = null } }

    // --button: if Relay won't run it, it says why in a notification
    function go(f) {
        if (f.runId) tell(["stop", f.runId]);
        else if (f.asks) tell(["open", "--start", f.file]);
        else { starting++; starter.createObject(root, { command: ["sh", "-c", "\"$@\" >/dev/null & wait $!", "sh", relay, "run", f.file, "--detach", "--button"] }).running = true }
    }
    // Watched, to know when the run is listed. In the background of a shell, so restarting Lumen doesn't end it.
    Component {
        id: starter
        Process { id: start; onExited: { root.starting--; if (root.again) root.done(); start.destroy() } }
    }
    function open() { tell(["open"]) }
    function tell(args) { Quickshell.execDetached([relay].concat(args)) }
}
