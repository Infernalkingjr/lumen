import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// How busy the graphics card is. See gpu.sh. With two of them it's the strong one while that's awake.
BarBit {
    id: b
    property var had: null           // Intel: how long it slept, last time
    readonly property string which: Extras.opt("gpu", "which")
    icon: "developer_board"; tint: Theme.magenta
    onWhichChanged: { text = ""; had = null; if (piece.live && !proc.running) proc.running = true }
    // Intel needs two looks for the first number
    Timer { interval: b.text === "" ? 2000 : LowPower.on ? 60000 : 15000; repeat: true; triggeredOnStart: true; running: b.piece.live; onTriggered: if (!proc.running) proc.running = true }
    Process {
        id: proc
        command: ["sh", decodeURIComponent(Qt.resolvedUrl("gpu.sh").toString().replace("file://", ""))]
        stdout: StdioCollector { id: out }
        onExited: {
            const l = out.text.trim().split("\n").map(s => s.split(" ")).filter(p => p.length > 1), big = l.find(p => p[0] === "nvidia") ?? l.filter(p => p[0] === "amd")[0], small = l.find(p => p[0] === "intel") ?? l.filter(p => p[0] === "amd")[1];
            const p = b.which === "big" ? big ?? small : b.which === "small" ? small ?? big : big && big[1] !== "asleep" ? big : small ?? big;
            if (small?.[0] === "intel") { const now = [Number(small[1]), Number(small[2])], was = b.had; b.had = now; small[1] = was && now[1] > was[1] ? Math.round(100 - 100 * Math.min(1, (now[0] - was[0]) / (now[1] - was[1]))) : "" }
            if (!p) b.text = ""; else if (p[1] === "asleep") b.text = "Asleep"; else if (p[1] !== "" && isFinite(p[1])) b.text = Math.max(0, Math.min(100, Number(p[1]))) + "%";
        }
    }
}
