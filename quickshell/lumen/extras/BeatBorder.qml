import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import ".."

// The active window's border goes between its own colours and lighter ones with the loudness. Hyprland's own animation makes it smooth, so four
// times a second is enough. What the colours were is asked first, and again after a config reload, and that's what is put back when it stops.
Scope {
    id: b
    readonly property bool on: Play.playing && !LowPower.on && !Game.on && !Sys.locked && Hyprland.activeToplevel !== null
    property bool touched: false
    property real loud: 0.2
    property real soft: 0
    property string said: ""
    function rgba(c) { return "rgba(" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") + "ff)" }
    property string was: ""          // the border as it was, as Lua
    function lua(colours, angle) { return 'hl.config({ general = { col = { active_border = { colors = {' + colours.map(c => '"' + c + '"').join(", ") + '}, angle = ' + angle + ' } } } })' }
    function say(lua) {
        if (lua === said || pipe.connected) return;
        said = lua; pipe.next = "/eval " + lua; pipe.connected = true;
    }
    function put() { if (!touched) return; touched = false; soft = 0; back.restart() }
    onOnChanged: if (!on) put(); else if (!was) ask.running = true
    Component.onCompleted: if (on) ask.running = true
    Process {
        id: ask
        command: ["hyprctl", "getoption", "general:col.active_border"]
        stdout: StdioCollector { onStreamFinished: { const m = /gradient data: ((?:[0-9a-f]{8} )+)(\d+)deg/.exec(text); if (m && !b.touched) b.was = b.lua(m[1].trim().split(" ").map(c => "rgba(" + c.slice(2) + c.slice(0, 2) + ")"), m[2]) } }
    }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") { b.was = ""; b.said = ""; b.touched = false; if (b.on) ask.running = true } } }
    PwNodePeakMonitor { id: ear; node: Pipewire.defaultAudioSink; enabled: b.on }
    Timer {
        interval: 240; repeat: true; running: b.on && b.was !== ""
        onTriggered: {
            const p = ear.peak || 0; b.loud = Math.max(0.05, p, b.loud * 0.985); b.soft += (p / b.loud - b.soft) * 0.55;
            const f = Math.round(b.soft * 12) / 12, white = Theme.dark ? "#ffffff" : "#000000"; b.touched = true;
            b.say(b.lua([b.rgba(Theme.mix(Theme.mix(Theme.accent, Theme.bg, 0.45 * (1 - f)), Qt.color(white), 0.32 * f)), b.rgba(Theme.mix(Theme.mix(Theme.accent2, Theme.bg, 0.45 * (1 - f)), Qt.color(white), 0.18 * f))], 45));
        }
    }
    Timer { id: back; interval: 300; onTriggered: { pipe.connected = false; b.said = ""; b.say(b.was); b.said = "" } }
    Socket { id: pipe; path: Hyprland.requestSocketPath; property string next; onConnectedChanged: if (connected) { write(next); flush(); shut.restart() } }
    Timer { id: shut; interval: 120; onTriggered: pipe.connected = false }
    Component.onDestruction: if (touched && was) Quickshell.execDetached(["hyprctl", "eval", was])
}
