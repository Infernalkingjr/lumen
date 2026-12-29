import QtQuick
import Quickshell.Io
import ".."

// Not often: on some laptops asking the fan takes the whole computer a moment
BarBit {
    id: b
    property int turns: -1
    icon: "mode_fan"; tint: Theme.cyan
    text: turns < 0 ? "" : turns === 0 ? "Off" : String(turns)
    Timer { interval: LowPower.on ? 60000 : 10000; repeat: true; triggeredOnStart: true; running: b.piece.live; onTriggered: proc.running = true }
    Process {
        id: proc
        command: ["sh", "-c", "cat /sys/class/hwmon/hwmon*/fan*_input 2>/dev/null | sort -n | tail -1"]
        stdout: StdioCollector { onStreamFinished: { const n = parseInt(text); b.turns = n >= 0 ? n : -1 } }
    }
}
