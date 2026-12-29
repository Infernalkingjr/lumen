pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hidden windows: they keep running on a workspace nobody sees, so
// they're out of the way when you go through windows. The island, the dock and the launcher bring them back.
Singleton {
    id: root
    readonly property string place: "special:minimized"
    property var order: []              // addresses, the newest last
    readonly property var wins: Hyprland.toplevels.values.filter(isHidden)
    function isHidden(t) { return t?.workspace?.name === place }
    function app(t) { return t?.wayland?.appId || t?.lastIpcObject?.class || "" }
    function entry(t) { return DesktopEntries.heuristicLookup(app(t)) }
    function icon(id) { const own = AppLooks.any ? AppLooks.saved[DesktopEntries.heuristicLookup(id)?.id]?.icon : ""; if (own) return AppLooks.image(own); return Quickshell.iconPath(DesktopEntries.heuristicLookup(id)?.icon || id || "application-x-executable", "application-x-executable") }
    function name(t) { return AppLooks.look(entry(t))?.name || app(t) || t?.title || "Window" }

    function ok(a) { return /^[0-9a-f]+$/i.test(a ?? "") }
    function hide(address) {
        if (!ok(address)) return;
        order = [...order.filter(a => a !== address), address];
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${place}", follow = false, window = "address:0x${address}" })`);
        // the keyboard would stay with the hidden window, and the next one opened would join it
        const ws = Hyprland.focusedWorkspace?.id ?? 0;
        if (ws > 0) Hyprland.dispatch(`hl.dsp.focus({ workspace = "${ws}" })`);
    }
    function show(address) {
        if (!ok(address)) return;
        order = order.filter(a => a !== address);
        const ws = Hyprland.focusedWorkspace?.id ?? 1;
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${ws > 0 ? ws : 1}", follow = false, window = "address:0x${address}" })`);
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${address}" })`);
    }
    // to a window, wherever it is
    function go(t) { if (isHidden(t)) show(t.address); else Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${t.address}" })`) }
    function hideActive() { const t = Hyprland.activeToplevel; if (t && !isHidden(t) && (t.workspace?.id ?? 0) > 0) hide(t.address) }
    function showLast() { const have = wins.map(t => t.address), a = order.filter(x => have.includes(x)).pop() ?? have[have.length - 1]; if (a) show(a) }

    // apps that start hidden
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "openwindow" || !Prefs.startHidden.length) return;
            const p = e.data.split(",");
            if (Prefs.startHidden.includes(p[2])) root.hide(p[0].replace(/^0x/, ""));
        }
    }
}
