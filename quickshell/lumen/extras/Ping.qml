import QtQuick
import Quickshell.Io
import ".."
import "IslandRules.js" as Rules

BarBit {
    id: b
    readonly property string host: Rules.host(Extras.opt("ping", "host")).replace(/:\d+$/, "")
    property int ms: -1              // -1: no answer
    property bool asked: false
    icon: ms < 0 ? "wifi_tethering_error" : "network_ping"; tint: ms < 0 ? Theme.red : ms < 60 ? Theme.green : ms < 150 ? Theme.yellow : Theme.red
    text: !host || !asked ? "" : ms < 0 ? "No answer" : ms + " ms"
    onHostChanged: asked = false
    Timer { interval: LowPower.on ? 60000 : 10000; repeat: true; triggeredOnStart: true; running: b.piece.live && b.host !== ""; onTriggered: if (!proc.running) proc.running = true }
    Process {
        id: proc
        command: ["ping", "-n", "-c", "1", "-W", "2", "--", b.host]
        stdout: StdioCollector { id: out }
        onExited: { const m = /time[=<]([\d.]+)/.exec(out.text); b.ms = m ? Math.max(1, Math.round(Number(m[1]))) : -1; b.asked = true }
    }
}
