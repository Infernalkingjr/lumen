import QtQuick
import Quickshell
import ".."

// One window in the middle and everything around it dark, until it's asked again or the window is gone.
Scope {
    readonly property real wide: Extras.opt("centre", "size") === "wide" ? 0.82 : 0.6
    readonly property string back: `local c = _lumen_centre _lumen_centre = nil local w = c and hl.get_window("address:" .. c.a)
        if w then hl.dispatch(hl.dsp.window.set_prop({ prop = "dim_around", value = "unset", window = w }))
            if c.tiled then hl.dispatch(hl.dsp.window.float({ action = "disable", window = w })) else hl.dispatch(hl.dsp.window.resize({ x = c.w, y = c.h, window = w })) hl.dispatch(hl.dsp.window.move({ x = c.x, y = c.y, window = w })) end end `
    readonly property string lua_: `local now, had = hl.get_active_window(), _lumen_centre
        if had then ${back} if not now or now.address == had.a then return end end
        local w = now if not w or w.workspace.special then return end
        if w.fullscreen ~= 0 then hl.dispatch(hl.dsp.window.fullscreen({ action = "unset", window = w })) end
        _lumen_centre = { a = w.address, tiled = not w.floating, x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
        local m = w.monitor if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "enable", window = w })) end
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(m.width / m.scale * ${wide}), y = math.floor(m.height / m.scale * 0.84), window = w })) hl.dispatch(hl.dsp.window.center({ window = w }))
        hl.dispatch(hl.dsp.window.set_prop({ prop = "dim_around", value = "1", window = w })) hl.dispatch(hl.dsp.window.bring_to_top())`
    HotKey { extra: "centre"; name: "This window in the middle"; onDown: Binds.run(lua_) }
    Connections { target: Action; function onAsked(what) { if (what === "centre") Binds.run(lua_) } }
    Component.onDestruction: Binds.run(back)
}
