pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Natural scrolling for the touchpad and the mouse. Until someone flips a switch, Hyprland's own
// config decides and nothing is changed; after that, the choice is put back whenever it reloads.
Singleton {
    id: root
    property bool padNow: false      // what Hyprland does at the moment
    property bool mouseNow: false
    readonly property bool pad: Prefs.scrollPad ? Prefs.scrollPad === "on" : padNow
    readonly property bool mouse: Prefs.scrollMouse ? Prefs.scrollMouse === "on" : mouseNow
    function flipPad() { Prefs.set("scrollPad", pad ? "off" : "on") }
    function flipMouse() { Prefs.set("scrollMouse", mouse ? "off" : "on") }

    readonly property string lua: (Prefs.scrollPad ? `hl.config({ input = { touchpad = { natural_scroll = ${Prefs.scrollPad === "on"} } } }) ` : "")
                                + (Prefs.scrollMouse ? `hl.config({ input = { natural_scroll = ${Prefs.scrollMouse === "on"} } })` : "")
    property bool again: false
    property string sent: ""
    // back to the start in Settings: only Hyprland's config knows what it was. Reloading leaves
    // what the config doesn't mention, so first what Hyprland itself starts with
    onLuaChanged: if (lua === "" && sent !== "") { sent = ""; Quickshell.execDetached(["sh", "-c", "hyprctl eval 'hl.config({ input = { natural_scroll = false, touchpad = { natural_scroll = false } } })'; hyprctl reload"]) } else sync()
    Component.onCompleted: sync()
    function sync() {
        if (proc.running) { again = true; return }
        sent = lua;
        proc.command = ["sh", "-c", '[ -z "$1" ] || hyprctl eval "$1" >/dev/null; hyprctl getoption -j input:touchpad:natural_scroll; echo; hyprctl getoption -j input:natural_scroll', "sh", lua];
        proc.running = true;
    }
    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: {
            try {
                const v = out.text.split("\n").filter(l => l.trim()).map(l => JSON.parse(l)).map(o => !!(o.bool ?? o.int));
                root.padNow = v[0]; root.mouseNow = v[1];
            } catch (e) { console.warn("lumen: couldn't read natural scrolling", e) }
            if (root.again) { root.again = false; Qt.callLater(root.sync) }
        }
    }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") root.sync() } }
}
