import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Your day in a minute: a picture of the screen every few seconds, and a video of them when you stop. Never of the lock screen,
// and the pictures are gone once the video is there. Goes on after a restart
Scope {
    id: root
    readonly property string dir: Lumen.home + "/.cache/lumen/timelapse"
    property int count: 0
    property bool going: false
    property bool making: false
    function sign() { Extras.dot("timelapse", going || making ? { icon: making ? "movie" : "timelapse", tone: "red", what: making ? "" : "stop" } : null) }
    onGoingChanged: sign()
    onMakingChanged: sign()
    Component.onDestruction: Extras.dot("timelapse", null)
    Process { running: true; command: ["sh", "-c", 'ls "$1" 2>/dev/null | grep -c "\\.jpg$"', "sh", root.dir]; stdout: StdioCollector { onStreamFinished: { const n = parseInt(text) || 0; if (n && !root.going) { root.count = n; root.going = true } } } }
    Connections {
        target: Extras
        function onAct(id, what) {
            if (id !== "timelapse" || root.making) return;
            if (!root.going && what === "stop") { Action.show("timelapse", "It isn't running"); return }
            if (!root.going) { root.count = 0; root.going = true; Action.show("timelapse", "Started. The red sign stops it"); return }
            root.going = false; if (root.count < 10) { clean.running = true; Action.show("timelapse", "Too short for a video"); return }
            root.making = true; Action.show("movie", "Making the video");
        }
    }
    Timer { interval: Extras.opt("timelapse", "every") * 1000; repeat: true; running: root.going && !Sys.locked; triggeredOnStart: true; onTriggered: if (!snap.running) snap.running = true }
    Process {
        id: snap
        command: ["sh", "-c", 'umask 077; mkdir -p "$1"; [ "$(df -Pk "$1" | awk "NR==2 {print \\$4}")" -gt 1000000 ] || exit 9; f=$(printf "%s/%07d" "$1" "$2"); grim -o "$3" -s "$4" -t jpeg -q 82 "$f.part" && mv "$f.part" "$f.jpg"', "sh", root.dir, String(root.count), Lumen.focusedScreen()?.name ?? "", String(Extras.opt("timelapse", "size"))]
        onExited: code => { if (code === 0) root.count++; else if (code === 9) { root.going = false; root.making = root.count >= 10; Action.show("timelapse", "The disk is nearly full, so it stopped") } }
    }
    Process {
        running: root.making
        // screens can change in between, so every picture is fitted into the first one's size
        command: ["sh", "-c", 'd=$1; out=$2; mkdir -p "${out%/*}"; s=$(magick identify -format "%w %h" "$d/$(ls "$d" | grep "\\.jpg$" | head -1)"); w=$(( ${s% *} / 2 * 2 )); h=$(( ${s#* } / 2 * 2 )); nice ffmpeg -nostdin -v error -y -framerate 30 -pattern_type glob -i "$d/*.jpg" -vf "scale=$w:$h:force_original_aspect_ratio=decrease,pad=$w:$h:(ow-iw)/2:(oh-ih)/2" -c:v libx264 -preset fast -crf 21 -pix_fmt yuv420p -movflags +faststart "$out.part.mp4" && mv "$out.part.mp4" "$out"', "sh", root.dir, file]
        readonly property string file: Lumen.home + "/Videos/Timelapses/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm") + ".mp4"
        property string made
        onStarted: made = command[5]
        onExited: code => {
            const f = made; root.making = false;
            if (code !== 0) { Action.show("timelapse", "The video didn't work. The pictures are still there"); return }
            clean.running = true; Notifs.note({ app: "Lumen", icon: "timelapse", title: "Your timelapse is ready", text: (root.count < 45 ? "1 second" : Math.round(root.count / 30) + " seconds") + ", in Videos/Timelapses", actions: [{ label: "Watch", run: () => Quickshell.execDetached(["xdg-open", f]) }] });
        }
    }
    Process { id: clean; command: ["sh", "-c", 'rm -f -- "$1"/[0-9]*.jpg "$1"/[0-9]*.part; rmdir "$1"', "sh", root.dir] }
}
