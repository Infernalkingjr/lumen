import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Another photo of yours on Lumen's own lock screen every day. Your wallpaper stays as it is
Scope {
    id: p
    readonly property string folder: Extras.opt("lockphoto", "folder").trim().replace(/^~(?=\/|$)/, Lumen.home)
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    property string got: ""          // the photo for the lock, made smaller
    SystemClock { id: clock; precision: SystemClock.Hours }
    onTodayChanged: soon.restart()
    onFolderChanged: soon.restart()
    Timer { id: soon; interval: 1200; running: true; onTriggered: if (make.running) restart(); else if (p.folder.startsWith("/")) make.running = true }
    // the same one all day: the day and the folder decide which. Only real pictures that are wider than high, and never one from the web
    Process {
        id: make
        command: ["bash", "-c", `
            d="$HOME/.cache/lumen/lock"; umask 077; mkdir -p "$d" && cd "$d" || exit 1; k=$(printf %s "$1 $2" | sha1sum | cut -c1-12); [ -s "photo-$k.jpg" ] && { echo "$d/photo-$k.jpg"; exit; }
            find -L "$1" -maxdepth 4 -type f -size +60k -not -path '*/.*' -not -path "$3/*" -not -ipath '*screenshot*' '(' -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' ')' 2>/dev/null | head -20000 | LC_ALL=C sort -R --random-source=<(yes "$k") | head -40 | while IFS= read -r f; do
                case $(file -bL --mime-type -- "$f") in image/jpeg) t=jpeg ;; image/png) t=png ;; image/webp) t=webp ;; *) continue ;; esac
                s=$(timeout 10 magick identify -format '%w %h' "$t:$f[0]" 2>/dev/null) || continue; [ "\${s% *}" -ge 1200 ] && [ "\${s% *}" -gt "\${s#* }" ] || continue
                timeout 30 magick "$t:$f[0]" -auto-orient -resize '2560x2560>' -strip -quality 88 "jpeg:new-$k" && mv "new-$k" "photo-$k.jpg" && echo "$d/photo-$k.jpg" && break
            done
            for f in photo-*.jpg; do [ "$f" = "photo-$k.jpg" ] || rm -f "$f"; done`, "sh", p.folder, p.today, Lumen.wallDir]
        stdout: StdioCollector { onStreamFinished: p.got = text.trim() }
    }
    LockFile { name: "photo"; text: p.got }
    Component.onDestruction: if (Extras.loaded && !Extras.on("lockphoto")) Quickshell.execDetached(["sh", "-c", 'rm -f "$HOME"/.cache/lumen/lock/photo-*.jpg'])
}
