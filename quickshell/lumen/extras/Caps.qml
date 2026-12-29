import QtQuick
import Quickshell
import ".."

// Caps Lock is Ctrl while it's held and Esc when it's tapped. The keyboard's own option makes it Ctrl, and Hyprland itself tells a tap from a hold.
Scope {
    id: root
    readonly property string opt: "ctrl:nocaps"
    readonly property string on_: `local o = hl.get_config("input.kb_options") or "" if o:find("[[EMPTY]]", 1, true) then o = "" end
        if not o:find("${opt}", 1, true) then _lumen_caps_was = o hl.config({ input = { kb_options = o == "" and "${opt}" or o .. ",${opt}" } }) end
        if _lumen_caps then _lumen_caps:remove() end local at, alone = 0, false
        _lumen_caps = hl.on("input.keyboard.key", function(code, time, down)
            if code ~= 66 then if down == 1 or down == true then alone = false end return end
            if down == 1 or down == true then at = time alone = true
            elseif alone and time - at < 220 then alone = false hl.timer(function() hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "Escape", state = "down" })) hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "Escape", state = "up" })) end, { timeout = 10, type = "oneshot" }) end end)`
    readonly property string off: `if _lumen_caps then _lumen_caps:remove() _lumen_caps = nil end if _lumen_caps_was then hl.config({ input = { kb_options = _lumen_caps_was } }) _lumen_caps_was = nil end`
    Component.onCompleted: Binds.run(on_)
    Component.onDestruction: Binds.run(off)
    Connections { target: Binds; function onReloaded() { Binds.run(root.on_) } }
    // the keyboard's options changed in Settings: after those, again
    Connections { target: Computer; function onSavedChanged() { again.restart() } }
    Timer { id: again; interval: 700; onTriggered: Binds.run(root.on_) }
}
