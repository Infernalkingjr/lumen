import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import ".."
import "pets.js" as Pets

// Three doors at the end of the Weird page. Each opens in its own way, and stays open once it's been open
ColumnLayout {
    id: r
    spacing: 8
    property var open: []
    property string at: ""
    property int knocks: 0
    property string note: ""
    readonly property var doors: [{ id: "attic", hint: "Knock. Politely, so three times", ink: "#a8674a" }, { id: "roof", hint: "Only at night", ink: "#3f5d78" }, { id: "engine", hint: "What runs this desktop?", ink: "#6d7f5a" }]
    Kept { id: kept; name: "rooms"; onRead: s => { const j = JSON.parse(s), l = Array.isArray(j?.open) ? j.open.filter(o => r.doors.some(d => d.id === o)) : []; r.open = l; r.stars = Array.isArray(j?.stars) ? j.stars.filter(p => Array.isArray(p) && p.length === 2 && p.every(n => Number.isInteger(n) && n >= 0 && n < 60)).slice(0, 200) : [] } }
    property var stars: []           // the lines they drew between stars
    function save() { kept.keep({ open: open, stars: stars }) }
    function unlock(id) { note = ""; if (!open.includes(id)) { open = [...open, id]; save() } at = id }
    function knock(id) {
        if (open.includes(id)) { at = at === id ? "" : id; return }
        if (id === "attic") { knocks++; quiet.restart(); note = "" } else if (id === "roof") { const h = new Date().getHours(); if (h >= 21 || h < 6) unlock(id); else note = "Locked. It's too light outside" } else { note = ""; word.visible = true; word.focusIt() }
    }
    Timer { id: quiet; interval: 900; onTriggered: { if (r.knocks === 3) r.unlock("attic"); else r.note = r.knocks < 3 ? "Somebody heard something, and went back to sleep" : "No need to break it down"; r.knocks = 0 } }

    Rectangle {
        Layout.fillWidth: true; implicitHeight: 220; radius: Theme.r(20); clip: true; color: Theme.mix(Theme.surface, Qt.color("#c9a27a"), 0.14)
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 34; bottomLeftRadius: Theme.r(20); bottomRightRadius: Theme.r(20); color: Theme.mix(Theme.bg, Qt.color("#8a5f3f"), 0.45) }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 30 } spacing: 56
            Repeater {
                model: r.doors
                Item {
                    id: d
                    required property var modelData
                    readonly property bool free: r.open.includes(modelData.id)
                    width: 100; height: 170
                    Rectangle { anchors { fill: parent; margins: -7; bottomMargin: 0 } color: Theme.mix(Theme.bg, Qt.color("#5b3d2a"), 0.6) }
                    Rectangle { anchors.fill: parent; color: d.free ? "#f2c677" : "#15171b" }
                    Rectangle {
                        id: leaf
                        width: 100; height: 170; color: d.modelData.ink
                        transform: Rotation { origin.x: 0; axis { x: 0; y: 1; z: 0 } angle: r.at === d.modelData.id ? -68 : d.free ? -22 : 0; Behavior on angle { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutCubic } } }
                        Repeater { model: 2; Rectangle { required property int index; x: 14; y: 14 + index * 76; width: 72; height: 64; color: "transparent"; border.width: 3; border.color: Qt.darker(d.modelData.ink, 1.25) } }
                        Rectangle { x: 82; y: 84; width: 9; height: 9; radius: 5; color: "#e6c46a" }
                    }
                    SequentialAnimation { id: shake; NumberAnimation { target: leaf; property: "x"; to: 3; duration: 40 } NumberAnimation { target: leaf; property: "x"; to: -2; duration: 50 } NumberAnimation { target: leaf; property: "x"; to: 0; duration: 40 } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; hoverEnabled: true; onContainsMouseChanged: hint.text = containsMouse && !d.free ? d.modelData.hint : ""; onPressed: { if (!d.free) shake.restart(); r.knock(d.modelData.id) } }
                }
            }
        }
        Label { id: hint; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 7 } font.pixelSize: Theme.px(12) }
        Label { visible: hint.text === ""; anchors.centerIn: hint; text: r.note; font.pixelSize: Theme.px(12); color: Theme.subtext }
    }
    AddBox { id: word; visible: false; Layout.fillWidth: true; hint: "What runs this desktop?"; most: 30; function focusIt() { focus = true } onAdd: t => { visible = false; if (/lumen/i.test(t)) r.unlock("engine"); else r.note = "The door doesn't think so" } }
    Loader { active: r.at !== "" && r.open.includes(r.at); visible: active; Layout.fillWidth: true; sourceComponent: ({ attic: attic, roof: roof, engine: engine })[r.at] ?? null }

    // the attic: things that were put away
    Component {
        id: attic
        Rectangle {
            implicitHeight: 210; radius: Theme.r(20); color: "#2a211b"
            Canvas {
                anchors.fill: parent
                onPaint: {
                    const c = getContext("2d"), W = width, H = height; c.reset(); c.fillStyle = "#3b2d23"; c.beginPath(); c.moveTo(0, H); c.lineTo(W / 2, -40); c.lineTo(W, H); c.fill(); c.strokeStyle = "#241a13"; c.lineWidth = 6; for (const k of [0.2, 0.36, 0.64, 0.8]) { c.beginPath(); c.moveTo(W * k, H); c.lineTo(W * (0.5 + (k - 0.5) * 0.6), 0); c.stroke() }
                    const g = c.createRadialGradient(W / 2, 30, 4, W / 2, 30, 190); g.addColorStop(0, "rgba(255,206,120,0.55)"); g.addColorStop(1, "rgba(255,206,120,0)"); c.fillStyle = g; c.fillRect(0, 0, W, H); c.strokeStyle = "#110c08"; c.lineWidth = 2; c.beginPath(); c.moveTo(W / 2, 0); c.lineTo(W / 2, 22); c.stroke(); c.fillStyle = "#ffe2a0"; c.beginPath(); c.arc(W / 2, 30, 8, 0, 7); c.fill();
                    c.fillStyle = "#1c1510"; c.fillRect(0, H - 22, W, 22);
                }
            }
            Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 } text: said.text ? "" : "Three boxes nobody has opened in years"; color: "#c8b395"; font.pixelSize: Theme.px(11) }
            Label { id: said; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 } color: "#f0dcb8"; font.pixelSize: Theme.px(11) }
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 22 } spacing: 34
                Repeater {
                    model: [{ name: "PETS", say: "Something ran out over your keyboard", run: () => { Extras.setOn("catwalk", true); cat.restart() } }, { name: "BALLS", say: "Oops", run: () => { Extras.setOn("iconfall", true); Extras.open("iconfall") } }, { name: "1998", say: "Turn it off again under Weird things", run: () => Extras.setOn("win98", true) }]
                    Rectangle {
                        id: box
                        required property var modelData
                        width: 120; height: 74; color: "#b58a5b"
                        Rectangle { width: parent.width + 8; x: -4; y: bh.hovered ? -13 : -6; height: 14; color: "#c99c6a"; rotation: bh.hovered ? -5 : 0; antialiasing: true; Behavior on y { NumberAnimation { duration: Theme.ms(140) } } }
                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 22; height: parent.height; color: "#cfae82"; opacity: 0.6 }
                        Text { anchors.centerIn: parent; anchors.verticalCenterOffset: 6; text: box.modelData.name; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Black; color: "#4a321d"; rotation: -3 }
                        HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor } TapHandler { onTapped: { said.text = box.modelData.say; box.modelData.run() } }
                    }
                }
            }
            Timer { id: cat; interval: 700; onTriggered: Extras.act("catwalk", "come") }
        }
    }
    // the roof: stars to draw between
    Component {
        id: roof
        Rectangle {
            id: sky
            implicitHeight: 260; radius: Theme.r(20); color: "#0f1a2b"; clip: true
            property int from: -1
            readonly property var dots: { let n = 77; const rnd = () => (n = (n * 16807) % 2147483647) / 2147483647, l = []; while (l.length < 60) { const p = { x: 0.03 + rnd() * 0.94, y: 0.06 + rnd() * 0.76, s: 2 + rnd() * 3 }; if (l.every(q => Math.hypot((q.x - p.x) * 2.4, q.y - p.y) > 0.11) || l.length > 45 && rnd() < 0.02) l.push(p) } return l }
            onWidthChanged: lines.requestPaint()
            Canvas {
                id: lines
                anchors.fill: parent
                onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = "rgba(200,220,235,0.5)"; c.lineWidth = 1.4; for (const [a, b] of r.stars) { c.beginPath(); c.moveTo(sky.dots[a].x * width, sky.dots[a].y * height); c.lineTo(sky.dots[b].x * width, sky.dots[b].y * height); c.stroke() } c.fillStyle = "#1c2430"; c.fillRect(0, height - 26, width, 26); c.fillStyle = "#2b3644"; for (let x = 0; x < width; x += 22) c.fillRect(x, height - 26, 12, 4); const p = Pets.PETS.cat; p.sit.forEach((q, y) => { for (let x = 0; x < q.length; x++) if (p.ink[q[x]]) { c.fillStyle = p.ink[q[x]]; c.fillRect(40 + x * 3, height - 26 - 45 + y * 3, 3, 3) } }) }
            }
            Repeater {
                model: sky.dots
                Item {
                    id: st
                    required property var modelData
                    required property int index
                    x: modelData.x * sky.width - 9; y: modelData.y * sky.height - 9; width: 18; height: 18
                    Rectangle { anchors.centerIn: parent; width: st.modelData.s + (sh.hovered || sky.from === st.index ? 4 : 0); height: width; radius: width / 2; color: sky.from === st.index ? "#ffd98a" : "#eef3f6" }
                    HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { const a = sky.from, b = st.index; if (a < 0) { sky.from = b; return } if (a === b) { sky.from = -1; return } const i = r.stars.findIndex(l => l.includes(a) && l.includes(b)); r.stars = i >= 0 ? r.stars.filter((l, k) => k !== i) : [...r.stars, [a, b]]; sky.from = b; lines.requestPaint(); r.save() } }
                }
            }
            Label { anchors { right: parent.right; bottom: parent.bottom; rightMargin: 16; bottomMargin: 5 } text: r.stars.length ? "Click the same star twice to let go" : "Click from star to star"; color: "#9fb3c4"; font.pixelSize: Theme.px(11) }
        }
    }
    // the engine room: what's going on in here, all of it real
    Component {
        id: engine
        Rectangle {
            id: en
            implicitHeight: 210; radius: Theme.r(20); color: "#20261f"; clip: true
            property real a: 0
            Timer { interval: 60; repeat: true; running: en.visible && !LowPower.on && Theme.ms(100) > 0; onTriggered: en.a = (en.a + 1.2) % 720 }
            component Gear: Canvas {
                property int teeth: 12
                property color ink: "#8c9a78"
                width: teeth * 11; height: width; onPaint: { const c = getContext("2d"), m = width / 2, R = m - 10; c.reset(); c.fillStyle = ink; c.beginPath(); for (let i = 0; i < teeth; i++) { const p = i / teeth * 6.2832, q = 6.2832 / teeth; for (const [k, z] of [[0, R], [0.14, R + 9], [0.42, R + 9], [0.56, R]]) c.lineTo(m + Math.cos(p + q * k) * z, m + Math.sin(p + q * k) * z) } c.closePath(); c.fill(); c.globalCompositeOperation = "destination-out"; c.beginPath(); c.arc(m, m, R * 0.62, 0, 7); c.fill(); c.globalCompositeOperation = "source-over"; c.lineWidth = 9; c.strokeStyle = ink; for (let i = 0; i < 3; i++) { const p = i * 2.0944; c.beginPath(); c.moveTo(m, m); c.lineTo(m + Math.cos(p) * R * 0.7, m + Math.sin(p) * R * 0.7); c.stroke() } c.beginPath(); c.arc(m, m, 13, 0, 7); c.fill(); c.fillStyle = "#20261f"; c.beginPath(); c.arc(m, m, 5, 0, 7); c.fill() }
            }
            Gear { id: big; teeth: 16; x: 16; y: 20; rotation: en.a }
            Gear { teeth: 8; ink: "#c08a4e"; x: big.x + 150; y: big.y + 84; rotation: -en.a * 2 + 11 }
            Grid {
                anchors { right: parent.right; rightMargin: 26; left: parent.left; leftMargin: 300; verticalCenter: parent.verticalCenter } columns: 2; columnSpacing: 18; rowSpacing: 14
                Repeater {
                    model: [[Extras.list.filter(e => Extras.on(e.id)).length, "extras on"], [Extras.list.length, "extras in all"], [Hyprland.toplevels.values.length, "windows open"], [Extras.services.length + Extras.walls.length + Extras.skins.length, "extras running now"]]
                    Column { required property var modelData; width: (parent.width - 18) / 2; Label { text: modelData[0]; color: "#e8e3cd"; font.family: Theme.big; font.pixelSize: Theme.bigPx(30); font.weight: Font.Bold } Label { text: modelData[1]; color: "#a9b39a"; font.pixelSize: Theme.px(12) } }
                }
            }
        }
    }
}
