import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// What the lock screen shows more of. hyprlock is still the lock, with its own password check: `lumen lock refresh` gives it a few more
// labels (see lock_extras there), and this only keeps the small files they show, in ~/.cache/lumen/lock.
Scope {
    id: root
    readonly property string dir: Quickshell.env("HOME") + "/.cache/lumen/lock"
    // hyprlock reads its labels as markup, and a song can be called anything
    function plain(s) { return String(s).replace(/[\x00-\x1f]+/g, " ").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").slice(0, 400) || " " }
    function short(s, n) { return s.length > n ? s.slice(0, n - 1).trim() + "…" : s }
    function opt(k) { return Extras.opt("lockscreen", k) }
    // a song that was paused on the lock screen stays there, or nobody could go on with it
    property bool held: false
    readonly property bool shown: Play.shown || Play.has && held
    function hold() { if (Play.playing) held = true; else if (!Sys.locked) held = false }
    Connections { target: Play; function onPlayingChanged() { root.hold() } }
    Connections { target: Sys; function onLockedChanged() { root.hold() } }
    component Line: Scope {
        id: line
        required property string name
        property string text
        property bool up: false
        onTextChanged: if (up) file.setText(root.plain(text) + "\n")
        Component.onCompleted: { up = true; file.setText(root.plain(text) + "\n") }
        FileView { id: file; path: root.dir + "/" + line.name; printErrors: false; preload: false }
    }
    readonly property int waiting: Notifs.history.length
    Line { name: "info"; text: [root.opt("weather") && Weather.ready ? Weather.temp + " " + Weather.sky : "", root.opt("count") && root.waiting ? root.waiting + (root.waiting === 1 ? " notification" : " notifications") : ""].filter(x => x).join("   ·   ") }
    Line { name: "message"; text: root.opt("message") }
    Line { name: "song"; text: root.shown ? root.short(Play.title + (Play.artist ? "  ·  " + Play.artist : ""), 80) : "" }
    Line { name: "words"; text: Sys.locked && Play.playing ? root.short(Lyrics.line, 90) : "" }
    Line { name: "previous"; text: root.shown ? "skip_previous" : "" }
    Line { name: "toggle"; text: !root.shown ? "" : Play.playing ? "pause" : "play_arrow" }
    Line { name: "next"; text: root.shown ? "skip_next" : "" }

    IpcHandler {
        target: "lock"
        function previous(): void { if (root.shown) Play.previous() }
        function toggle(): void { if (root.shown) Play.toggle() }
        function next(): void { if (root.shown) Play.next() }
    }

    // the cover, small and as a file of its own, and `back` with where it is. Without one hyprlock shows the wallpaper
    readonly property string art: root.opt("cover") && root.shown ? Play.art : ""
    onArtChanged: soon.restart()
    Component.onCompleted: { hold(); soon.restart() }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", dir + "/back"])
    Timer { id: soon; interval: 500; onTriggered: { if (get.running) { restart(); return } get.command = ["sh", "-c", get.script, "sh", root.art.startsWith("file://") ? decodeURIComponent(root.art.slice(7)) : root.art, root.dir]; get.running = true } }
    Process {
        id: get
        readonly property string script: `
            mkdir -p "$2" && cd "$2" || exit; t=$(mktemp -d) || exit; trap 'rm -rf "$t"' EXIT
            case $1 in "") rm -f back; exit ;; https://*|http://*) curl -sfL --proto =http,https --max-filesize 8000000 --max-time 15 -o "$t/in" -- "$1" ;; /*) [ "$(stat -Lc %s -- "$1")" -le 20000000 ] && cat -- "$1" > "$t/in" ;; esac
            case $(file -b --mime-type "$t/in") in image/png|image/jpeg|image/webp) ;; *) rm -f back; exit ;; esac
            new=cover-$(date +%s%N).png; magick "$t/in[0]" -resize 640x640 -strip "png:$t/out" && mv "$t/out" "$new" && echo "$PWD/$new" > "$t/back" && mv "$t/back" back || rm -f back
            for f in cover-*.png; do [ "$f" = "$new" ] || rm -f "$f"; done`
    }
}
