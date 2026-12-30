pragma Singleton
import QtQuick
import Quickshell
import "extras" as Bits

// The kitchen timer (extras/WindTimer.qml winds it up). It's out here so it still rings while the widgets are put away
Singleton {
    id: root
    property real end: 0             // in ms, 0 when it isn't running
    property real left: 0            // seconds
    property bool rang: false
    readonly property bool on: end > 0
    property bool shown: false       // somebody can see it
    function wind(sec) { rang = false; end = sec > 0 ? Date.now() + sec * 1000 : 0; kept.keep({ end: end }); look() }
    function look() {
        left = on ? Math.max(0, (end - Date.now()) / 1000) : 0;
        if (!on || left > 0) { bell.interval = Math.max(50, Math.min(3600000, left * 1000 + 20)); if (on) bell.restart(); else bell.stop(); return }
        const late = Date.now() - end; end = 0; kept.keep({ end: 0 }); if (late > 3600000) return;       // the laptop was off then
        rang = true;
        Quickshell.execDetached(["notify-send", "-a", "Timer", "The timer rang", late > 90000 ? "A while ago" : "Time's up"]);
        Quickshell.execDetached(["sh", "-c", "f=/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga; [ -f $f ] || f=/usr/share/sounds/freedesktop/stereo/complete.oga; [ -f $f ] && exec timeout 8 pw-play $f"]);
    }
    Timer { id: bell; onTriggered: root.look() }
    Timer { interval: root.left < 61 ? 1000 : 5000; repeat: true; running: root.on && root.shown; triggeredOnStart: true; onTriggered: root.look() }
    Bits.Kept { id: kept; name: "timer"; onRead: t => { const e = JSON.parse(t)?.end; if (typeof e === "number" && isFinite(e) && e > 0 && e < Date.now() + 3700000) { root.end = e; root.look() } } }
}
