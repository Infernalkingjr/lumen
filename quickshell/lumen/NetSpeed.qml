pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "PieceRules.js" as Pieces

// How fast the network goes, only while it's on the island
Singleton {
    id: w
    property string down: "0K"
    property string up: "0K"
    property var last: null       // [bytes in, bytes out, when]
    readonly property bool on: Prefs.pieces.includes("speed") && !Lumen.islandHidden
    onOnChanged: last = null
    FileView {
        id: dev; path: "/proc/net/dev"
        onLoaded: {
            const n = [...Pieces.bytes(text()), Date.now()], l = w.last; w.last = n;
            if (!l || n[2] <= l[2]) return;
            const per = i => Pieces.rate(Math.max(0, n[i] - l[i]) * 1000 / (n[2] - l[2]));
            w.down = per(0); w.up = per(1);
        }
    }
    Timer { interval: LowPower.on ? 10000 : 2000; repeat: true; running: w.on; triggeredOnStart: true; onTriggered: dev.reload() }
}
