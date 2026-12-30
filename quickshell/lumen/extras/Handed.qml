import QtQuick
import Quickshell
import ".."

// What friends hand over, each once: Handed { kind: "clip"; onCame: h => … }
Scope {
    id: h
    property string kind
    property int last: 0
    signal came(var hand)
    readonly property var now: Forum.hands
    onNowChanged: look()
    Component.onCompleted: look()
    function look() {
        if (!now.length) { last = 0; return }          // the forum counts from one again after a restart
        const l = now.filter(x => x.kind === kind && x.id > last);
        if (!l.length) return;
        last = Math.max(...l.map(x => x.id));
        for (const x of l) came(x);
        Forum.send({ do: "handed", id: last }, () => {});
    }
}
