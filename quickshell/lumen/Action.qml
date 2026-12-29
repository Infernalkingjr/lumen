pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "ActionRules.js" as Rules

// The action button: a key of your choice that does one thing with a tap and another when it's held. Off until a key is picked.
Singleton {
    id: root
    readonly property var list: Rules.LIST
    readonly property string key: Prefs.actionKey
    readonly property string keyName: Rules.name(key)
    property bool picking: false             // Settings waits for a new key, so the old one lets go
    property real held: 0                    // 0 to 1, how far a hold is
    // what the island shows for a moment
    property string icon: ""
    property string text: ""

    // ---------- the key ----------
    readonly property string lua: key && !picking ? `hl.unbind("${key}") hl.bind("${key}", hl.dsp.global("lumen:action"), { description = "Action button" })` : ""
    property bool sent: false
    onLuaChanged: if (sent) { sent = false; Quickshell.execDetached(["hyprctl", "reload"]) } else bind()     // reloading brings back what the key did before
    Component.onCompleted: bind()
    function bind() { sent = lua !== ""; if (lua) Quickshell.execDetached(["hyprctl", "eval", lua]) }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") root.bind() } }
    GlobalShortcut { appid: "lumen"; name: "action"; description: "Action button"; onPressed: root.down(); onReleased: root.up() }

    // without something for a hold there's nothing to wait for
    function down() { if (!Prefs.actionHold) { act(Prefs.actionTap); return } fill.restart() }
    function up() { if (!fill.running) return; fill.stop(); held = 0; act(Prefs.actionTap) }
    NumberAnimation { id: fill; target: root; property: "held"; from: 0; to: 1; duration: Rules.HOLD; onFinished: { root.held = 0; root.act(Prefs.actionHold) } }

    // ---------- what it does ----------
    signal asked(string what)        // something an extra does
    function show(i, t) { icon = i; text = t; Lumen.osdRequested("action") }
    function tool(args) { Lumen.close(); Quickshell.execDetached([Sys.helper].concat(args)) }
    function app(id) { return DesktopEntries.applications.values.find(e => e.id === id) ?? null }
    // from the launcher: first it closes, so the window underneath is the one that's meant
    function later(what) { Lumen.close(); wait.what = what; wait.restart() }
    Timer { id: wait; property string what; interval: 260; onTriggered: root.act(what) }
    function act(what) {
        const p = Rules.part(what);
        switch (p.id) {
        case "": Lumen.openSettings("action"); break;
        case "app": {
            const e = app(p.arg); if (!e) { show("apps", p.arg ? "That app isn't here" : "No app picked"); break }
            const open = Hyprland.toplevels.values.filter(t => Hidden.entry(t)?.id === e.id);
            Lumen.close(); if (open.length) Hidden.go(open[0]); else Picks.run(e);
            show("apps", e.name); break;
        }
        case "scene": if (/^error/.test(Scenes.command("use", p.arg, ""))) show("layers", p.arg ? "That scene isn't here" : "No scene picked"); break;
        case "shot": tool(["snap"]); break;
        case "draw": Draw.start(); break;
        case "record": Sys.toggleRecording(); break;
        case "replay": if (!Extras.perform("replay", "save")) show("replay", "Turn it on in Extras first"); break;
        case "focus": if (Focus.on) { Focus.stop(); show("timer_off", "Focus stopped") } else { Focus.start(25); show("timer", "Focus, 25 minutes") } break;
        case "mute": { const m = !Sys.muted; show(m ? "volume_off" : "volume_up", m ? "Muted" : "Sound on"); Sys.toggleMute(); break }
        case "mic": if (!Sys.hasMic) show("mic_off", "No microphone"); else { const m = !Sys.micMuted; Sys.toggleMicMute(); show(m ? "mic_off" : "mic", m ? "Microphone muted" : "Microphone on") } break;
        case "dnd": Lumen.dnd = !Lumen.dnd; show(Lumen.dnd ? "notifications_off" : "notifications", Lumen.dnd ? "Do not disturb" : "Notifications on"); break;
        case "ask": Lumen.toggle("ask"); break;
        case "forum": Lumen.toggle("forum"); break;
        case "board": Quickshell.execDetached(["xdg-open", "https://excalidraw.com"]); show("gesture", "Drawing board"); break;
        case "launcher": case "overview": case "control": case "scenes": if (p.id === "launcher") Lumen.openLauncher(""); else Lumen.toggle(p.id); break;
        case "lock": Lumen.lock(); break;
        case "hide": Hidden.hideActive(); break;
        case "close": Lumen.dispatch("hl.dsp.window.close()"); break;
        case "full": Lumen.dispatch('hl.dsp.window.fullscreen({ mode = "fullscreen" })'); break;
        case "next": case "prev": Lumen.dispatch(`hl.dsp.focus({ workspace = "m${p.id === "next" ? "+" : "-"}1" })`); break;
        case "run": if (p.arg.trim()) { Lumen.exec(p.arg); show("terminal", p.arg.trim()) } else show("terminal", "No command yet"); break;
        default: asked(p.id);
        }
    }
}
