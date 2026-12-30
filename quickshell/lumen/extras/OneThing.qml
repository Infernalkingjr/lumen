import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// One thing: while the focus timer runs, only the app it was started in. Another one gets covered, nothing is closed
Scope {
    id: root
    property var ok: []              // the apps that are fine
    property bool mine: false        // started from here
    // right after Lumen starts nobody has said yet which window is in front: then the one used last
    readonly property var win: Hyprland.activeToplevel ?? Hyprland.toplevels.values.find(t => t.lastIpcObject?.focusHistoryID === 0) ?? null
    readonly property string front: Hidden.app(win)
    readonly property bool on: Focus.quiet && ok.length > 0
    readonly property bool wrong: on && front !== "" && !ok.includes(front) && !front.startsWith("org.quickshell") && (win?.workspace?.id ?? 0) === (Hyprland.focusedWorkspace?.id ?? -1)
    function name(a) { return DesktopEntries.heuristicLookup(a)?.name ?? a.split(".").pop() }
    Connections { target: Extras; function onAct(id) { if (id !== "onething") return; if (!root.front) { School.tell({ key: "one", app: "One thing", icon: "filter_1", title: "Open the app first", text: "Then start it from there" }); return } root.ok = [root.front]; if (!Focus.on) Focus.start(Extras.opt("onething", "min")); else Focus.resume() } }
    Connections { target: Focus; function onOnChanged() { if (!Focus.on) root.ok = []; else if (!root.ok.length && Extras.opt("onething", "each") && root.front) root.ok = [root.front] } }
    function back() { const t = Hyprland.toplevels.values.find(t => root.ok.includes(Hidden.app(t)) && Hidden.ok(t.address)); if (t) Lumen.dispatch(`hl.dsp.focus({ window = "address:0x${t.address}" })`) ; else DesktopEntries.heuristicLookup(ok[0])?.execute() }
    LazyLoader {
        active: root.wrong && !Sys.locked
        AppCover {
            icon: "filter_1"; title: "Only " + root.name(root.ok[0] ?? "") + " now"; about: Focus.clock + " to go. " + root.name(root.front) + " can wait"
            PillButton { implicitHeight: 42; text: "Back to " + root.name(root.ok[0] ?? ""); primary: true; onClicked: root.back() }
            PillButton { implicitHeight: 42; text: "I need this one too"; onClicked: root.ok = [...root.ok, root.front] }
            PillButton { implicitHeight: 42; text: "Stop the timer"; onClicked: Focus.stop() }
        }
    }
}
