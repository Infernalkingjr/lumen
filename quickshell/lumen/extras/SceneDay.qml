import QtQuick
import Quickshell
import ".."

Scope {
    id: d
    ForumKept { id: kept }
    property bool busy: false
    readonly property bool can: Forum.knows("scenes")
    onCanChanged: look()
    Component.onCompleted: look()
    SystemClock { precision: SystemClock.Minutes; onDateChanged: if (date.getMinutes() % 15 === 0) d.look() }
    // not in the middle of the night, and only while somebody is there
    function look() {
        const now = new Date(), today = Qt.formatDate(now, "yyyy-MM-dd");
        if (!can || busy || !kept.saved || kept.saved.day === today || now.getHours() < 7 || Sys.locked) return;
        busy = true;
        Forum.send({ do: "day" }, a => {
            if (!d) return;
            if (a.error || !a.item) { d.busy = false; return }
            const show = pic => {
                if (!d) return;
                d.busy = false; kept.put({ day: today });
                Forum.tell({ key: "day", title: "Scene of the day: " + a.item.name, text: "By " + a.item.by, image: pic, icon: "wallpaper", button: "Look", run: () => { if (Extras.on("forumscenes")) Extras.open("forumscenes"); else Forum.browse("/i/" + a.item.id) } });
            };
            if (a.item.pic) Forum.send({ do: "pic", id: a.item.id }, p => show(p.path ?? "")); else show("");
        });
    }
}
