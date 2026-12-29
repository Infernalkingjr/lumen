pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "extras/IslandRules.js" as Rules

// Which apps have the camera on, or see the screen. Only awake while an extra asks (the camera dot, quiet while sharing).
// Through Pipewire it costs nothing: it says so itself. Apps that open the camera directly are looked for in /proc, but
// only when the camera's driver says it's open: that's one tiny file every 3 seconds.
Singleton {
    id: root
    readonly property bool on: Extras.on("camdot") || Extras.on("quietshare")
    readonly property string script: Quickshell.shellPath("extras/camera.sh")
    readonly property var camera: names([...from("camera"), ...(open ? direct : [])])
    readonly property var screen: names([...from("screen"), ...(casting ? casts : [])])

    readonly property var links: !on ? [] : Pipewire.linkGroups.values.filter(l => l.source && l.target && !l.source.audio && Rules.source(l.source.name) !== "")
    PwObjectTracker { objects: root.links.map(l => l.target) }
    function from(what) { return links.filter(l => Rules.source(l.source.name) === what).map(l => l.target.properties["application.process.binary"] || l.target.properties["application.name"] || l.target.name) }
    function names(l) { return [...new Set(l.map(name))].filter(n => n).sort() }
    function name(p) {
        const n = Rules.words(p, 30);
        return !n ? "An app" : /^(pipewire|wireplumber)$/.test(n) ? "" : DesktopEntries.heuristicLookup(n)?.name || ({ "gpu-screen-reco": "Screen recorder" })[n] || n[0].toUpperCase() + n.slice(1);
    }

    // ---------- a camera opened directly ----------
    property var drivers: []         // files with how many have it open
    property bool blind: false       // a driver that can't say: look every time
    property bool open: false
    property var direct: []
    Process {
        id: find
        command: ["sh", root.script, "watch"]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n").filter(f => f); root.blind = l.includes("-"); root.drivers = l.filter(f => f !== "-") } }
    }
    Timer { interval: 60000; repeat: true; triggeredOnStart: true; running: root.on; onTriggered: find.running = true }     // one can be plugged in later
    Instantiator {
        id: files
        model: root.on ? root.drivers : []
        FileView { required property string modelData; property bool used: false; path: modelData; printErrors: false; onLoaded: { used = Number(text()) > 0; root.look() } }
    }
    function look() {
        let used = blind; for (let i = 0; i < files.count; i++) used = used || files.objectAt(i)?.used === true;
        if (used) who.running = true; else { open = false; direct = [] }
    }
    Timer { interval: LowPower.on ? 6000 : 3000; repeat: true; running: root.on && (root.drivers.length > 0 || root.blind); onTriggered: { for (let i = 0; i < files.count; i++) files.objectAt(i)?.reload(); if (!files.count) root.look() } }
    Process {
        id: who
        command: ["sh", root.script, "who"]
        stdout: StdioCollector { onStreamFinished: { root.direct = text.trim().split("\n").filter(n => n); root.open = root.direct.length > 0 } }
    }

    // ---------- recorders that don't go through the portal ----------
    // Hyprland says when anything reads the screen, but that's also a screenshot or Lumen's own pictures of windows:
    // it has to go on for a while, and be a program that's known for it
    property int reading: 0
    property bool casting: false
    property var casts: []
    onReadingChanged: if (reading === 0) { casting = false; casts = [] } else if (!casting) wait.restart()
    Timer { id: wait; interval: 2500; onTriggered: if (root.reading > 0) list.running = true }
    Process { id: list; command: ["sh", root.script, "casts"]; stdout: StdioCollector { onStreamFinished: { root.casts = text.trim().split("\n").filter(n => n && !(n === "gpu-screen-reco" && Sys.recording)); root.casting = root.reading > 0 } } }
    Connections {
        target: root.on ? Hyprland : null
        function onRawEvent(e) { if (e.name === "screencast") root.reading = Math.max(0, root.reading + (e.data[0] === "1" ? 1 : -1)) }
    }
}
