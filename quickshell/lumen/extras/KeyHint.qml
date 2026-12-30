import QtQuick
import Quickshell
import ".."
import "Round3Rules.js" as Rules

// An app that's opened a lot gets the offer of a key. The keys live in ~/.config/lumen/app-shortcuts.json and only while this is on
Scope {
    id: root
    property var keys: []            // [{ a, key, name }]
    property var asked: []
    readonly property bool ready: Binds.read         // which keys are taken. Asked for early: it takes a moment
    Kept { id: file; name: "app-shortcuts"; onRead: t => { const j = JSON.parse(t); root.asked = (Array.isArray(j?.asked) ? j.asked : []).filter(a => typeof a === "string").slice(-200); root.keys = (Array.isArray(j?.keys) ? j.keys : []).filter(k => typeof k?.a === "string" && typeof k.name === "string" && /^SUPER \+ ALT \+ code:\d\d$/.test(k.key ?? "")).slice(0, 20) } }
    function keep() { file.keep({ keys: keys, asked: asked }) }
    Variants {
        model: root.keys
        HotKey { required property var modelData; extra: "keyhint"; opt: "k" + modelData.key.replace(/\D/g, ""); key: modelData.key; name: "Open " + WinLog.name(modelData.a); onDown: WinLog.go({ a: modelData.a, t: "" }) }
    }
    Connections { target: Extras; function onAct(id, what) { if (id === "keyhint") { root.keys = []; root.asked = []; root.keep(); Action.show("keyboard", "Those keys are free again") } } }
    Connections { target: WinLog; function onOpened() { look.restart() } }
    Timer {
        id: look
        interval: 4000
        onTriggered: {
            if (Game.on || Focus.quiet || !root.ready) return;
            const o = Rules.often(WinLog.opens, Date.now()).find(o => !root.asked.includes(o.a) && DesktopEntries.heuristicLookup(o.a)); if (!o) return;
            const k = Rules.freeKey(WinLog.name(o.a), k => Binds.taken(k) || root.keys.some(x => x.key === k)); if (!k) return;
            root.asked = [...root.asked, o.a]; root.keep();
            Notifs.note({ key: "keyhint", icon: "keyboard", title: "A key for " + WinLog.name(o.a) + "?", text: "You opened it " + o.times + " times in two weeks. " + k.name + " is free", seconds: 20, actions: [{ label: "Use " + k.name, run: () => { root.keys = [...root.keys, { a: o.a, key: k.key, name: k.name }]; root.keep(); Action.show("keyboard", k.name) } }] });
        }
    }
}
