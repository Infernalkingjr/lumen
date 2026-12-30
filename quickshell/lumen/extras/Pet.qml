import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "pets.js" as Pets

// The pet. It has the empty strip beside the island to itself, goes behind the island to the other side, and nothing on it takes a click.
Item {
    id: root
    property var win
    property Item island
    readonly property bool below: true      // behind the island
    readonly property bool mine: win.modelData === Quickshell.screens[0]
    visible: mine && win.visible && !win.fullscreen && kind !== ""
    property string kind: Guest.out ? "" : Extras.opt("islandpet", "who")
    property bool guest: false             // a friend's, see PetGuest.qml
    property string says: who + " is online"
    readonly property var pet: Pets.PETS[kind] ?? Pets.PETS.cat
    readonly property string hat: Extras.opt("islandpet", "hats") ? Pets.hat(clock.date) : ""
    readonly property int px: 2
    readonly property real floor: win.bottom ? win.height - 1 : win.away + win.bar + 2
    readonly property real mid: island.x + island.width / 2
    readonly property real side: (win.notch ? win.notchW : 0) / 2 + 100 + 44     // where it likes to sit: just past the closed island
    readonly property real half: Math.max(110, Math.min(island.width, 520) / 2)
    property real at: -(half + 34)   // from the middle of the island
    property real to: at
    property int step: 0
    property string doing: "sit"     // walk | sit | sleep | happy
    property bool turned: false
    property int rest: 12            // how many ticks until it wants to go somewhere
    readonly property bool away: idle.isIdle || Sys.locked
    onAwayChanged: { doing = away ? "sleep" : "sit"; rest = 4; step = 0 }
    IdleMonitor { id: idle; enabled: root.visible; timeout: 150 }
    Connections {
        target: root.visible && !root.guest ? Todo : null
        function onDoneChanged() { if (Todo.done > root.did && root.told) { root.doing = "happy"; root.step = 0; root.rest = 22 } root.did = Todo.done; root.told = true }
    }
    property int did: Todo.done
    property bool told: Todo.tasks.length > 0
    // an extra: it waves when a friend comes online
    property var here: null          // who was there the last time, null before the first look
    property string who: ""
    Connections {
        target: root.visible && !root.guest && Extras.on("petwave") ? Forum : null
        function onFriendsChanged() { if (!Forum.on) { root.here = null; return } const l = Forum.friends.filter(f => f.online), was = root.here, came = was ? l.find(f => !was.includes(f.id)) : null; root.here = l.map(f => f.id); if (came && !root.away) { root.who = came.name; root.doing = "wave"; root.step = 0; root.rest = 30 } }
    }
    function tick() {
        step++;
        if (doing === "wave" && step > (guest ? 60 : 26)) { doing = "sit"; step = 0; rest = 12; return }
        if (doing === "walk") {
            const d = to - at; if (Math.abs(d) <= 3) { at = to; doing = "sit"; step = 0; rest = 10 + Math.floor(Math.random() * 40); return }
            turned = d < 0; at += d < 0 ? -3 : 3; return;
        }
        if (doing === "sleep") return;
        if (--rest > 0) return;
        const far = 60 + Math.random() * 110, low = 30 - mid, high = win.width - 30 - mid;
        to = Math.round((Math.random() < 0.35 ? -Math.sign(at) : Math.sign(at) || 1) * (half + (Math.random() < 0.5 ? 34 : far)));
        if (to < low || to > high) to = -to;
        to = Math.max(low, Math.min(high, to)); doing = Math.abs(to - at) < 12 ? "sit" : "walk"; step = 0; rest = 8;
    }
    Timer { interval: root.doing === "walk" ? 110 : root.doing === "happy" || root.doing === "wave" ? 140 : root.doing === "sleep" ? 900 : 700; repeat: true; running: root.visible && !LowPower.on; onTriggered: root.tick() }

    Item {
        id: body
        readonly property bool hops: root.doing === "happy" && root.step % 4 < 2 && root.step < 16
        width: 22 * root.px; height: 15 * root.px
        x: Math.round(root.mid + root.at - width / 2); y: root.floor - height - (hops ? 5 : 0)
        // soft ground under it
        Rectangle { visible: !body.hops && Math.abs(root.at) > root.island.width / 2 + 10; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 1; width: 34; height: 2; radius: 1; color: "#000000"; opacity: 0.22 }
        Canvas {
            id: cv
            anchors { fill: parent; topMargin: -4 * root.px }
            transform: Scale { origin.x: cv.width / 2; xScale: root.turned ? -1 : 1 }
            readonly property string pose: root.doing === "happy" || root.doing === "wave" ? "sit" : root.doing
            readonly property int paw: root.doing === "wave" ? 1 + Math.floor(root.step / 2) % 2 : 0
            readonly property int frame: pose === "walk" ? root.step % 4 : 0
            readonly property bool blink: pose === "sit" && (root.doing === "happy" || root.step % 7 === 5)
            readonly property bool breathes: pose === "sleep" && root.step % 4 < 2
            readonly property string key: [root.kind, pose, frame, blink, breathes, paw, root.hat].join()
            onKeyChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), p = root.pet, u = root.px, rows = pose === "walk" ? p.walk[frame] : p[pose]; c.reset();
                const put = (rows, ink, x0, y0) => rows.forEach((r, y) => { for (let x = 0; x < r.length; x++) { let k = r[x]; if (blink && k === "e") k = "k"; if (ink[k]) { c.fillStyle = ink[k]; c.fillRect((x + x0) * u, (y + y0 + 4) * u, u, u) } } });
                put(rows, p.ink, 0, 0);
                if (paw) put(paw === 1 ? [".kk.", "koook", ".kook", "kook.", "kok.."] : ["...kk", "..kook", ".kook", "kook.", "kok.."], Object.assign({}, p.ink, p.ink.o ? {} : { o: p.ink.y }), root.kind === "duck" ? 15 : 12, 5);
                if (breathes) { c.clearRect(9 * u, 0, 13 * u, 9 * u); put(rows.slice(5, 9).map(r => r.slice(9)), p.ink, 9, 6) }     // its back goes down one
                if (blink) { c.fillStyle = p.ink.o ?? p.ink.y; rows.forEach((r, y) => { for (let x = 0; x < r.length; x++) if (r[x] === "e") c.fillRect(x * u, (y + 4) * u, u, u / 2) }) }
                if (root.hat) { const h = Pets.HATS[root.hat], at = p.hat[pose]; put(h, Pets.HAT_INK, at[0], at[1] - h.length) }
            }
        }
        Rectangle {
            visible: root.doing === "wave"; x: root.at < 0 ? -width - 6 : parent.width + 6; y: 3; width: hi.implicitWidth + 18; height: 24; radius: Theme.r(12); color: Theme.ground
            Label { id: hi; anchors.centerIn: parent; text: root.says; textFormat: Text.PlainText; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold }
        }
        // what it feels: a heart, or z's
        Repeater {
            model: root.doing === "happy" ? 2 : root.doing === "sleep" ? 2 : 0
            Canvas {
                id: fe
                required property int index
                readonly property bool love: root.doing === "happy"
                width: 10; height: 8
                x: love ? (index ? -12 : 46) : (root.turned ? 0 : 0) + (root.turned ? 36 + index * 9 : -4 - index * 9); y: (love ? 4 : 10) - (root.step + index * 2) % 4 * 2 - index * 3
                opacity: love ? 1 : 0.35 + 0.15 * ((root.step + index) % 4)
                onLoveChanged: requestPaint()
                onPaint: { const c = getContext("2d"); c.reset(); (love ? Pets.HEART : Pets.ZED).forEach((r, y) => { for (let x = 0; x < r.length; x++) if (r[x] !== ".") { c.fillStyle = love ? "#ff6b81" : Theme.subtext; c.fillRect(x * (love ? 2 : 2), y * 2, 2, 2) } }) }
            }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
