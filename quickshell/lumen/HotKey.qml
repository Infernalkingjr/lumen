import QtQuick
import Quickshell
import Quickshell.Hyprland

// A shortcut of an extra, on the key its option says: HotKey { extra: "pin"; name: "Pin a window"; onDown: … }
Scope {
    id: hot
    required property string extra
    property string opt: "key"
    property string name
    property string key: Extras.opt(extra, opt) ?? ""
    property string lua: `hl.dsp.global("lumen:${place}")`
    property string flags                // more of Hyprland's own options, as Lua
    readonly property string place: "x-" + extra + "-" + opt
    signal down()
    signal up()
    GlobalShortcut { appid: "lumen"; name: hot.place; description: hot.name; onPressed: hot.down(); onReleased: hot.up() }
    function say() { Binds.put(place, { key: key, lua: lua, desc: name, opts: flags }) }
    onKeyChanged: say()
    onLuaChanged: say()
    Component.onCompleted: say()
    Component.onDestruction: Binds.drop(place)
}
