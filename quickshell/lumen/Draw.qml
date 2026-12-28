pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// A screenshot you can draw on right where it is: the screen stands still, you pick a part, draw, and Enter copies and saves it.
Singleton {
    id: root
    property var screen: null        // where it is, null when it isn't
    property string picture: ""      // the still screen, a file in the runtime folder
    property var wins: []            // windows on that screen, to pick one with a click: { x, y, w, h }
    readonly property bool on: screen !== null && picture !== ""
    readonly property string file: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-draw.png"
    property int turn: 0
    function start() {
        if (screen) return;
        Lumen.close();
        screen = Lumen.focusedScreen(); waiting.restart();
    }
    Timer { id: waiting; interval: 120; onTriggered: grab.running = true }       // the island is closed by then
    Process {
        id: grab
        command: ["sh", "-c", "umask 077; grim -o \"$1\" \"$2\" && hyprctl clients -j", "sh", root.screen?.name ?? "", root.file]
        stdout: StdioCollector { id: list }
        onExited: code => {
            if (code !== 0) { root.screen = null; Quickshell.execDetached(["notify-send", "-a", "Lumen", "The screenshot didn't work"]); return }
            const m = Hyprland.monitorFor(root.screen), ws = m?.activeWorkspace?.id;
            try { root.wins = JSON.parse(list.text).filter(c => c.mapped && c.workspace.id === ws).sort((a, b) => (b.fullscreen - a.fullscreen) || (b.floating - a.floating) || a.focusHistoryID - b.focusHistoryID).map(c => ({ x: c.at[0] - m.x, y: c.at[1] - m.y, w: c.size[0], h: c.size[1] })) } catch (e) { root.wins = [] }
            root.turn++; root.picture = "file://" + root.file + "?" + root.turn;
        }
    }
    function stop() { screen = null; picture = ""; Quickshell.execDetached(["rm", "-f", file]) }
    // the finished picture: saved, copied and said
    function done(result, save) {
        const at = save ? Lumen.home + "/Pictures/Screenshots/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".png" : Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-drawn.png";
        maker.at = at; maker.save = save; maker.result = result; maker.running = true;
    }
    Process {
        id: maker
        property string at
        property bool save
        property var result
        command: ["mkdir", "-p", at.replace(/\/[^/]*$/, "")]
        onExited: {
            const ok = result.saveToFile(at); result = null; root.stop();
            Quickshell.execDetached(["sh", "-c", ok ? 'wl-copy -t image/png < "$1"; [ "$2" = true ] && notify-send -a Lumen -i "$1" "Screenshot saved" "Copied, and saved in Pictures/Screenshots" || rm -f "$1"' : 'notify-send -a Lumen "The screenshot could not be saved"', "sh", at, String(save)]);
        }
    }
}
