pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// What the bars on the wallpaper follow. With cava it's how loud each pitch is, low to high. Without it, how loud it all was in the
// last moments, newest in the middle. Only listens while somebody wants it.
Singleton {
    id: root
    readonly property int count: 64
    property int wanted: 0           // how many screens show the bars now
    readonly property bool on: wanted > 0 && Play.playing && !LowPower.on
    property bool cava: false
    property var levels: []          // count numbers, 0 to 1
    property var from: []
    onOnChanged: if (!on) { levels = []; from = [] }
    Process { running: true; command: ["sh", "-c", "command -v cava"]; onExited: code => { root.cava = code === 0; root.looked = true } }
    property bool looked: false

    // the way music falls: up at once, down slowly
    function fall(to) { const was = levels; levels = to.map((v, i) => Math.max(v, (was[i] ?? 0) * 0.82)) }

    readonly property string conf: Quickshell.env("HOME") + "/.cache/lumen/cava.conf"
    FileView { id: file; path: root.conf; printErrors: false; preload: false }
    Process {
        id: bars
        running: root.on && root.looked && root.cava
        command: ["cava", "-p", root.conf]
        onRunningChanged: if (running) { } else root.levels = []
        stdout: SplitParser { onRead: line => { const l = line.split(";").slice(0, root.count).map(n => Math.min(1, Number(n) / 1000 || 0)); if (l.length === root.count) root.fall(l) } }
    }
    onLookedChanged: if (cava) file.setText(`[general]\nbars = ${count}\nframerate = 25\nsleep_timer = 3\n[input]\nmethod = pipewire\nsource = auto\n[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 1000\nchannels = mono\n`)

    property real loud: 0.2          // the loudest lately, so quiet songs move too
    PwNodePeakMonitor { id: ear; node: Pipewire.defaultAudioSink; enabled: root.on && root.looked && !root.cava }
    Timer {
        interval: 45; repeat: true; running: ear.enabled
        onTriggered: {
            const p = ear.peak || 0; root.loud = Math.max(0.05, p, root.loud * 0.992);
            const past = [Math.pow(p / root.loud, 1.6), ...root.from].slice(0, root.count / 2); root.from = past;
            root.levels = Array.from({ length: root.count }, (_, i) => { const d = Math.floor(Math.abs(i - root.count / 2 + 0.5)); return (past[d] ?? 0) * (1 - d / root.count * 1.3) });
        }
    }
}
