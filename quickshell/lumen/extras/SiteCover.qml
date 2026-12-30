import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."
import "StudyRules.js" as Rules

// Covers the browser during the focus timer, while the tab in front has one of your words in its title. The title is only looked at, never kept.
// Really blocking a site would need the computer's password: this only stands in the way
Scope {
    id: root
    readonly property var words: Extras.opt("sitecover", "words").toLowerCase().split(",").map(w => w.trim()).filter(w => w)
    readonly property var win: Hyprland.activeToplevel ?? Hyprland.toplevels.values.find(t => t.lastIpcObject?.focusHistoryID === 0) ?? null
    readonly property bool browser: /firefox|zen|librewolf|floorp|waterfox|mullvad|chrom|brave|vivaldi|opera|edge|epiphany|falkon|qutebrowser|helium/i.test(Hidden.app(win))
    readonly property string hit: Focus.quiet && browser ? Rules.site(win?.title ?? "", words) : ""
    property var pass: ({})           // word → until when it's fine
    property real now: 0
    onHitChanged: now = Date.now()
    Timer { interval: 5000; repeat: true; running: root.hit !== "" && (root.pass[root.hit] ?? 0) > root.now; onTriggered: root.now = Date.now() }
    LazyLoader {
        active: root.hit !== "" && (root.pass[root.hit] ?? 0) <= root.now && !Sys.locked && (root.win?.workspace?.id ?? 0) === (Hyprland.focusedWorkspace?.id ?? -1)
        AppCover {
            icon: "block"; title: "Not now"; about: Focus.clock + " to go. Another tab or window is fine: Ctrl+Tab still works"
            PillButton { implicitHeight: 42; text: "Let me in for 5 minutes"; onClicked: { root.now = Date.now(); root.pass = Object.assign({}, root.pass, { [root.hit]: Date.now() + 300000 }) } }
            PillButton { implicitHeight: 42; text: "Stop the timer"; onClicked: Focus.stop() }
        }
    }
}
