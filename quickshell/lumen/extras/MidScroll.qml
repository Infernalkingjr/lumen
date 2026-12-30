import QtQuick
import Quickshell
import ".."

// Hold the middle button and move the mouse to scroll. What was set before comes back when it's switched off
Scope {
    readonly property string on: `if not _lumen_mid then _lumen_mid = { m = (hl.get_config("input.scroll_method") or ""):gsub("%[%[EMPTY%]%]", ""), b = hl.get_config("input.scroll_button") or 0 } end hl.config({ input = { scroll_method = "on_button_down", scroll_button = 274 } })`
    readonly property string off: `if _lumen_mid then hl.config({ input = { scroll_method = _lumen_mid.m, scroll_button = _lumen_mid.b } }) _lumen_mid = nil end`
    Component.onCompleted: Binds.run(on)
    Component.onDestruction: Binds.run(off)
    Connections { target: Binds; function onReloaded() { Binds.run("_lumen_mid = nil " + on) } }
}
