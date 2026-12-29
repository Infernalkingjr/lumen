import QtQuick
import ".."

Item {
    id: a
    property var win
    readonly property int level: 1
    readonly property var names: { const l = Extras.opt("aquarium", "names").split(",").map(s => s.trim().slice(0, 24)).filter(s => s).slice(0, 9); return l.length ? l : [""] }
    Shade { anchors.fill: parent; win: a.win; frag: "aquarium"; id: water }
    Repeater {
        id: fishes
        model: a.names.length
        Fish {
            id: f
            required property int index
            property real vx: (index % 2 ? -1 : 1) * 40
            property real aim: 0; property real toY: 0; property real wait: 0; property real hurry: 1
            name: a.names[index] ?? ""; kind: index % 5; named: Extras.opt("aquarium", "show")
            big: (kind === 4 ? 0.42 : 0.58) * (0.85 + 0.3 * ((index * 37 % 10) / 10)) * a.height / 1080 * 1.15
            z: big
            readonly property bool ready: a.width > 10
            onReadyChanged: put()
            Component.onCompleted: put()
            function put() { if (!ready) return; x = a.width * (0.12 + 0.76 * ((index * 0.381 + 0.2) % 1)) - width / 2; y = a.height * (0.16 + 0.5 * ((index * 0.618 + 0.1) % 1)); toY = y; aim = vx; facing = vx < 0 ? -1 : 1 }
            function swim(dt) {
                if (!ready) return;
                wait -= dt;
                if (wait <= 0) { wait = 3 + Math.random() * 6; hurry = Math.random() < 0.18 ? 2.1 : 0.7 + Math.random() * 0.6; toY = a.height * (0.1 + Math.random() * 0.56); if (Math.random() < 0.3) aim = -aim; }
                if (x < a.width * 0.02) aim = Math.abs(aim); else if (x + width > a.width * 0.98) aim = -Math.abs(aim);
                vx += (aim * hurry - vx) * Math.min(1, dt * 1.1);
                x += vx * dt; y += (toY - y) * Math.min(1, dt * 0.22) + Math.sin(swing * 0.21 + index) * 3 * dt;
                swing += dt * (3.2 + Math.abs(vx) * 0.07);
                const want = aim < 0 ? -1 : 1; facing += (want - facing) * Math.min(1, dt * 3.2); if (Math.abs(facing) < 0.06) facing = 0.06 * want;
                rotation = Math.max(-14, Math.min(14, (toY - y) * 0.06)) * (facing < 0 ? -1 : 1) * 0.7;
            }
        }
    }
    Timer { interval: 50; repeat: true; running: a.win?.seen === true; onTriggered: { for (let i = 0; i < fishes.count; i++) fishes.itemAt(i)?.swim(0.05) } }
}
