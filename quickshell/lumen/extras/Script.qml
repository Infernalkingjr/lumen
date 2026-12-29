import QtQuick
import Quickshell.Io
import ".."
import "IslandRules.js" as Rules

// Runs what the person typed in Settings → Extras, and shows its first line. The command is an option of this extra,
// so a scene or a bar from somebody else can bring the piece but never what it runs.
BarBit {
    id: b
    readonly property string run: Extras.opt("script", "run")
    property string said: ""
    text: run.trim() === "" ? "" : said
    onRunChanged: { said = ""; again.restart() }
    Timer { id: again; interval: Math.max(2, Extras.opt("script", "every")) * 1000 * (LowPower.on ? 3 : 1); repeat: true; triggeredOnStart: true; running: b.piece.live && b.run.trim() !== ""; onTriggered: proc.running = true }
    Process {
        id: proc
        // 10 seconds, then it's stopped. Of a flood of words only the start is read
        command: ["timeout", "-k", "1", "10", "sh", "-c", 'sh -c "$1" 2>/dev/null </dev/null | head -c 2000', "sh", b.run]
        stdout: StdioCollector { onStreamFinished: b.said = Rules.words(text.split("\n")[0].replace(/\x1b\[[0-9;]*m/g, ""), 60) }
    }
}
