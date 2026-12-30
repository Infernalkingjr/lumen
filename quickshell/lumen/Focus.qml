pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "FocusRules.js" as Rules

// The focus timer: counts down in the island, and notifications wait until it's over (see Notifs).
Singleton {
    id: root
    property real total: 0           // seconds, 0 when there's none
    property real left: 0
    property real end: 0             // when it's over, in ms
    property bool paused: false
    readonly property bool on: total > 0
    readonly property bool quiet: on && !paused
    readonly property string clock: Rules.clock(left)
    signal over(bool finished, real min)      // it ended: by itself, or someone stopped it after so many minutes

    function start(min) {
        if (!(min > 0 && min <= Rules.LONGEST)) return;
        total = left = min * 60; paused = false; end = Date.now() + left * 1000; save();
    }
    function pause() { if (!on || paused) return; tick(); if (!on) return; paused = true; save() }
    function resume() { if (!paused) return; end = Date.now() + left * 1000; paused = false; save() }
    function add(min) {
        if (!on || total + min * 60 > (Rules.LONGEST + 60) * 60) return;
        total += min * 60; left += min * 60; end += min * 60000; save();
    }
    function stop() { finish(false) }
    function finish(whole) { const was = on, min = (total - Math.max(0, left)) / 60; total = left = end = 0; paused = false; save(); if (was) over(whole, min) }
    function tick() {
        if (!on || paused) return;
        left = (end - Date.now()) / 1000;
        if (left > 0) return;
        const min = Math.round(total / 60);
        finish(true);                // first, so what waited comes up before this
        Quickshell.execDetached(["notify-send", "-a", "Focus timer", "Time's up", min + (min === 1 ? " minute" : " minutes") + " done. Take a break."]);
        Quickshell.execDetached(["sh", "-c", "f=/usr/share/sounds/freedesktop/stereo/complete.oga; [ -f $f ] && exec pw-play $f"]);
    }
    Timer { interval: 1000; repeat: true; running: root.quiet; onTriggered: root.tick() }

    function save() { file.setText(JSON.stringify(on ? { total: total, left: left, end: end, paused: paused } : {}) + "\n") }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.cache/lumen/focus.json"   // goes on after Lumen restarts
        printErrors: false; blockLoading: true
        property bool read: false
        onLoaded: {
            if (read) return;
            read = true;
            let s = null;
            try { s = Rules.saved(JSON.parse(text()), Date.now()) } catch (e) {}
            if (s && !root.on) { root.end = s.end; root.left = s.left; root.paused = s.paused; root.total = s.total }
        }
        onLoadFailed: read = true
    }
}
