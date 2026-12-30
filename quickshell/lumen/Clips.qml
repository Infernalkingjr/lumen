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
    function clear() { items = []; for (const p of pictures) drop(p) }

    // ---------- the extra "Pictures you copied": the last ones, found by the words in them. In the runtime folder, gone with it ----------
    readonly property bool pics: Extras.on("clippics")
    property var pictures: []        // { file, text, at }, the newest first
    onPicsChanged: if (!pics) for (const p of pictures) drop(p)
    function drop(p) { pictures = pictures.filter(o => o !== p); Quickshell.execDetached(["rm", "-f", "--", p.file]) }
    function copyPicture(p) { Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1"', "sh", p.file]) }
    function clock(at) { return Theme.time(new Date(at)) }
    Process {
        running: root.pics
        command: ["wl-paste", "--type", "image/png", "--watch", Lumen.home + "/.local/bin/lumen-do", "clip-picture"]
        stdout: SplitParser {
            onRead: f => {
                const w = Hyprland.activeToplevel; if (!/^\/.*\/lumen-clips\/\w+\.png$/.test(f)) return;
                if (Rules.secret("x", w?.wayland?.appId ?? "", w?.title ?? "")) { Quickshell.execDetached(["rm", "-f", "--", f]); return }
                const had = root.pictures.find(p => p.file === f), all = [{ file: f, text: had?.text ?? "", at: Date.now() }, ...root.pictures.filter(p => p !== had)];
                root.pictures = all; for (const p of all.slice(20)) root.drop(p);
                if (!had) { root.unread = [...root.unread, f]; root.readNext() }
            }
        }
    }
    property var unread: []
    function readNext() { if (reader.running || !unread.length) return; reader.file = unread[0]; unread = unread.slice(1); reader.running = true }
    Process {
        id: reader
        property string file
        command: [Lumen.home + "/.local/bin/lumen-tools", "read", file]
        stdout: StdioCollector { id: said }
        onExited: { let t = ""; try { t = JSON.parse(said.text).text ?? "" } catch (e) {} root.pictures = root.pictures.map(p => p.file === file ? Object.assign({}, p, { text: t }) : p); Qt.callLater(root.readNext) }
    }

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
