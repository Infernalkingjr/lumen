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

    property string panel: ""          // launcher | studio | control | power | overview | whatsnew | ""
    property string launcherStart: ""  // what the launcher opens with: ";" clipboard, ":" emoji
    property string launcherMenu: ""   // or a short list instead of apps: capture | record | share | reminder | task | project
    property string studioTab: "themes" // themes | walls | widgets | discover | apps | settings | keys
    property string settingsGroup: "look" // look | island | notifs | desktop | system
    property string wallpaper: ""
    property string themeId: ""
    property var themes: []
    property string cursorId: "lumen"
    property var cursors: []
    property bool dnd: false
    property bool islandHidden: false
    property int thumbsVersion: 0
    signal osdRequested(string kind)

    function toggle(p) { panel = panel === p ? "" : p }
    function openStudio(tab) {
        if (panel === "studio" && studioTab === tab) { panel = ""; return }
        studioTab = tab; panel = "studio";
    }
    function close() { panel = "" }
    function openLauncher(start) { launch(start, "") }
    function openMenu(name) { if (["capture", "record", "share", "reminder", "task", "project"].includes(name)) launch("", name) }
    function launch(start, menu) {
        if (panel === "launcher" && launcherStart === start && launcherMenu === menu) { panel = ""; return }
        panel = ""; launcherStart = start; launcherMenu = menu; panel = "launcher";
    }
    function lumen(args) { Quickshell.execDetached([bin].concat(args)) }
    function setTheme(id) { themeId = id; lumen(["theme", "set", id]) }
    function setCursor(id) { cursorId = id; lumen(["cursor", "set", id]) }
    function setWallpaper(path) { wallpaper = path; lumen(["wall", "set", path]) }
    function exec(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
    function dispatch(lua) { Hyprland.dispatch(lua) }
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
                root.themeId = s.theme ?? "";
                root.cursorId = s.cursor ?? "lumen";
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
    Process {
        id: thumbProc
        command: ["bash", "-c", "mkdir -p \"$2\"; for f in \"$1\"/*; do case \"${f,,}\" in *.jpg|*.jpeg|*.png|*.webp|*.bmp|*.gif) t=\"$2/${f##*/}.jpg\"; [ -e \"$t\" ] || magick \"$f[0]\" -thumbnail 480x270^ -gravity center -extent 480x270 -quality 85 \"$t\";; *.mp4|*.webm|*.mkv|*.mov|*.m4v) t=\"$2/${f##*/}.jpg\"; [ -e \"$t\" ] || ffmpeg -loglevel error -y -ss 1 -i \"$f\" -frames:v 1 -vf \"scale=480:270:force_original_aspect_ratio=increase,crop=480:270\" -q:v 3 \"$t\" </dev/null;; esac; done",
            "thumbs", root.wallDir, root.thumbDir]
        onExited: root.thumbsVersion++
    }
    Component.onCompleted: makeThumbs()
}
