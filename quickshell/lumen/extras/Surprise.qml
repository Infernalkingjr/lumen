import QtQuick
import Quickshell
import ".."

// What a friend left on the forum for this day. The forum sends it a little early, because it can be tomorrow here already
Scope {
    id: s
    ForumKept { id: kept; onSavedChanged: s.look() }      // each one once. It stays on the forum until it's put away there
    readonly property var now: Forum.gifts
    readonly property bool can: Forum.on && !Sys.locked && !Game.on
    onNowChanged: look()
    onCanChanged: look()
    Component.onCompleted: look()
    SystemClock { precision: SystemClock.Minutes; onDateChanged: if (date.getMinutes() % 10 === 0) s.look() }
    function look() {
        if (!can || !kept.saved) return;
        const had = kept.saved.gifts ?? [], day = Qt.formatDate(new Date(), "yyyy-MM-dd"), l = now.filter(g => g.day <= day && !had.includes(g.from + g.day));
        if (!l.length) return;
        kept.put({ gifts: [...had, ...l.map(g => g.from + g.day)].slice(-40) });
        for (const g of l) Forum.tell({ key: "gift" + g.from, title: "From " + g.by, text: g.text, icon: "featured_seasonal_and_gifts", image: Forum.faces[g.by] ?? "", button: "On the forum", run: () => Forum.browse("/calls") });
        paper.start();
    }
    Paper { id: paper }
}
