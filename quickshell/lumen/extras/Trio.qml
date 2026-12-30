import QtQuick
import Quickshell
import ".."
import "Round3Rules.js" as Rules

// When three apps keep being opened together, it offers one row in the launcher for them. It asks once about each three
Scope {
    id: root
    Connections { target: WinLog; function onOpened() { look.restart() } }
    Timer {
        id: look
        interval: 5000
        onTriggered: {
            const same = (a, b) => a.every(x => b.includes(x)), t = Rules.trios(WinLog.opens, Date.now()).find(t => ![...WinLog.groups, ...WinLog.refused].some(g => same(g, t)) && t.every(a => DesktopEntries.heuristicLookup(a)));
            if (!t || Game.on || Focus.quiet) return;
            WinLog.refused = [...WinLog.refused, t]; WinLog.keepGroups();
            Notifs.note({ key: "trio", icon: "library_add", title: "You often open these together", text: Rules.and(t.map(WinLog.name)), seconds: 20, actions: [{ label: "Open them with one row", run: () => { WinLog.groups = [...WinLog.groups, t]; WinLog.keepGroups(); Action.show("library_add", "In the launcher now") } }] });
        }
    }
}
