import QtQuick
import Quickshell
import Quickshell.Hyprland

// Extra: the island leans toward the screen you're on. On that one (or the only one) it leans toward the window
Item {
    id: l
    property var win
    readonly property bool on: Extras.on("lean") && !win.upright && !win.wideBar && (win.mode === "compact" || win.mode === "hover")
    readonly property var w: on ? Hyprland.activeToplevel : null
    readonly property var o: w?.lastIpcObject ?? null
    readonly property real want: {
        if (!on) return 0;
        if (!win.onFocused) { const f = Lumen.focusedScreen(), d = (f?.x ?? 0) - win.modelData.x; return d ? Math.sign(d) * 0.42 : 0 }
        if (!o?.at || !o.size || (w.workspace?.id ?? 0) !== (Hyprland.focusedWorkspace?.id ?? 0)) return 0;
        const x = (o.at[0] + o.size[0] / 2 - win.modelData.x) / win.width * 2 - 1;
        return Math.abs(x) < 0.12 ? 0 : Math.max(-1, Math.min(1, x)) * 0.34;
    }
    property real lean: want
    Behavior on lean { NumberAnimation { duration: Theme.ms(480); easing.type: Easing.OutBack; easing.overshoot: 1.8 } }
    // Quickshell only knows where a window is when it's asked for
    Connections { target: l.on ? Hyprland : null; function onRawEvent(e) { if (["activewindowv2", "openwindow", "closewindow", "movewindowv2", "changefloatingmode", "workspacev2", "focusedmonv2"].includes(e.name)) ask.restart() } }
    Timer { id: ask; interval: 90; onTriggered: Hyprland.refreshToplevels() }
    onOnChanged: if (on) ask.restart()
}
