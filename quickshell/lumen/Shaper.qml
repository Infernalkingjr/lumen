pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "SoundRules.js" as Rules

// Runs the filter for the equalizer, mono and balance while one of them is on. It's a program of its own that ends with Lumen,
// and without it the sound goes straight to the speaker, so nothing here can leave anyone without sound.
Singleton {
    id: root
    readonly property bool eq: Extras.on("equalizer")
    readonly property bool sides: Extras.on("monobalance")
    readonly property bool on: eq || sides
    readonly property string preset: Extras.opt("equalizer", "preset")
    property var own: Rules.PRESETS.flat                     // the sliders as somebody moved them
    readonly property var gains: !eq ? Rules.PRESETS.flat : preset === "own" ? own : Rules.PRESETS[preset]
    readonly property bool bass: eq && Extras.opt("equalizer", "bass")
    readonly property bool mono: sides && Extras.opt("monobalance", "mono")
    readonly property real balance: sides ? Extras.opt("monobalance", "balance") : 0
    readonly property var values: Rules.values(gains, bass, mono, balance)
    readonly property bool running: filter.running
    property string note: ""
    property int fails: 0
    property real since: 0
    readonly property string conf: Quickshell.env("HOME") + "/.cache/lumen/sound.conf"
    function setBand(i, v) { own = Rules.bands(gains.map((g, n) => n === i ? v : g)); Extras.set("equalizer", "preset", "own"); save.restart() }
    function mine(n) { return (n?.name ?? "").startsWith("lumen-sound") }      // not a speaker or an app to pick

    onOnChanged: { fails = 0; note = ""; if (on) start(); else { again.stop(); filter.stopping = filter.running; filter.running = false } }     // from one of them to the other, it's off for a moment
    Component.onCompleted: if (on) start()
    function start() { if (!on || filter.running) return; out.setText(Rules.conf(values)); out.waitForJob(); since = Date.now(); filter.stopping = false; filter.running = true }
    Process {
        id: filter
        property bool stopping: false      // on purpose
        command: ["setpriv", "--pdeathsig", "TERM", "pipewire", "-c", root.conf]
        onExited: {
            if (!root.on) return;
            if (stopping) { stopping = false; Qt.callLater(root.start); return }
            // the sound server was started again, or it doesn't work here: a few tries, then leave it
            root.fails = Date.now() - root.since > 60000 ? 1 : root.fails + 1;
            if (root.fails < 4) again.restart(); else root.note = "It doesn't work here, so the sound is as always";
        }
    }
    Timer { id: again; interval: 2500; onTriggered: root.start() }
    // a slider: the filter that's there changes, without a gap in the music
    onValuesChanged: if (filter.running) tell.restart()
    Timer { id: tell; interval: 40; onTriggered: { if (say.running) { restart(); return } say.command = ["pw-cli", "s", "lumen-sound", "Props", Rules.props(root.values)]; say.running = true } }
    Process { id: say }
    FileView { id: out; path: root.conf; printErrors: false; preload: false }
    FileView { path: Quickshell.env("HOME") + "/.config/lumen/sound.json"; id: file; printErrors: false; blockLoading: true; onLoaded: { try { root.own = Rules.bands(JSON.parse(text()).bands) } catch (e) {} } }
    Timer { id: save; interval: 400; onTriggered: file.setText(JSON.stringify({ bands: root.own }) + "\n") }
}
