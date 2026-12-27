pragma Singleton
import QtQuick
import Quickshell

// Missed calls and picked people, from `lumen-look calls`. It never starts the calls engine and nothing here can call:
// a click opens Pigeon's Calls page. Numbers only get here when the setting shows them.
Singleton {
    id: w
    readonly property int most: 6
    property bool ready: false
    property string problem: ""
    property var phone: null         // { connected, name }, or null when the engine isn't running
    property var rows: []            // missed: { name, number, hidden, when, times }
    property var everyone: null      // contacts: { id, name, number }
    readonly property var numbers: Desktop.callNumbers ? ["--numbers"] : []
    readonly property bool connected: phone?.connected ?? false
    readonly property string phoneText: !ready ? "Loading" : problem || (phone === null ? "Calls isn't running" : connected ? "Phone connected" : "Phone not connected")
    readonly property color tone: connected ? Theme.green : Theme.muted
    readonly property var people: Desktop.callPeople.map(id => (everyone ?? []).find(p => p.id === id)).filter(p => p)
    readonly property int count: rows.reduce((n, r) => n + r.times, 0)
    readonly property string countText: !ready || problem ? "–" : String(count)
    readonly property string missedText: !ready || problem ? "" : count === 0 ? "No missed calls" : count === 1 ? "1 missed call" : count + " missed calls"
    // like mail: "only who it's from" leaves just the name
    readonly property var missed: rows.map(r => ({
        title: r.name || (r.hidden ? "Hidden number" : !Desktop.mailNames && r.number || "Unknown number"),
        sub: Desktop.mailNames ? "" : [r.name ? r.number : "", r.times > 1 ? r.times + " times" : ""].filter(x => x).join(", "),
        number: Desktop.mailNames || !r.name ? "" : r.number,
        times: !Desktop.mailNames && r.times > 1 ? r.times + " times" : "",
        when: Desktop.mailNames ? "" : Feeds.ago(new Date(r.when * 1000))
    }))
    function initials(name) { return name.split(" ").filter(x => x).slice(0, 2).map(x => Array.from(x)[0]).join("").toUpperCase() }
    function open() { Feeds.pigeon(["calls"]) }
    function has(id) { return Desktop.callPeople.includes(id) }
    function toggle(id) {   // people who aren't in the contacts any more make room
        const l = everyone === null ? Desktop.callPeople : people.map(p => p.id);
        Desktop.setCallPeople(has(id) ? l.filter(x => x !== id) : [...l, id].slice(0, most));
    }
    function find(q) { q = q.toLowerCase(); return (everyone ?? []).filter(p => q ? p.name.toLowerCase().includes(q) : has(p.id)).slice(0, 12) }
    function refresh() { contacts.check(Date.now() - contacts.checked > 30000) }
    onNumbersChanged: { rows = rows.map(r => Object.assign({}, r, { number: "" })); everyone = everyone?.map(p => Object.assign({}, p, { number: "" })) ?? null; Qt.callLater(() => { look.check(true); contacts.check(true) }) }

    Poll {
        id: look
        wid: "calls"; every: 1; resting: Sys.locked; command: ["timeout", "20", "lumen-look", "calls"].concat(w.numbers)
        onGot: text => {
            try {
                const j = JSON.parse(text);
                w.problem = Feeds.clean(j.problem);
                w.phone = j.phone ? { connected: j.phone.connected === true, name: Feeds.clean(j.phone.name) } : null;
                w.rows = (j.missed ?? []).map(r => ({ name: Feeds.clean(r.name).slice(0, 80), number: Feeds.clean(r.number).slice(0, 24), hidden: r.hidden === true, when: Number(r.when) || 0, times: Number(r.times) || 1 }));
            } catch (e) { w.problem = "Couldn't read the calls" }
            w.ready = true;
        }
        onFailed: { w.problem = "Couldn't read the calls"; w.ready = true }
    }
    Poll {
        id: contacts
        wid: "calls"; every: 60; resting: Sys.locked; command: ["timeout", "60", "lumen-look", "people"].concat(w.numbers)
        onGot: text => { try { w.everyone = JSON.parse(text).people.map(p => ({ id: String(p.id), name: Feeds.clean(p.name).slice(0, 80), number: Feeds.clean(p.number).slice(0, 24) })) } catch (e) { } }
    }
}
