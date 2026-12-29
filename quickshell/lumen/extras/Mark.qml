import QtQuick
import Quickshell
import ".."

// One window is marked, and a key goes to it from anywhere. The same key there goes back to where you were.
Scope {
    readonly property string mark: `local w = hl.get_active_window() if w then _lumen_mark = w.address _lumen_from = nil hl.dispatch(hl.dsp.event("lumen:mark:on")) end`
    readonly property string jump: `local w, a = _lumen_mark and hl.get_window("address:" .. _lumen_mark), hl.get_active_window()
        if not w then hl.dispatch(hl.dsp.event("lumen:mark:none")) return end
        if a and a.address == w.address then local b = _lumen_from and hl.get_window("address:" .. _lumen_from) if b then hl.dispatch(hl.dsp.focus({ window = b })) end return end
        _lumen_from = a and a.address
        if w.workspace.name == "special:minimized" then hl.dispatch(hl.dsp.window.move({ workspace = tostring(hl.get_active_workspace().id), follow = false, window = w })) end
        hl.dispatch(hl.dsp.focus({ window = w }))`
    HotKey { extra: "mark"; name: "Mark this window"; onDown: Binds.run(mark) }
    HotKey { extra: "mark"; opt: "jump"; name: "Go to the marked window"; onDown: Binds.run(jump) }
    Connections { target: Action; function onAsked(what) { if (what === "mark") Binds.run(mark); else if (what === "jump") Binds.run(jump) } }
    Connections { target: Binds; function onTold(what, rest) { if (what === "mark") Action.show("bookmark", rest === "on" ? "Marked" : "No window is marked") } }
}
