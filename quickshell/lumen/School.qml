pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "extras" as All
import "extras/StudyRules.js" as Rules

// What the school extras share: homework and tests, grades and flash cards, each in a file of its own in ~/.config/lumen, and their cards in the island.
// Only there once one of them asks for it.
Singleton {
    id: root
    readonly property string today: Rules.key(clock.date)
    SystemClock { id: clock; precision: SystemClock.Hours }

    // ---------- homework and tests ----------
    property var work: []            // [{ id, subject, text, day, test, done: the day it was }]
    readonly property var open: work.filter(w => !w.done)
    readonly property var soon: open.filter(w => w.day && w.day <= Rules.plus(today, 1) && (!w.test || w.day >= today)).sort((a, b) => a.day < b.day ? -1 : 1)
    readonly property var nextTest: open.filter(w => w.test && w.day >= today).sort((a, b) => a.day < b.day ? -1 : 1)[0] ?? null
    readonly property var subjects: { const l = []; for (const n of [...Classes.list.map(c => c.name), ...work.slice(-60).map(w => w.subject)]) if (n && !l.some(x => x.toLowerCase() === n.toLowerCase())) l.push(n); return l.slice(0, 14) }
    function putWork(l) { work = Rules.cleanWork(l.filter(w => !w.done || Rules.until(w.done, today) > -60)); workFile.keep(work) }
    function addWork(subject, text, day, test) { putWork([...work, { id: "w" + Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36), subject: subject, text: text, day: day, test: test }]) }
    function flip(id) { putWork(work.map(w => w.id !== id ? w : w.done ? Object.assign({}, w, { done: undefined }) : Object.assign({}, w, { done: today }))) }
    function dropWork(id) { putWork(work.filter(w => w.id !== id)) }
    All.Own { id: workFile; name: "homework"; onRead: t => root.work = Rules.cleanWork(JSON.parse(t)) }

    // ---------- grades ----------
    property var grades: []          // [{ name, final, want, parts: [{ name, got, weight }] }]
    function putGrades(l) { grades = l; gradeFile.keep(Rules.cleanGrades(l)) }
    All.Own { id: gradeFile; name: "grades"; onRead: t => root.grades = Rules.cleanGrades(JSON.parse(t)) }

    // ---------- flash cards ----------
    property var decks: []           // [{ name, cards: [{ front, back, box, day }] }]
    readonly property int ready: decks.reduce((n, d) => n + d.cards.filter(c => Rules.ready(c, today)).length, 0)
    function putDecks(l) { decks = Rules.cleanDecks(l); deckFile.keep(decks) }
    function answer(at, knew) { const c = decks[at[0]]?.cards[at[1]]; if (c) putDecks(decks.map((d, i) => i !== at[0] ? d : { name: d.name, cards: d.cards.map((x, k) => k !== at[1] ? x : Rules.answered(x, knew, today)) })) }
    All.Own { id: deckFile; name: "flashcards"; onRead: t => root.decks = Rules.cleanDecks(JSON.parse(t)) }

    // what was typed for these two stays while Lumen runs. The launcher can fill them in
    property string graph: ""
    property string sum: ""
    function show(id, text) { if (id === "graph") graph = text; else if (id === "solver") sum = text; Lumen.close(); Extras.open(id) }

    property var nudges: []          // the small cards at the edge of the screen (extras/Nudge.qml), so they don't cover each other

    // ---------- a card in the island ----------
    // { key, title, text, icon, app, button, run }. It waits like any other while it's quiet
    property var told: []
    function tell(o) {
        for (const n of told.filter(n => n.id === "school:" + o.key)) n.dismiss();
        const n = noteC.createObject(root, { id: "school:" + o.key, summary: o.title, body: o.text ?? "", appName: o.app ?? "Lumen", symbol: o.icon ?? "school", button: o.button ?? "", run: o.run ?? null, urgent: o.urgent === true });
        told = [...told, n]; Notifs.pop(n); return n;
    }
    function tidy() { for (const n of told.slice()) if (!Notifs.popups.includes(n) && !Notifs.held.includes(n)) { told = told.filter(x => x !== n); n.destroy(1000) } }
    Connections { target: Notifs; enabled: root.told.length > 0; function onPopupsChanged() { Qt.callLater(root.tidy) } }
    Component {
        id: noteC
        QtObject {
            id: note
            property string id
            property string summary
            property string body
            property string appName
            property string symbol
            property string button
            property var run
            property bool urgent
            readonly property bool plain: true
            readonly property string image: ""
            readonly property string appIcon: ""
            readonly property int urgency: urgent ? NotificationUrgency.Critical : NotificationUrgency.Normal
            readonly property real expireTimeout: 20000
            readonly property var actions: button ? [{ text: button, invoke: () => { const r = note.run; note.dismiss(); if (r) r() } }] : []
            function open() { const r = run; dismiss(); if (r) r() }
            function dismiss() { Notifs.dismissPopup(note) }
        }
    }
}
