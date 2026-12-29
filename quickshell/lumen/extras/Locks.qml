import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The keyboards' own lights say it. The kernel doesn't tell when they change, so they're read twice a second: a few bytes each
BarBit {
    id: b
    property var lights: []          // files
    property bool caps: false
    property bool num: false
    readonly property bool both: Extras.opt("locks", "num")
    icon: caps ? "keyboard_capslock" : "looks_one"; tint: Theme.yellow
    text: caps && num && both ? "Caps, Num" : caps ? "Caps" : num && both ? "Num" : ""
    Process {
        id: find
        command: ["sh", "-c", 'ls -d "$1"/*::capslock/brightness "$1"/*::numlock/brightness 2>/dev/null', "sh", Quickshell.env("LUMEN_LEDS") || "/sys/class/leds"]
        stdout: StdioCollector { onStreamFinished: b.lights = text.trim().split("\n").filter(l => l) }
    }
    Timer { interval: 60000; repeat: true; triggeredOnStart: true; running: b.piece.live; onTriggered: find.running = true }       // a keyboard can be plugged in
    Instantiator { id: files; model: b.lights; FileView { required property string modelData; property bool lit: false; path: modelData; printErrors: false; onLoaded: { lit = Number(text()) > 0; b.look() } } }
    function look() {
        let c = false, n = false;
        for (let i = 0; i < files.count; i++) { const f = files.objectAt(i); if (f?.lit) { if (f.modelData.includes("::caps")) c = true; else n = true } }
        caps = c; num = n;
    }
    Timer { interval: LowPower.on ? 2000 : 500; repeat: true; running: b.piece.live && b.lights.length > 0; onTriggered: { for (let i = 0; i < files.count; i++) { const f = files.objectAt(i); if (f && (b.both || f.modelData.includes("::caps"))) f.reload() } } }
}
