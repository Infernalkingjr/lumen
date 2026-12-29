import QtQuick
import Quickshell
import ".."

// A window above all the others, on every workspace. Again puts it back where it was.
Scope {
    HotKey { extra: "pin"; name: "Pin this window on top"; onDown: Binds.run(lua_) }
    readonly property string lua_: `local w, was = hl.get_active_window(), _lumen_pin or {} _lumen_pin = was
        if not w or w.workspace.special then return end
        if w.pinned then hl.dispatch(hl.dsp.window.pin({ window = w })) if was[w.address] == "tiled" then hl.dispatch(hl.dsp.window.float({ action = "disable", window = w })) end was[w.address] = nil hl.dispatch(hl.dsp.event("lumen:pin:off")) return end
        was[w.address] = w.floating and "floating" or "tiled"
        if not w.floating then local m, b, h = w.monitor, w.size, w.at hl.dispatch(hl.dsp.window.float({ action = "enable", window = w })) hl.dispatch(hl.dsp.window.resize({ x = math.floor(m.width / m.scale * 0.42), y = math.floor(m.height / m.scale * 0.5), window = w })) hl.dispatch(hl.dsp.window.center({ window = w })) end
        hl.dispatch(hl.dsp.window.pin({ window = w })) hl.dispatch(hl.dsp.event("lumen:pin:on"))`
    Connections { target: Action; function onAsked(what) { if (what === "pin") Binds.run(lua_) } }
    Connections { target: Binds; function onTold(what, rest) { if (what === "pin") Action.show("push_pin", rest === "on" ? "Stays on top" : "Not on top any more") } }
}
