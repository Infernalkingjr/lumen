pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A Minecraft server, from `lumen-look smp`, which only looks. It runs while the widget can be seen,
// and stops when windows cover it, the screen is locked or the widget is off.
Singleton {
    id: w
    property var last: null          // the last answer; old numbers stay in it when the panel is away
    readonly property bool wanted: Desktop.loaded && Desktop.on && Desktop.isOn("smp") && !Desktop.covered && !Sys.locked && !Game.on
    readonly property string title: "A Minecraft server"
    readonly property bool known: (last?.at ?? 0) > 0
    // old: the panel is away, or the wallpaper was covered and the new answer isn't in yet
    readonly property bool old: known && (last.problem !== "" || clock.date.getTime() / 1000 - last.at > 150)
    readonly property string at: known ? stamp(last.at) : ""
    readonly property string state: known ? last.state : "unknown"
    readonly property bool up: state === "on"
    readonly property string stateText: ({ on: "Running", off: "Off", starting: "Starting", stopping: "Stopping" })[state] ?? (last === null ? "Loading" : "Unknown")
    readonly property color tone: old || state === "unknown" ? Theme.muted : up ? Theme.green : state === "off" ? Theme.red : Theme.yellow
    readonly property string note: last === null ? "" : last.problem !== "" ? last.problem + (known ? ". This is from " + at : "") : old ? "From " + at : ""
    readonly property var players: last?.players ?? []
    readonly property int bots: last?.bots ?? 0
    readonly property string count: up ? players.length + (last.sure ? "" : "+") : "–"
    readonly property string onText: !up ? "" : players.length ? count + " on" : last.sure ? "Nobody on" : "Nobody seen joining"
    readonly property string botText: up && bots ? bots + (bots === 1 ? " bot" : " bots") : ""
    readonly property string memory: up && last.memory ? last.memory.toFixed(1) + " GB" : "–"
    readonly property string cost: last?.cost.text || "Not known"
    readonly property string costShort: cost === "Nothing so far" ? "No cost yet" : cost === "Not known" ? "Cost not known" : costText
    readonly property string costText: cost + (last?.cost.at && clock.date.getTime() / 1000 - last.cost.at > 3 * 3600 ? ", " + stamp(last.cost.at) : "")
    readonly property string lag: up && last.lagged && last.at - last.lagged < 900 ? (last.at - last.lagged < 90 ? "Lagging" : "Lagged " + Math.round((last.at - last.lagged) / 60) + "m ago") : ""
    function stamp(s) { const a = Feeds.ago(new Date(s * 1000)); return a === "now" ? "just now" : /[mhd]$/.test(a) ? a + " ago" : a }
    function names(most) { return players.slice(0, most).join(", ") + (players.length > most ? " and " + (players.length - most) + " more" : "") }

    function take(line) {
        try {
            const j = JSON.parse(line), n = v => Number.isFinite(v) ? v : 0;
            last = { at: n(j.at), state: String(j.state ?? ""), problem: Feeds.clean(j.problem), sure: j.sure !== false, bots: n(j.bots), memory: n(j.memory), lagged: n(j.lagged),
                     players: (Array.isArray(j.players) ? j.players : []).map(p => Feeds.clean(p).slice(0, 32)).filter(p => p), cost: { text: Feeds.clean(j.cost?.text).slice(0, 40), at: n(j.cost?.at) } };
        } catch (e) { }
    }
    Process {
        id: proc
        command: ["lumen-look", "smp"]
        stdout: SplitParser { onRead: line => w.take(line) }
        onExited: if (w.wanted) again.restart()
    }
    onWantedChanged: { again.stop(); proc.running = wanted }
    Component.onCompleted: proc.running = wanted
    Timer { id: again; interval: 120000; onTriggered: proc.running = w.wanted }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
