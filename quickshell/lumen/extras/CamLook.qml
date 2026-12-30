import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Your camera with a look, as a second camera calls can pick. ffmpeg does it, and only between start and stop. The sign is on the island all that time
Scope {
    id: root
    readonly property var looks: ({ mirror: "hflip", warm: "eq=saturation=1.15:gamma_r=1.08:gamma_b=0.92", grey: "hue=s=0,eq=contrast=1.1", soft: "gblur=sigma=1.6,eq=brightness=0.03", near: "crop=iw/1.4:ih/1.4", blocks: "scale=iw/14:ih/14,scale=iw*14:ih*14:flags=neighbor", hidden: "gblur=sigma=26" })
    readonly property string look: Extras.opt("camlook", "look")
    property bool on: false
    property string why: ""
    onOnChanged: Extras.dot("camlook", on ? { icon: "photo_camera_front", tone: "red", what: "go" } : null)
    onLookChanged: if (cam.running) { on = false; cam.running = false; again.restart() }
    Timer { id: again; interval: 900; onTriggered: root.go() }
    function go() { if (cam.running) { on = false; cam.running = false } else if (!Sys.locked) open_.when(() => { root.why = ""; cam.running = true }) }
    // never started at a locked screen, and off when it locks
    Open { id: open_ }
    Open { id: watch }
    function stop() { if (cam.running) { on = false; cam.running = false } }
    Timer { interval: 1500; repeat: true; running: cam.running; onTriggered: watch.when(() => {}, () => root.stop()) }
    Connections { target: Sys; function onLockedChanged() { if (Sys.locked) root.stop() } }
    Connections { target: Extras; function onAct(id) { if (id === "camlook") root.go() } }
    Process {
        id: cam
        // the first real camera that gives pictures, and the first made-up one
        command: ["sh", "-c", `s=\${LUMEN_VIDEO:-/sys/class/video4linux}; from= to=
for d in $(ls "$s" 2>/dev/null | sort -V); do case $(readlink -f "$s/$d") in */virtual/*) [ -n "$to" ] || to=$d ;; *) [ -n "$from" ] || [ "$(cat "$s/$d/index" 2>/dev/null || echo 0)" != 0 ] || from=$d ;; esac; done
[ -n "$from" ] || { echo none; exit 3; }; [ -n "$to" ] || { echo loop; exit 3; }
echo "on $to"; exec ffmpeg -v error -nostdin -f v4l2 -i "/dev/$from" -vf "$1,scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p" -f v4l2 "/dev/$to"`, "sh", root.looks[root.look]]
        stdout: SplitParser { onRead: l => { if (l.startsWith("on ")) { root.on = true; Action.show("photo_camera_front", "Pick the second camera in your call") } else root.why = l } }
        onExited: code => {
            const was = root.on; root.on = false;
            if (root.why) Notifs.note({ key: "camlook", icon: "no_photography", title: root.why === "none" ? "There's no camera here" : "There's no second camera yet", text: root.why === "none" ? "" : "That takes the v4l2loopback package, and starting it once", seconds: 10 });
            else if (was && code !== 0) Notifs.note({ key: "camlook", icon: "no_photography", title: "The camera is busy", text: "Close what's using it, or its second camera, and start this first", seconds: 10 });
        }
    }
    Component.onDestruction: Extras.dot("camlook", null)
}
