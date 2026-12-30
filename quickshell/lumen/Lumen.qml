pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Shared state: which panel is open, the wallpaper, the theme list.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string bin: home + "/.local/bin/lumen"
    readonly property string wallDir: home + "/Pictures/Wallpapers"
    readonly property string thumbDir: home + "/.cache/lumen/thumbs"

    property string panel: ""          // launcher | studio | control | power | overview | scenes | ask | forum | zen | switcher | whatsnew | welcome | ""
    property string launcherStart: ""  // what the launcher opens with: ";" clipboard, ":" emoji
    property string launcherMenu: ""   // or a short list instead of apps: capture | record | share | reminder | task | project | focus
    property string studioTab: "themes" // themes | walls | widgets | discover | apps | settings | keys
    property string settingsGroup: "look" // look | style | fonts | island | notifs | desktop | system
    // the Settings window, and the page it's on: one of Studio's or Settings' groups, or the computer's
    property bool settingsOpen: false
    property string settingsPage: "look"
    property string settingsFind: ""
    property string settingsWant: ""    // what its search starts with
    function openSettings(page, words) { close(); if (page) settingsPage = page; settingsFind = ""; settingsWant = words ?? ""; if (settingsOpen) settingsRaise(); settingsOpen = true }
    signal settingsRaise()
    property string wallpaper: ""
    property string themeId: ""
    property var themes: []
    property string cursorId: "lumen"
    property string lockId: "clock"   // simple | clock
    property var cursors: []
    property bool dnd: false
    property bool islandHidden: false
    property int thumbsVersion: 0
    signal osdRequested(string kind)

    function toggle(p) { panel = panel === p ? "" : p }
    property string controlPage: ""    // what the control centre opens on: wifi | bluetooth | sound
    function openControl(page) { if (panel === "control") { panel = ""; if (!page) return } controlPage = page; panel = "control" }
    function openStudio(tab) {            // "settings/fonts" is a part of the settings
        const at = tab.split("/"); tab = at[0];
        if (at[1]) { if (panel === "studio" && settingsGroup !== at[1]) panel = ""; settingsGroup = at[1] }
        if (panel === "studio" && studioTab === tab) { panel = ""; return }
        studioTab = tab; panel = "studio";
    }
    function close() { panel = "" }
    function openLauncher(start) { launch(start, "") }
    function openMenu(name) { if (["capture", "record", "share", "reminder", "task", "project", "focus"].includes(name)) launch("", name) }
    function launch(start, menu) {
        if (panel === "launcher" && launcherStart === start && launcherMenu === menu) { panel = ""; return }
        panel = ""; launcherStart = start; launcherMenu = menu; panel = "launcher";
    }
    function lumen(args) { Quickshell.execDetached([bin].concat(args)) }
    // one at a time: two at once could finish in the wrong order
    property string nextTheme: ""
    function setTheme(id) { themeId = id; if (themeSetter.running) { nextTheme = id; return } themeSetter.command = [bin, "theme", "set", id]; themeSetter.running = true }
    Process { id: themeSetter; onExited: { const id = root.nextTheme; root.nextTheme = ""; if (id) Qt.callLater(() => root.setTheme(id)) } }
    function setLock(id) { lockId = id; lumen(["lock", "set", id]) }
    function listThemes() { if (themeProc.running) themeProc.again = true; else themeProc.running = true }
    // themes from and for friends. note(text, bad) says how it went
    signal themeNote(string text, bool bad)
    function addTheme() { if (!sharing.running) { sharing.command = [bin, "theme", "add", "paste"]; sharing.running = true } }
    function shareTheme(id) { if (!sharing.running) { sharing.command = [bin, "theme", "share", id]; sharing.running = true } }
    function removeTheme(id) { if (!sharing.running) { sharing.command = [bin, "theme", "rm", id]; sharing.running = true } }
    Process {
        id: sharing
        stdout: StdioCollector { id: sharingOut }
        stderr: StdioCollector { id: sharingErr }
        onExited: code => {
            const what = command[2];
            if (code !== 0) { root.themeNote(sharingErr.text.trim().split("\n").pop().replace(/^lumen: /, "").replace(/^./, c => c.toUpperCase()), true); return }
            if (what === "share") { root.themeNote("Copied, so you can paste it to a friend. It's in Downloads too", false); return }
            root.listThemes();
            if (what === "add") { root.setTheme(sharingOut.text.trim()); root.themeNote("Added", false) }
        }
    }
    function setCursor(id) { cursorId = id; lumen(["cursor", "set", id]) }
    function setWallpaper(path) { wallpaper = path; lumen(["wall", "set", path]) }
    function exec(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
    function dispatch(lua) { Hyprland.dispatch(lua) }
    function lock() { const open = panel !== ""; close(); locking.interval = open ? 350 : 1; locking.restart() }      // the panel is gone by then
    Timer { id: locking; onTriggered: root.exec("~/.local/bin/lumen-lock || pidof hyprlock || hyprlock") }
    // Close first and dispatch a moment later: as the panel gives the keyboard back,
    // Hyprland refocuses the old window, which would undo a workspace switch.
    function closeThen(lua) { close(); later.lua = lua; later.restart() }
    Timer { id: later; property string lua; interval: 100; onTriggered: root.dispatch(lua) }
    function thumb(path) {
        const name = path.split("/").pop();
        return "file://" + thumbDir + "/" + name + ".jpg";
    }
    function wallKind(path) {
        const p = (path || "").toLowerCase();
        if (p.endsWith(".live.png")) return "live";
        if (p.endsWith(".gif")) return "gif";
        if (/\.(mp4|webm|mkv|mov|m4v)$/.test(p)) return "video";
        return "image";
    }
    function makeThumbs() { thumbProc.running = true }
    function focusedScreen() {
        const mon = Hyprland.focusedMonitor;
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++)
            if (mon && list[i].name === mon.name) return list[i];
        return list[0];
    }

    FileView {
        path: root.home + "/.config/lumen/state.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const s = JSON.parse(text());
                root.wallpaper = s.wallpaper ?? "";
                if (!root.nextTheme) root.themeId = s.theme ?? "";
                root.cursorId = s.cursor ?? "lumen";
                root.lockId = s.lock ?? "clock";
            } catch (e) {}
        }
    }
    // Material You previews change with the wallpaper: re-list themes when they do.
    FileView {
        path: root.home + "/.config/lumen/dynamic-preview.json"
        watchChanges: true
        onFileChanged: { reload(); themeProc.running = true }
    }
    Process {
        id: themeProc
        property bool again: false
        onExited: if (again) { again = false; Qt.callLater(() => themeProc.running = true) }
        running: true
        command: [root.bin, "theme", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.themes = JSON.parse(text) } catch (e) {} }
        }
    }
    // Cursor previews are drawn in the theme's colours: redraw them when it changes.
    FileView {
        path: root.home + "/.config/lumen/current-theme.json"
        watchChanges: true
        onFileChanged: { reload(); cursorProc.running = true }
    }
    Process {
        id: cursorProc
        running: true
        command: [root.bin, "cursor", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.cursors = JSON.parse(text) } catch (e) {} }
        }
    }
    // Small JPEG previews for the wallpaper grid (big PNGs are slow to decode).
    readonly property var thumbCommand: ["bash", "-c", "mkdir -p \"$2\"; for f in \"$1\"/*; do case \"${f,,}\" in *.jpg|*.jpeg|*.png|*.webp|*.bmp|*.gif) t=\"$2/${f##*/}.jpg\"; [ -e \"$t\" ] || magick \"$f[0]\" -thumbnail 480x270^ -gravity center -extent 480x270 -quality 85 \"$t\";; *.mp4|*.webm|*.mkv|*.mov|*.m4v) t=\"$2/${f##*/}.jpg\"; [ -e \"$t\" ] || ffmpeg -loglevel error -y -ss 1 -i \"$f\" -frames:v 1 -vf \"scale=480:270:force_original_aspect_ratio=increase,crop=480:270\" -q:v 3 \"$t\" </dev/null;; esac; done", "thumbs"]      // and then from where, and where to
    Process {
        id: thumbProc
        command: [...root.thumbCommand, root.wallDir, root.thumbDir]
        onExited: root.thumbsVersion++
    }
    Component.onCompleted: makeThumbs()
}
