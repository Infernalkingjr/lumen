import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// One of your own photos as the wallpaper, another one every day. The wallpaper from before comes back when it's switched off
Scope {
    id: p
    readonly property string folder: Extras.opt("photoday", "folder").trim().replace(/^~(?=\/|$)/, Lumen.home)
    property string day: ""          // the day the one that's on is for
    property string from: ""         // the folder it's from
    property string mine: ""         // what they had before
    property string ours: ""
    property var seen: []            // the ones from the last weeks
    property var left: []
    property bool read: false
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    SystemClock { id: clock; precision: SystemClock.Hours }
    function note() { kept.keep({ day: day, from: from, mine: mine, ours: ours, seen: seen }) }
    function look() { if (read && folder.startsWith("/") && (day !== today || from !== folder) && !list.running && !check.running) list.running = true }
    onTodayChanged: look()
    onFolderChanged: look()
    Kept { id: kept; name: "photoday"; onRead: t => { const j = JSON.parse(t); for (const k of ["day", "from", "mine", "ours"]) if (typeof j?.[k] === "string") p[k] = j[k]; if (Array.isArray(j?.seen)) p.seen = j.seen.filter(s => typeof s === "string") } }
    Timer { interval: 1500; running: true; onTriggered: { p.read = true; p.look() } }
    Process {
        id: list
        command: ["find", "-L", p.folder, "-maxdepth", "4", "-type", "f", "-size", "+60k", "-not", "-path", "*/.*", "-not", "-path", Lumen.wallDir + "/*", "-not", "-ipath", "*screenshot*", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-print0"]
        stdout: StdioCollector { onStreamFinished: {
            const all = text.split("\0").filter(f => f).slice(0, 20000), fresh = all.filter(f => !p.seen.includes(f)), l = fresh.length ? fresh : all;
            for (let i = l.length - 1; i > 0; i--) { const k = Math.floor(Math.random() * (i + 1)); [l[i], l[k]] = [l[k], l[i]] }
            p.left = l.slice(0, 30); p.next();
        } }
    }
    function next() { if (!left.length) { day = today; from = folder; note(); return } check.file = left[0]; left = left.slice(1); check.running = true }
    // only real pictures, lying down, and big enough. Lumen's wallpaper doesn't turn a picture a camera held on its side
    Process {
        id: check
        property string file
        command: ["sh", "-c", 'timeout 5 "$HOME/.local/bin/lumen-do" picture "$1" || exit 1; case $(file -bL --mime-type -- "$1") in image/jpeg) k=jpeg;; image/png) k=png;; image/webp) k=webp;; *) exit 1;; esac; timeout 10 magick identify -limit memory 512MiB -ping -format "%w %h %[orientation]\\n" "$k:-" < "$1" | { read -r w h o; [ "${w:-0}" -ge 1200 ] && [ "$w" -gt "$h" ] && case $o in Undefined|TopLeft|"") ;; *) false;; esac; }', "sh", file]
        onExited: code => {
            if (code !== 0) { p.next(); return }
            if (!p.mine || Lumen.wallpaper !== p.ours) p.mine = Lumen.wallpaper;
            p.ours = file; p.day = p.today; p.from = p.folder; p.seen = [...p.seen, file].slice(-60); p.note(); Lumen.setWallpaper(file);
        }
    }
    Component.onDestruction: if (Extras.loaded && !Extras.on("photoday")) { if (mine && Lumen.wallpaper === ours) Lumen.setWallpaper(mine); mine = ""; ours = ""; day = ""; note() }
}
