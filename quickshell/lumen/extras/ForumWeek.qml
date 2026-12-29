import QtQuick
import Quickshell
import ".."

Scope {
    id: w
    ForumKept { id: kept }
    property bool busy: false
    readonly property bool can: Forum.knows("week")
    onCanChanged: look()
    Component.onCompleted: look()
    SystemClock { precision: SystemClock.Minutes; onDateChanged: if (date.getMinutes() % 15 === 0) w.look() }
    // the last time it was the day somebody picked. A laptop that was off that day still gets it, later
    function due() { const n = new Date(); return Qt.formatDate(new Date(n.getFullYear(), n.getMonth(), n.getDate() - (n.getDay() - Extras.opt("forumweek", "day") + 7) % 7), "yyyy-MM-dd") }
    function look() {
        if (!can || busy || !kept.saved || Sys.locked || new Date().getHours() < 7) return;
        const day = due();
        if ((kept.saved.week ?? "") >= day) return;
        busy = true;
        Forum.send({ do: "week" }, a => {
            if (!w) return;
            w.busy = false;
            if (a.error) return;
            kept.put({ week: day });
            const l = [];
            for (const r of a.releases) l.push(r.title + " is out");
            for (const s of a.soon.slice(0, 2)) l.push(s.what + ", " + Forum.left(s.at, s.day));
            if (a.talk.length && a.talk[0].n) l.push("Most talked about: " + a.talk[0].title);
            if (a.won) l.push(a.won.name + " won the battle");
            l.push(a.threads + (a.threads === 1 ? " new thread, " : " new threads, ") + a.shared + (a.shared === 1 ? " new scene or theme" : " new scenes and themes"));
            if (a.threads || a.shared || l.length > 1) Forum.tell({ key: "week", title: "The week on the forum", text: l.join("\n"), icon: "calendar_view_week", button: "Read it", run: () => Forum.browse("/week") });
        });
    }
}
