pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The keyboard's language, as two letters.
Singleton {
    id: root
    property string code: ""
    readonly property var known: ({ english: "US", korean: "KO", german: "DE", french: "FR", spanish: "ES", japanese: "JP", russian: "RU", italian: "IT", portuguese: "PT", arabic: "AR", hebrew: "HE", greek: "GR", turkish: "TR", ukrainian: "UA", polish: "PL", swedish: "SE", norwegian: "NO", danish: "DK", dutch: "NL", chinese: "CN" })
    function short_(map) {
        const m = /\(([A-Z]{2})\b/.exec(map), w = map.toLowerCase().split(/[ (]/)[0];
        return m ? m[1] : known[w] ?? map.slice(0, 2).toUpperCase();
    }
    Process {
        id: read
        running: Prefs.layout || Prefs.pieces.includes("keyboard")
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { const k = JSON.parse(text).keyboards; root.code = root.short_((k.find(x => x.main) ?? k[0])?.active_keymap ?? "") } catch (e) {} } }
    }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "activelayout") root.code = root.short_(e.data.slice(e.data.indexOf(",") + 1)) } }
}
