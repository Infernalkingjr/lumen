import QtQuick

// Phone calls, as the rest of the window sees them: what's going on, and the things to do about it.
// Only the window's own Call buttons may use `call` and `callWithClaude`. Nothing else in Pigeon dials.
Item {
    id: phone
    objectName: "phone"
    property var state: ({ available: false, following: false, connected: false, connecting: false, phone: "", problem: "", call: null, waiting: null, muted: false, onPhone: false, talking: "", asking: false, claude: null, last: null })
    property bool known: false              // The helper has answered at least once.
    readonly property var now: state.call
    readonly property bool live: !!now
    readonly property bool ringing: live && (now.state === "incoming" || now.state === "waiting")
    // The words of Claude's call: during it, and for up to ten minutes after it. The engine has them, not Pigeon.
    readonly property var words: state.claude
    readonly property bool claude: live && !!words && !words.over && words.call === now.id
    readonly property bool claudeTalks: state.talking === "claude"
    readonly property var talk: words && words.over && !words.saved && (words.lines.length || words.message) ? words : null
    readonly property string title: live ? nameOf(now) : ""
    property bool starting: false           // From the click on Call until the call shows or fails.
    property string busy: ""                // The button that's waiting for its answer.
    property bool connecting: false
    property bool settled: true             // False for a moment when a call shows up, so a double click can't also press what appears under it.
    property real tick: Date.now()
    readonly property string stage: !live ? "" : ringing ? qsTr("Calling you")
                                    : now.state === "active" ? length(tick / 1000 - now.answered) : now.state === "held" ? qsTr("On hold") : now.state === "ringing" ? qsTr("Ringing") : qsTr("Calling")
    readonly property string where: !live ? "" : state.asking ? qsTr("Say yes in the window that opened") : state.onPhone ? qsTr("On your phone") : state.muted ? qsTr("Muted") : claude ? claudeTalks ? qsTr("Claude is talking") : qsTr("You're talking") : ""

    signal finished()

    function nameOf(c) { return c.name || c.number || (c.hidden ? qsTr("Hidden number") : qsTr("Unknown number")) }
    function length(s) { s = Math.max(0, Math.floor(s)); const two = n => String(n).padStart(2, "0"), h = Math.floor(s / 3600); return (h ? h + ":" + two(Math.floor(s / 60) % 60) : Math.floor(s / 60)) + ":" + two(s % 60) }
    // A number as it's dialed, or nothing if it isn't one.
    function bare(text) { const n = String(text || "").replace(/[\s().\-\u2010-\u2015\u00a0]/g, ""); return /^\+?[0-9]{3,15}$/.test(n) ? n : "" }

    function start() { win.ask("calls.start", {}, (r, e) => { if (!e && r) take(r) }) }
    function take(next) {
        const was = state.call, call = next.call, same = was && call && was.id === call.id
        if (call && (!same || was.state !== call.state)) { settled = false; settle.restart(); win.warnedCall = false }
        state = next
        known = true
        if (was && !same) {
            finished()
            if (win.warnedCall) { win.warnedCall = false; win.hush() }  // "Your call goes on" isn't true any more.
            if (next.last && next.last.id === was.id && next.last.result === "no answer") win.toast(qsTr("%1 didn't answer").arg(nameOf(was)))
        }
    }
    Timer { id: settle; interval: 700; onTriggered: phone.settled = true }
    Timer { interval: 500; repeat: true; triggeredOnStart: true; running: phone.live && phone.now.state === "active"; onTriggered: phone.tick = Date.now() }
    // A moment after the window opens, so the mail comes first.
    Timer { interval: 1500; running: true; onTriggered: phone.start() }
    Timer { id: again; interval: 5000; onTriggered: phone.start() }
    Connections {
        target: core
        function onTold(what, data) { if (what === "calls") phone.take(data); else if (what === "stopped") { phone.state = Object.assign({}, phone.state, { following: false }); again.restart() } }
    }

    function begin(what, args, failed) {
        if (starting || live || state.asking) return false
        starting = true
        win.ask(what, args, (r, e) => { starting = false; if (e) { win.toast(e); if (failed) failed() } })
        return true
    }
    // `shown` is what the button said. The helper refuses if the two ever differ.
    function call(number, shown) { return begin("dial.dial", { number: number, shown: shown }) }
    function callWithClaude(number, shown, about, failed) { return begin("dial.claude", { number: number, shown: shown, about: about }, failed) }
    function press(what, args) {
        if (!live || !settled || busy) return
        busy = what
        win.ask(what, args || {}, (r, e) => { busy = ""; if (e) win.toast(e) })
    }
    function answer() { press("call.answer", { id: now.id }) }
    function letClaude() {
        if (!ringing || !settled || starting) return
        starting = true
        win.ask("dial.claude_answer", { id: now.id }, (r, e) => { starting = false; if (e) win.toast(e) })
    }
    function mute() { press("call.mute", { on: !state.muted }) }
    function move() { press("call.move", { to: state.onPhone ? "laptop" : "phone" }) }
    function turns() { press("call.turn", { claude: !claudeTalks }) }
    // These two never wait for another button's answer.
    function stop(what) { if (live && settled) win.ask(what, { id: now.id }, (r, e) => { if (e) win.toast(e) }) }
    function hangUp() { stop("hang.hangup") }
    function decline() { stop("hang.decline") }
    function tone(key) { win.ask("call.keys", { tones: key }, (r, e) => { if (e) win.toast(e) }) }
    function connect() {
        if (connecting) return
        connecting = true
        win.ask("dial.connect", {}, (r, e) => { connecting = false; if (e) win.toast(e) })
    }

    function drop() { win.ask("calls.drop", {}, (r, e) => { if (e) win.toast(e) }) }
    function save() { win.ask("calls.save", {}, (r, e) => win.toast(e || qsTr("Saved"))) }
}
