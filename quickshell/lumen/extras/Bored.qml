import QtQuick
import Quickshell
import ".."

// Opens an app nobody would have thought of. Never one of the last five it picked
Scope {
    id: root
    property var last: []
    Connections {
        target: Extras
        function onAct(id, what) {
            if (id !== "bored") return;
            const games = Extras.opt("bored", "kind") === "games", boring = /^(Settings|System|PackageManager|TerminalEmulator|Screensaver|Monitor|HardwareSettings)$/;
            const all = DesktopEntries.applications.values.filter(e => !e.noDisplay && !(AppLooks.any && AppLooks.hidden(e)) && (games ? e.categories.includes("Game") : !e.categories.some(c => boring.test(c))));
            const fresh = all.filter(e => !root.last.includes(e.id)), from = fresh.length ? fresh : all; if (!from.length) { Action.show("casino", games ? "No games here" : "No apps here"); return }
            const e = from[Math.floor(Math.random() * from.length)]; root.last = [...root.last, e.id].slice(-5); Picks.run(e); Action.show("casino", "How about " + e.name + "?");
        }
    }
}
