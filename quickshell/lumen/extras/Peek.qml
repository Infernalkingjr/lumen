import QtQuick
import Quickshell
import ".."

// The desktop while a key is down: over to an empty workspace, and back when it's let go.
Scope {
    readonly property string go: `if not _lumen_peek then local a = hl.get_active_workspace() if a then _lumen_peek = { a.id, a.name } hl.dispatch(hl.dsp.focus({ workspace = "name:desktop" })) end end`
    readonly property string back: `local p = _lumen_peek _lumen_peek = nil local a = hl.get_active_workspace() if p and a and a.name == "desktop" then hl.dispatch(hl.dsp.focus({ workspace = p[1] > 0 and p[1] or "name:" .. p[2] })) end`
    HotKey { extra: "peek"; name: "Show the desktop while it's down"; onDown: Binds.run(go); onUp: Binds.run(back) }
    // from somewhere else there's no key to let go: once there, once back
    Connections { target: Action; function onAsked(what) { if (what === "peek") Binds.run(`if _lumen_peek then ${back} else ${go} end`) } }
    Component.onDestruction: Binds.run(back)
}
