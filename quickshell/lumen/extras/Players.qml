import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "IslandRules.js" as Rules

BarBit {
    id: b
    readonly property string server: Rules.host(Extras.opt("players", "server"))
    property int online: -1
    property bool down: false
    icon: "groups"; tint: online > 0 ? Theme.green : Theme.subtext
    text: !server ? "" : down ? "Offline" : online < 0 ? "" : String(online)
    onServerChanged: { online = -1; down = false; Qt.callLater(ask) }
    function ask() { if (server && piece.live && !proc.running) proc.running = true }
    Timer { interval: LowPower.on ? 180000 : 60000; repeat: true; triggeredOnStart: true; running: b.piece.live && b.server !== ""; onTriggered: b.ask() }
    Process {
        id: proc
        command: ["timeout", "10", "python3", "-I", Quickshell.shellPath("extras/players.py"), b.server]
        stdout: StdioCollector { id: out }
        onExited: code => { try { if (code !== 0) throw 0; b.online = JSON.parse(out.text).online; b.down = false } catch (e) { b.down = true; b.online = -1 } }
    }
}
