import QtQuick
import Quickshell
import ".."
import "Round3Rules.js" as Rules

// Says when it's been a while since you talked to somebody. It only counts days from when you press the button: it doesn't look at calls or messages
Scope {
    id: root
    readonly property var people: Rules.people(Extras.opt("keeptouch", "who"))
    property var last: ({})          // who → the time it was
    property var asked: ({})         // who → the day it was said
    readonly property int hour: clock.date.getHours()
    SystemClock { id: clock; precision: SystemClock.Hours }
    Kept { id: file; name: "keep-touch"; onRead: t => { const j = JSON.parse(t), o = {}; for (const k of Object.keys(j ?? {}).slice(0, 60)) if (typeof j[k] === "number") o[k] = j[k]; root.last = o } }
    function did(who) { last = Object.assign({}, last, { [who]: Date.now() }); file.keep(last) }
    function look() {
        if (!file.ready || Sys.locked || hour < 9 || hour > 20 || Game.on || Focus.quiet) return;
        const now = Date.now(), today = Rules.day(now), add = {}; for (const p of people) if (!last[p.who]) add[p.who] = now;       // it starts to count now
        if (Object.keys(add).length) { last = Object.assign({}, last, add); file.keep(last) }
        const p = people.find(p => now - last[p.who] >= p.days * Rules.DAY && asked[p.who] !== today); if (!p) return;
        asked = Object.assign({}, asked, { [p.who]: today });
        const d = Math.floor((now - last[p.who]) / Rules.DAY);
        Notifs.note({ key: "touch " + p.who, icon: "call", title: "Call " + p.who + "?", text: d + (d === 1 ? " day" : " days") + " since the last time", seconds: 30, actions: [{ label: "I did", run: () => root.did(p.who) }, { label: "In three days", run: () => { root.last = Object.assign({}, root.last, { [p.who]: Date.now() - (p.days - 3) * Rules.DAY }); file.keep(root.last) } }] });
    }
    onHourChanged: look()
    onPeopleChanged: soon.restart()
    Timer { id: soon; interval: 4000; running: true; onTriggered: root.look() }
}
