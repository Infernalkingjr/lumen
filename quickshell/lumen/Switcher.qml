pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Alt+Tab, when it's switched on in Settings: the windows, last used first. Hold Alt and press Tab, let go to pick.
// Typing searches, and then letting go of Alt doesn't pick any more: Enter does.
Singleton {
    id: root
    property var order: []           // addresses, last used first
    property var wins: []            // what it shows
    property int at: 0
    property string query: ""
    property bool waiting: false     // pressed, not on the screen yet: a quick tap just changes the window
    property bool stay: false        // Alt doesn't matter any more
    readonly property bool open: Lumen.panel === "switcher"
    readonly property var shown: { const w = query.toLowerCase().split(/\s+/).filter(x => x); return wins.filter(t => { const s = (Hidden.name(t) + " " + t.title).toLowerCase(); return w.every(x => s.includes(x)) }) }
    onQueryChanged: { if (query) stay = true; at = 0 }

    function list() {
        const all = Hyprland.toplevels.values.filter(t => (t.workspace?.id ?? 0) > 0 || Hidden.isHidden(t)), i = t => { const n = order.indexOf(t.address); return (Hidden.isHidden(t) ? 2000 : 0) + (n < 0 ? 1000 : n) };
        return all.sort((a, b) => i(a) - i(b));
    }
    function step(by) {
        later.stop(); sure.stop();
        if (open || waiting) { const n = open ? shown.length : wins.length; if (n) at = (at + by + n) % n; return }
        query = ""; stay = false; wins = list(); if (!wins.length) return;
        const here = Hyprland.focusedWorkspace, first = wins[0].address === order[0] && wins[0].workspace === here ? 1 : 0;      // on an empty workspace the last one is what's wanted
        at = by > 0 ? Math.min(first, wins.length - 1) : wins.length - 1;
        waiting = true; show.restart();
    }
    Timer { id: show; interval: 130; onTriggered: if (root.waiting) { root.waiting = false; Lumen.panel = "switcher" } }
    function let_go() { if (waiting) { waiting = false; show.stop(); go(wins[at]) } else if (open && !stay) go(shown[at]) }
    function go(t) {
        if (open) Lumen.close();
        if (!t) return;
        later.t = t;
        if (open_) later.restart(); else later.triggered();
    }
    property bool open_: false       // the island has the keyboard: it has to give it back first
    // left without picking: back to where it was, not to whatever lies under the mouse
    onOpenChanged: if (open) open_ = true; else { later.t = wins.find(t => t && t.address === order[0] && !Hidden.isHidden(t)) ?? null; later.restart() }
    Timer {
        id: later
        property var t: null
        interval: 60
        onTriggered: { root.open_ = false; if (!t) return; if (Hidden.isHidden(t)) Hidden.show(t.address); else focus_(t.address); sure.want = t.address; sure.left = 5; sure.restart(); t = null }
        function focus_(a) { Lumen.dispatch(`hl.dsp.focus({ window = "address:0x${a}" })`) }
    }
    // when the computer is busy the island can give the keyboard back late, and that takes the focus along
    Timer {
        id: sure
        property string want
        property int left: 0
        interval: 120; repeat: true
        onTriggered: { if (root.open || root.waiting || --left < 0) { stop(); return } if (root.order[0] !== want && root.wins.some(t => t && t.address === want)) later.focus_(want) }
    }
    function shut(t) { Lumen.dispatch(`hl.dsp.window.close({ window = "address:0x${t.address}" })`) }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activewindowv2") { const a = e.data.replace(/^0x/, ""); if (a) root.order = [a, ...root.order.filter(x => x !== a)].slice(0, 200) }
            else if (e.name === "closewindow") { const a = e.data.replace(/^0x/, ""); root.order = root.order.filter(x => x !== a); root.wins = root.wins.filter(t => t && t.address !== a); if (root.at >= root.shown.length) root.at = Math.max(0, root.shown.length - 1) }
            else if (e.name === "configreloaded") root.bind();
        }
    }

    // ---------- the keys, only while they're switched on ----------
    readonly property string lua: (Prefs.switcher ? 'hl.unbind("ALT + TAB") hl.unbind("ALT + SHIFT + TAB") hl.bind("ALT + TAB", hl.dsp.global("lumen:switch"), { description = "Next window, with pictures", repeating = true }) hl.bind("ALT + SHIFT + TAB", hl.dsp.global("lumen:switchback"), { description = "Previous window", repeating = true }) hl.bind("ALT + ALT_L", hl.dsp.global("lumen:switched"), { release = true, transparent = true, non_consuming = true, ignore_mods = true }) ' : "")
                                + (Prefs.draw ? 'hl.unbind("PRINT") hl.bind("PRINT", hl.dsp.global("lumen:draw"), { description = "Screenshot to draw on" })' : "")
    property string sent: ""
    Component.onCompleted: { order = Hyprland.activeToplevel ? [Hyprland.activeToplevel.address] : []; bind() }
    onLuaChanged: if (sent) { sent = ""; Quickshell.execDetached(["hyprctl", "reload"]) } else bind()     // reloading brings the old keys back, and then these
    function bind() { sent = lua; if (lua) Quickshell.execDetached(["hyprctl", "eval", lua]) }
    GlobalShortcut { appid: "lumen"; name: "switch"; description: "Next window"; onPressed: root.step(1) }
    GlobalShortcut { appid: "lumen"; name: "switchback"; description: "Previous window"; onPressed: root.step(-1) }
    GlobalShortcut { appid: "lumen"; name: "switched"; description: "Alt let go"; onPressed: root.let_go(); onReleased: root.let_go() }
    GlobalShortcut { appid: "lumen"; name: "draw"; description: "Screenshot to draw on"; onPressed: Draw.start() }
}
