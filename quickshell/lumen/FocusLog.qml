pragma Singleton
import QtQuick
import Quickshell
import "extras" as All
import "extras/StudyRules.js" as Rules

// How much focus time each day had, and how many timers were finished or stopped. Only counts while an extra that shows it is on. In ~/.config/lumen/focus-days.json
Singleton {
    id: root
    property var days: ({})
    readonly property string today: Rules.key(clock.date)
    readonly property bool busy: Focus.quiet
    property real since: 0
    function put(change) { const k = Rules.key(new Date()), was = days[k] ?? { min: 0, done: 0, stopped: 0 }, d = Object.assign({}, days); d[k] = { min: was.min + (change.min ?? 0), done: was.done + (change.done ?? 0), stopped: was.stopped + (change.stopped ?? 0) }; days = Rules.cleanFocus(d); file.keep(days) }
    function count() { if (!since) return; const m = (Date.now() - since) / 60000; since = busy ? Date.now() : 0; if (m > 0.02 && m < 3) put({ min: m }) }       // longer than that means it was asleep
    onBusyChanged: { count(); if (busy) since = Date.now() }
    Component.onCompleted: if (busy) since = Date.now()
    Timer { interval: 60000; repeat: true; running: root.busy; onTriggered: root.count() }
    // one that's stopped right away was a wrong click
    Connections { target: Focus; function onOver(finished, min) { root.count(); if (finished) root.put({ done: 1 }); else if (min >= 1) root.put({ stopped: 1 }) } }
    SystemClock { id: clock; precision: SystemClock.Hours }
    All.Own { id: file; name: "focus-days"; onRead: t => root.days = Rules.cleanFocus(JSON.parse(t)) }
}
