pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

// Extras: downloads and installations, for a line on the island. Only what somebody really says:
//   apps that tell the desktop how far they are (the same message that draws a bar on a dock's icon),
//   files in Downloads that are still growing: how big they'll be isn't known, so the line is a piece that moves on with them,
//   and pacman's log. For a whole system update it's counted what's to do, for anything else the piece moves on with each package.
Singleton {
    id: l
    readonly property bool downs: Extras.on("downline")
    readonly property bool installs: Extras.on("instline")
    readonly property bool on: downs && down !== null || installs && install !== null
    property var told: ({})          // app → { value, install, at }
    property var growing: null       // { size, step }
    property var pac: null           // { done, of }
    readonly property var down: { const a = Object.values(told).filter(t => !t.install); return a.length ? { value: a.reduce((s, t) => s + t.value, 0) / a.length, step: 0 } : growing ? { value: -1, step: growing.step } : null }
    readonly property var install: { const a = Object.values(told).find(t => t.install); return pac ? { value: pac.of > 0 ? Math.min(0.98, pac.done / pac.of) : -1, step: pac.done } : a ? { value: a.value, step: 0 } : Updates.installing ? { value: -1, step: 0 } : null }

    // ---------- apps that say it ----------
    Process {
        running: l.downs || l.installs
        command: ["busctl", "--user", "--json=short", "--match=type='signal',interface='com.canonical.Unity.LauncherEntry',member='Update'", "monitor"]
        environment: ({ DBUS_SESSION_BUS_ADDRESS: Quickshell.env("DBUS_SESSION_BUS_ADDRESS") })
        stdout: SplitParser {
            onRead: line => {
                let j; try { j = JSON.parse(line) } catch (e) { return }
                const p = j?.payload?.data; if (!Array.isArray(p) || typeof p[0] !== "string" || typeof p[1] !== "object") return;
                const who = p[0].slice(0, 200), was = l.told[who], see = p[1]["progress-visible"]?.data, v = p[1].progress?.data, o = Object.assign({}, l.told);
                const value = typeof v === "number" && isFinite(v) ? Math.max(0, Math.min(1, v)) : was?.value ?? 0;
                if (see === false || (see === undefined && !was) || value >= 1 || (!was && Object.keys(o).length > 20)) { if (!was) return; delete o[who] }
                else o[who] = { value: value, install: /discover|software|packagekit|pamac|store|installer/i.test(who), at: Date.now() };
                l.told = o;
            }
        }
    }
    // an app that went away without saying so
    Timer { interval: 60000; repeat: true; running: Object.keys(l.told).length > 0; onTriggered: { const o = {}; for (const k in l.told) if (Date.now() - l.told[k].at < 300000) o[k] = l.told[k]; l.told = o } }

    // ---------- files that are still coming ----------
    FolderListModel { id: folder; folder: l.downs ? Downloads.url : ""; showDirs: false; nameFilters: ["*.part", "*.crdownload", "*.download", "*.partial", "*.aria2"]; onCountChanged: look.go() }
    Timer { id: look; interval: 1500; repeat: true; running: l.downs && folder.count > 0; onTriggered: go(); property int still: 0
        function go() {
            if (!l.downs || folder.status !== FolderListModel.Ready || !folder.count) { l.growing = null; return }
            const f = []; for (let i = 0; i < Math.min(folder.count, 30); i++) f.push(folder.get(i, "filePath"));
            if (!size.running) { size.command = ["stat", "-c", "%s", "--"].concat(f); size.running = true }
        }
    }
    Process {
        id: size
        stdout: StdioCollector { id: sizes }
        onExited: {
            const n = sizes.text.trim().split("\n").reduce((a, b) => a + (Number(b) || 0), 0), g = l.growing;
            if (!folder.count) l.growing = null;
            else if (!g) l.growing = { size: n, step: 0, still: 0 };
            else if (n !== g.size) l.growing = { size: n, step: g.step + 1, still: 0 };
            else if (g.still < 40) l.growing = Object.assign({}, g, { still: g.still + 1 });
        }
    }

    // ---------- pacman ----------
    Process {
        running: l.installs
        command: ["tail", "-n0", "-F", Quickshell.env("LUMEN_PACLOG") || "/var/log/pacman.log"]
        stdout: SplitParser {
            onRead: line => {
                if (/starting full system upgrade/.test(line)) { count.running = true; return }
                if (/\[ALPM\] transaction started/.test(line)) { l.pac = { done: 0, of: count.found }; count.found = 0; gone.restart() }
                else if (/\[ALPM\] transaction (completed|interrupted|failed)/.test(line)) l.pac = null;
                else if (l.pac && /\[ALPM\] (installed|upgraded|reinstalled|downgraded|removed) /.test(line)) { l.pac = { done: l.pac.done + 1, of: l.pac.of }; gone.restart() }
            }
        }
        onRunningChanged: if (!running) l.pac = null
    }
    Process { id: count; property int found: 0; command: ["pacman", "-Quq"]; stdout: StdioCollector { onStreamFinished: count.found = text.trim() ? text.trim().split("\n").length : 0 } }
    Timer { id: gone; interval: 900000; onTriggered: l.pac = null }      // it was killed
}
