import QtQuick
import Quickshell
import ".."
import "../ActionRules.js" as Rules

// Another action button, on its own key. The ring in the island is the first one's
Scope {
    id: root
    readonly property string hold: Extras.opt("action2", "hold")
    property double since: 0         // on a slow moment the ring is behind the clock
    HotKey { extra: "action2"; name: "Second action button"
             onDown: if (!root.hold) root.act(Extras.opt("action2", "tap")); else { root.since = Date.now(); fill.restart() }
             onUp: if (fill.running) { fill.stop(); Action.held = 0; root.act(Date.now() - root.since >= Rules.HOLD ? root.hold : Extras.opt("action2", "tap")) } }
    function act(v) { if (v) Action.act(v); else Action.show("touch_app", "Nothing picked for that yet") }
    NumberAnimation { id: fill; target: Action; property: "held"; from: 0; to: 1; duration: Rules.HOLD; onFinished: { Action.held = 0; root.act(root.hold) } }
}
