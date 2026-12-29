pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "TimeRules.js" as Rules

// How long each app was in front today. Only the app's name is kept, never what's in the window, in ~/.config/lumen/screentime.json.
// extras/ScreenTime.qml does the counting, extras/ScreenWeek.qml shows it.
Singleton {
    id: root
    property var all: ({ days: {}, limits: {} })
    property bool loaded: false
    property bool idle: false
    readonly property bool counting: Extras.on("screentime") && loaded && !idle && !Sys.locked
    property real at: 0
    function tick() {
        const now = Date.now(), gone = Math.round((now - at) / 1000); at = now;
        if (gone < 1 || gone > 30) return;             // it slept in between
        const id = Hidden.app(Hyprland.activeToplevel); if (!id) return;
        const day = Rules.day(new Date()), was = all.days[day]?.[id] ?? 0;
        all = Rules.add(all, day, id, gone); if (!save.running) save.start();
        const limit = (all.limits[id] ?? 0) * 60;
        if (limit && was < limit && was + gone >= limit) Quickshell.execDetached(["notify-send", "-a", "Screen time", name(id), Rules.long(limit) + " today, as long as you wanted"]);
    }
    function name(id) { return DesktopEntries.heuristicLookup(id)?.name || id.split(".").pop().replace(/^./, c => c.toUpperCase()) }
    function setLimit(id, min) { const l = Object.assign({}, all.limits); if (min) l[id] = min; else delete l[id]; all = { days: all.days, limits: l }; write() }
    function forget() { all = { days: {}, limits: all.limits }; write() }
    function write() { save.stop(); file.setText(JSON.stringify(all) + "\n") }
    onCountingChanged: { at = Date.now(); if (!counting && save.running) write() }
    Timer { interval: 5000; repeat: true; running: root.counting; onTriggered: root.tick() }
    Connections { target: Hyprland; enabled: root.counting; function onRawEvent(e) { if (e.name === "activewindowv2") root.tick() } }
    Timer { id: save; interval: 60000; onTriggered: root.write() }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/screentime.json"; printErrors: false; blockLoading: true
        onLoaded: { if (root.loaded) return; try { root.all = Rules.cleanTimes(JSON.parse(text())) } catch (e) { console.warn("lumen: bad screentime.json", e) } root.loaded = true }
        onLoadFailed: root.loaded = true
    }
}
