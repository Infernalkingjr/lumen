import QtQuick
import Quickshell
import ".."

Scope {
    id: n
    property var was: null               // who was online, or null before the first answer
    property var told: ({})              // when somebody was last mentioned: a bad connection isn't news
    readonly property var now: Forum.knows("status") ? Forum.friends.filter(f => f.online).map(f => f.name) : null
    onNowChanged: look()
    Component.onCompleted: look()
    function look() {
        const old = was; was = now;
        if (!old || !now) return;
        for (const f of now.filter(f => !old.includes(f))) {
            if (Date.now() - (told[f] ?? 0) < 15 * 60000) continue;
            told[f] = Date.now();
            const s = Forum.friends.find(x => x.name === f);
            Forum.tell({ key: "on" + f, title: f + " is online", text: s?.status ?? "", image: Forum.faces[f] ?? "", icon: "person" });
        }
    }
}
