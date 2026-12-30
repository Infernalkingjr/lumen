import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Hides the windows nobody looked at for a while, all at once. Nothing is closed, and doing it again brings them back
Scope {
    id: root
    property var seen: ({})          // address → when it was last in front
    property var put: []             // [{ address, ws }] what it hid
    readonly property var front: Hyprland.activeToplevel
    onFrontChanged: touch()
    function touch() { if (front) { const o = {}; for (const t of Hyprland.toplevels.values) if (seen[t.address]) o[t.address] = seen[t.address]; o[front.address] = Date.now(); seen = o } }
    readonly property real begun: Date.now()
    Timer { interval: 60000; repeat: true; running: !Sys.locked; onTriggered: root.touch() }
    function go() {
        const back = put.filter(p => Hidden.wins.some(t => t.address === p.address));
        if (back.length) { for (const p of back) Scenes.send("0x" + p.address, p.ws); put = []; Hidden.order = Hidden.order.filter(a => !back.some(p => p.address === a)); Action.show("undo", back.length === 1 ? "It's back" : "All " + back.length + " are back"); return }
        const min = Extras.opt("tidydesk", "min") * 60000, now = Date.now();
        const l = Hyprland.toplevels.values.filter(t => t !== front && (t.workspace?.id ?? 0) > 0 && !t.wayland?.fullscreen && now - (seen[t.address] ?? begun) >= min);
        if (!l.length) { Action.show("check", "Nothing to tidy. You used all of them lately"); return }
        put = l.map(t => ({ address: t.address, ws: t.workspace.id }));
        for (const t of l) Scenes.send("0x" + t.address, Hidden.place);
        Hidden.order = [...Hidden.order, ...l.map(t => t.address)];
        Action.show("cleaning_services", l.length + (l.length === 1 ? " window" : " windows") + " hidden. Again brings them back");
    }
    Connections { target: Extras; function onAct(id, what) { if (id === "tidydesk") root.go() } }
    HotKey { extra: "tidydesk"; name: "Hide windows I don't use"; onDown: root.go() }
}
