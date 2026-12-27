pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "ClipRules.js" as Rules

// Copied text, newest first, for the launcher's ";" list. Kept in memory only:
// it's gone when the shell stops. Passwords and login codes are left out (ClipRules.js).
Singleton {
    id: root
    property var items: []
    function forget(text) { items = items.filter(t => t !== text) }
    function clear() { items = [] }

    Process {
        id: watch
        running: true
        command: ["wl-paste", "--type", "text", "--watch", Lumen.home + "/.local/bin/lumen-do", "clip-line"]
        stdout: SplitParser {
            onRead: line => {
                let t; try { t = JSON.parse(line) } catch (e) { return }
                if (typeof t !== "string" || !t.trim()) return;
                const w = Hyprland.activeToplevel;
                if (Rules.secret(t, w?.wayland?.appId ?? w?.lastIpcObject?.class ?? "", w?.title ?? "")) return;
                root.items = [t, ...root.items.filter(o => o !== t)].slice(0, 60);
            }
        }
        onExited: again.start()
    }
    Timer { id: again; interval: 10000; onTriggered: watch.running = true }

    // emoji list for the launcher's ":", loaded the first time it's needed
    property var emojis: []
    function loadEmojis() { if (!emojis.length) emojiFile.path = Lumen.home + "/.config/quickshell/lumen/emojis.json" }
    FileView {
        id: emojiFile
        printErrors: false
        onLoaded: { try { root.emojis = JSON.parse(text()).filter(e => typeof e.e === "string") } catch (e) {} }
    }
}
