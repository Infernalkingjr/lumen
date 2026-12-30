import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."

// A soft click for every key. Hyprland only says that a key went down: which one never gets here
Scope {
    id: root
    readonly property string kind: Extras.opt("keysounds", "kind")
    readonly property string file: Lumen.home + "/.cache/lumen/tones/" + kind + ".wav"
    property string ready: ""
    readonly property bool on: ready !== "" && !Sys.locked && !Game.on
    readonly property string off: "if lumen_tick then pcall(function() lumen_tick:remove() end) end lumen_tick = nil "
    readonly property string lua: on ? off + 'lumen_tick = hl.on("input.keyboard.key", function(_, _, state) if state == 1 then hl.dispatch(hl.dsp.event("lumen-tick")) end end)' : off
    onLuaChanged: tell()
    Component.onCompleted: tell()
    Component.onDestruction: Quickshell.execDetached(["hyprctl", "eval", off])
    function tell() { Quickshell.execDetached(["hyprctl", "eval", lua]) }
    onKindChanged: maker.running = true
    Process { id: maker; running: true; command: ["sh", "-c", '[ -s "$2" ] || "$1" tone "$3" "$2" >/dev/null; echo "$2"', "sh", LaunchMore.tool, root.file, root.kind]; stdout: StdioCollector { onStreamFinished: root.ready = "file://" + text.trim() } }
    property int next: 0
    property int count: 0            // for the test
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") root.tell(); else if (e.name === "custom" && e.data === "lumen-tick" && root.on) { root.count++; root.next = (root.next + 1) % 4; all.objectAt(root.next)?.play() } } }
    // four, so fast typing doesn't cut them off
    Instantiator { id: all; model: root.ready ? 4 : 0; SoundEffect { source: root.ready; volume: Extras.opt("keysounds", "loud") } }
}
