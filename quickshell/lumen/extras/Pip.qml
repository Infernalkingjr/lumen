import QtQuick
import Quickshell
import ".."

// Any window small in a corner, above the rest and on every workspace. Again gives it its size and place back.
Scope {
    readonly property real part: ({ small: 0.2, normal: 0.27, big: 0.36 })[Extras.opt("pip", "size")]
    readonly property string corner: Extras.opt("pip", "corner")
    readonly property string lua_: `local w, was = hl.get_active_window(), _lumen_pip or {} _lumen_pip = was
        for a, _ in pairs(was) do local o = hl.get_window("address:" .. a) if not o then was[a] = nil elseif not w or w.address ~= a then w = o end end
        if not w or w.workspace.special then return end
        local p = was[w.address]
        if p then was[w.address] = nil
            if w.pinned then hl.dispatch(hl.dsp.window.pin({ window = w })) end
            if p.tiled then hl.dispatch(hl.dsp.window.float({ action = "disable", window = w })) else hl.dispatch(hl.dsp.window.resize({ x = p.w, y = p.h, window = w })) hl.dispatch(hl.dsp.window.move({ x = p.x, y = p.y, window = w })) end
            hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "unset", window = w }))
            hl.dispatch(hl.dsp.focus({ window = w })) hl.dispatch(hl.dsp.event("lumen:pip:off")) return end
        if w.fullscreen ~= 0 then hl.dispatch(hl.dsp.window.fullscreen({ action = "unset", window = w })) end
        was[w.address] = { tiled = not w.floating, x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
        local m = w.monitor local sw, sh = m.width / m.scale, m.height / m.scale
        local nw = math.floor(sw * ${part}) local nh = math.floor(math.min(nw * w.size.y / w.size.x, sh * 0.5))
        if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "enable", window = w })) end
        hl.dispatch(hl.dsp.window.resize({ x = nw, y = nh, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = math.floor(m.x + ${corner.endsWith("left") ? "24" : "sw - nw - 24"}), y = math.floor(m.y + ${corner.startsWith("top") ? "60" : "sh - nh - 24"}), window = w }))
        if not w.pinned then hl.dispatch(hl.dsp.window.pin({ window = w })) end
        hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "1", window = w }))
        hl.dispatch(hl.dsp.event("lumen:pip:on"))
        local l for _, o in ipairs(hl.get_workspace_windows(hl.get_active_workspace())) do if o.address ~= w.address and (not l or o.focus_history_id < l.focus_history_id) then l = o end end
        if l then hl.dispatch(hl.dsp.focus({ window = l })) end`
    HotKey { extra: "pip"; name: "This window in the corner"; onDown: Binds.run(lua_) }
    Connections { target: Action; function onAsked(what) { if (what === "pip") Binds.run(lua_) } }
}
