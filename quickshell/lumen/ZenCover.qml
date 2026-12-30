import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "extras" as All
import "ZenRules.js" as Rules

// Covers the screen while a blocked app or site is in front. Nothing is closed. Titles are only looked at, never kept
Scope {
    id: root
    readonly property var win: Hyprland.activeToplevel ?? Hyprland.toplevels.values.find(t => t.lastIpcObject?.focusHistoryID === 0) ?? null
    readonly property string id: Hidden.app(win)
    readonly property var entry: Hidden.entry(win)
    readonly property string app: entry?.name ?? id
    readonly property string why: Rules.app(id, app, entry?.categories, Zen.prefs)
    readonly property string site: !why && Rules.BROWSER.test(id) ? Rules.site(win?.title, Zen.prefs) : ""
    readonly property string what: why ? "app " + id.toLowerCase() : site ? "site " + site : ""
    readonly property bool here: (win?.workspace?.id ?? 0) === (Hyprland.focusedWorkspace?.id ?? -1)
    property real now: 0
    onWhatChanged: now = Date.now()
    Timer { interval: 5000; repeat: true; running: root.what !== "" && (Zen.passed[root.what] ?? 0) > root.now; onTriggered: root.now = Date.now() }
    LazyLoader {
        active: root.what !== "" && (Zen.passed[root.what] ?? 0) <= root.now && !Sys.locked && !Prompt.on && root.here
        All.AppCover {
            WlrLayershell.layer: root.win?.workspace?.hasFullscreen ? WlrLayer.Overlay : WlrLayer.Top      // a full screen game is over everything else
            icon: "spa"; title: "Not now"
            about: root.why ? root.app + " keeps running. Nothing is lost" : "This site waits until " + Zen.name + " ends. Another tab is fine: Ctrl+Tab still works"
            PillButton { visible: root.why !== ""; implicitHeight: 42; primary: true; text: "Put it aside"; onClicked: Zen.aside(root.win) }
            PillButton { implicitHeight: 42; text: "5 minutes"; onClicked: { root.now = Date.now(); Zen.pass(root.what, Date.now() + 300000) } }
            PillButton { visible: root.why !== ""; implicitHeight: 42; text: "Always allow it"; onClicked: Zen.set("appsOk", Rules.add(Zen.prefs.appsOk, root.app)) }
            PillButton { implicitHeight: 42; text: "Leave " + Zen.name; onClicked: Zen.leave() }
        }
    }
}
