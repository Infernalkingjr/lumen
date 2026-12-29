import QtQuick
import Quickshell.Io
import ".."
import "IslandRules.js" as Rules

// Qt can't do other time zones here, so `date` says how far it is from UTC, once an hour (clocks change)
BarBit {
    id: b
    readonly property string zone: Rules.zone(Extras.opt("zone", "zone"))
    readonly property string name: Extras.opt("zone", "name").trim()
    property string found: ""        // Asia/Seoul
    property var off: null           // minutes from UTC
    icon: "public"; tint: Theme.cyan
    text: {
        if (off === null) return "";
        const d = new Date(piece.now.getTime() + (off + piece.now.getTimezoneOffset()) * 60000);
        return (name || found.split("/").pop().replace(/_/g, " ")) + " " + Theme.time(d);
    }
    onZoneChanged: { off = null; if (zone) ask.running = true }
    Timer { interval: 60000 * 60; repeat: true; running: b.zone !== "" && b.piece.live; triggeredOnStart: true; onTriggered: ask.running = true }
    Process {
        id: ask
        // a whole name, or a city's: the first zone called that
        command: ["sh", "-c", 'cd /usr/share/zoneinfo || exit 1; z=$1; [ -f "$z" ] || z=$(find . -path ./posix -prune -o -path ./right -prune -o -type f -iname "${1##*/}" -print | sort | head -1); z=${z#./}; [ -f "$z" ] && echo "$z" && TZ=$z date +%z', "sh", b.zone]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); b.found = l[0] ?? ""; b.off = l.length === 2 ? Rules.offset(l[1]) : null } }
    }
}
