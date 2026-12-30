import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Closes the windows around the one you're in, the way their own close button does, so an app can still ask about something that isn't saved.
// It says how many first, and only does it when it's asked again. Hidden windows are left alone.
Scope {
    id: root
    readonly property bool all: Extras.opt("closerest", "where") === "all"
    property string sure             // the window it was asked about
    readonly property var now: Hyprland.activeToplevel ?? Hyprland.toplevels.values.find(t => t.lastIpcObject?.focusHistoryID === 0) ?? null      // it isn't told right after Lumen starts
    function others() { const a = now; return !a ? [] : Hyprland.toplevels.values.filter(t => t.address !== a.address && Hidden.ok(t.address) && (all ? (t.workspace?.id ?? 0) > 0 : t.workspace && t.workspace === a.workspace)) }
    function ask() {
        const a = now, l = others(); if (!a) return;
        if (!l.length) { Action.show("check", "It's the only one"); return }
        if (sure !== a.address) { sure = a.address; soon.restart(); Action.show("tab_close", "Close " + (l.length === 1 ? "the other one" : l.length + " others") + "? Again to do it"); return }
        sure = ""; soon.stop();
        for (const t of l) Hyprland.dispatch(`hl.dsp.window.close({ window = "address:0x${t.address}" })`);
        Action.show("tab_close", l.length + " closed");
    }
    Timer { id: soon; interval: 4000; onTriggered: root.sure = "" }
    HotKey { extra: "closerest"; name: "Close the other windows"; onDown: root.ask() }
    Connections { target: Extras; function onAct(id, what) { if (id === "closerest") root.ask() } }
}
