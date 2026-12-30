pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import "extras/palette.js" as Palette

// What some extras know about the wallpapers: one for each screen, the ones that were put away, and their colours.
// Kept in ~/.config/lumen/walls.json. Only woken up by those extras.
Singleton {
    id: root
    property var screens: ({})       // screen → path
    property var never: []           // file names
    property var hues: ({})          // file name → its place in the rainbow
    readonly property bool sorting: finder.running
    function path(screen) { return Extras.on("wallscreens") ? screens[screen] || Lumen.wallpaper : Lumen.wallpaper }
    function setScreen(screen, path) { const s = Object.assign({}, screens); if (path) s[screen] = path; else delete s[screen]; screens = s; save() }
    function hide(name) { if (!never.includes(name)) never = [...never, name]; save() }
    function show(name) { never = never.filter(n => n !== name); save() }
    function save() { file.setText(JSON.stringify({ screens: screens, never: never }, null, 2) + "\n") }

    // every wallpaper that wasn't put away: [{ filePath, fileName }]
    function list() {
        const out = [];
        for (let i = 0; i < folder.count; i++) { const n = folder.get(i, "fileName"); if (!Extras.on("wallnever") || !never.includes(n)) out.push({ filePath: folder.get(i, "filePath"), fileName: n }) }
        return out;
    }
    function gone() { const out = []; for (let i = 0; i < folder.count; i++) { const n = folder.get(i, "fileName"); if (never.includes(n)) out.push({ filePath: folder.get(i, "filePath"), fileName: n }) } return out }
    function random(still) {
        const l = list().filter(w => w.filePath !== Lumen.wallpaper && (!still || Lumen.wallKind(w.filePath) === "image"));
        if (l.length) Lumen.setWallpaper(l[Math.floor(Math.random() * l.length)].filePath);
    }
    FolderListModel {
        id: folder
        folder: "file://" + Lumen.wallDir; showDirs: false; sortField: FolderListModel.Time
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp", "*.gif", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.m4v", "*.JPG", "*.JPEG", "*.PNG", "*.GIF", "*.MP4", "*.WEBM"]
    }
    readonly property int count: folder.count

    // folders in the folder, for the extra "wallfolders"
    readonly property var subs: { const l = []; for (let i = 0; i < shelves.count; i++) l.push(shelves.get(i, "fileName")); return l }
    property int version: 0          // goes up when there are new small pictures
    FolderListModel { id: shelves; folder: Extras.on("wallfolders") ? "file://" + Lumen.wallDir : ""; showDirs: true; showFiles: false; showDotAndDotDot: false; showHidden: false; sortField: FolderListModel.Name }
    function addSub(name) { name = name.replace(/[\/\x00-\x1f]/g, " ").trim().replace(/^\.+/, ""); if (name && Extras.on("wallfolders")) Quickshell.execDetached(["mkdir", "-p", "--", Lumen.wallDir + "/" + name]) }
    // never over one that's there already. The one that's on stays on
    function move(path, sub) { if (mover.running || !path.startsWith(Lumen.wallDir + "/") || sub && !subs.includes(sub)) return; mover.from = path; mover.to = Lumen.wallDir + "/" + (sub ? sub + "/" : "") + path.split("/").pop(); mover.running = true }
    Process { id: mover; property string from; property string to; command: ["sh", "-c", '[ ! -e "$2" ] && mv -n -T -- "$1" "$2"', "sh", from, to]; onExited: code => { if (code === 0 && Lumen.wallpaper === from) Lumen.setWallpaper(to); if (code === 0) { Lumen.makeThumbs(); root.makeThumbs(to.slice(Lumen.wallDir.length + 1).split("/").slice(0, -1).join("/")) } } }
    function makeThumbs(sub) { if (sub) { thumbs.sub = sub; thumbs.running = true } }
    Process { id: thumbs; property string sub; command: [...Lumen.thumbCommand, Lumen.wallDir + "/" + sub, Lumen.thumbDir + "/" + sub]; onExited: root.version++ }

    // the strongest colour of each small picture (read as a JPEG whatever it's called or holds, so a name or a file can't pick another reader). Grey ones go last, light to dark
    function findHues() { if (!finder.running) finder.running = true }
    Process {
        id: finder
        command: ["sh", "-c", "cd \"$1\" 2>/dev/null || exit 0; for f in *.jpg; do [ -f \"$f\" ] || continue; printf '%s\\t' \"$f\"; timeout 5 magick jpeg:- -resize '24x14!' -depth 8 -colors 5 -format %c histogram:info:- < \"./$f\" 2>/dev/null | tr '\\n' ' '; echo; done", "sh", Lumen.thumbDir]
        stdout: StdioCollector { onStreamFinished: {
            const out = {};
            for (const line of text.split("\n")) {
                const [name, rest] = line.split("\t");
                if (!rest) continue;
                let best = -1, hue = 0, light = 0, all = 0;
                for (const [n, hex] of Palette.histogram(rest)) {
                    const c = Qt.color(hex), much = n * c.hslSaturation * (1 - Math.abs(2 * c.hslLightness - 1));
                    light += n * c.hslLightness; all += n;
                    if (much > best) { best = much; hue = c.hslHue }
                }
                out[name.replace(/\.jpg$/, "")] = best > all * 0.04 ? hue : 2 - light / Math.max(1, all);
            }
            root.hues = out;
        } }
    }
    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/walls.json"
        printErrors: false; blockLoading: true
        onLoaded: {
            try {
                const j = JSON.parse(text()), s = {};
                for (const k in j.screens ?? {}) if (typeof j.screens[k] === "string" && j.screens[k].startsWith("/")) s[k] = j.screens[k];
                root.screens = s; root.never = Array.isArray(j.never) ? j.never.filter(n => typeof n === "string") : [];
            } catch (e) { console.warn("lumen: bad walls.json", e) }
        }
    }
}
