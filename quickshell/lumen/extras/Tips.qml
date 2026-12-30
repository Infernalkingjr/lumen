import QtQuick
import Quickshell
import ".."
import "StudyRules.js" as Rules
import "tips.js" as All

// One thing about Lumen a day, as a card a while after somebody is there. When all of them were shown it stops
Scope {
    id: root
    property var had: ({ day: "", n: 0 })
    function show(i) { const t = All.TIPS[i]; School.tell({ key: "tip", app: "Lumen", icon: t.icon, title: t.title, text: t.text, button: "Try it", run: () => root.go(t.go) }) }
    function go(to) {
        if (to.startsWith("launcher")) Lumen.openLauncher(to.slice(8)); else if (to === "focus" || to === "task") Lumen.openMenu(to); else if (to === "keys" || to === "themes") Lumen.openStudio(to);
        else if (to === "settings") Lumen.openSettings(""); else if (to === "draw") Draw.start(); else Lumen.toggle(to);
    }
    function look() { const day = Rules.key(new Date()); if (!kept.ready || had.day === day || had.n >= All.TIPS.length || Sys.locked || Game.on || Focus.quiet || Lumen.dnd || Lumen.panel) return; const n = had.n; had = { day: day, n: n + 1 }; kept.keep(had); show(n) }
    Connections { target: Extras; function onAct(id) { if (id === "tips") root.show((root.had.n + All.TIPS.length - 1) % All.TIPS.length) } }
    Timer { interval: 300000; repeat: true; running: root.had.n < All.TIPS.length; onTriggered: root.look() }
    Own { id: kept; name: "tips"; onRead: t => { const j = JSON.parse(t); if (j.n >= 0) root.had = { day: Rules.line(j.day, 10), n: Math.round(j.n) } } }
}
