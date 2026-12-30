import QtQuick
import Quickshell
import ".."

// The first of April: the island gets eyes, hangs upside down or crooked, a different one every hour
Item {
    id: f
    property var win
    property Item island
    readonly property bool day: Extras.opt("fools", "when") === "now" || (clock.date.getMonth() === 3 && clock.date.getDate() === 1)
    readonly property string what: !day ? "" : Extras.opt("fools", "what") !== "mix" ? Extras.opt("fools", "what") : ["eyes", "over", "crooked"][clock.date.getHours() % 3]
    readonly property bool closed: win.mode === "compact" || win.mode === "hover"
    SystemClock { id: clock; precision: SystemClock.Minutes }
    // upside down or crooked, but only while it's closed: menus have to work. It's what's on it that turns, so clicks still land where they look
    Binding { when: f.what === "over" && f.closed && f.win.current !== null; target: f.win.current; property: "rotation"; value: 180 }
    Binding { when: f.what === "crooked" && f.closed && f.win.current !== null; target: f.win.current; property: "rotation"; value: -4 }
    HoverHandler { id: near; enabled: f.what === "eyes" }

    // eyes on top of it. They look at the pointer while it's on the bar, and around on their own the rest of the time
    property real look: 0
    property bool blink: false
    Timer { interval: f.blink ? 140 : 2200 + Math.random() * 2600; repeat: true; running: f.what === "eyes" && f.win.visible && !LowPower.on; onTriggered: { if (f.blink) f.blink = false; else if (Math.random() < 0.5) f.blink = true; else f.look = Math.random() * 2 - 1 } }
    Row {
        visible: f.what === "eyes" && f.closed; spacing: 5
        x: f.island.x + f.island.width / 2 - width / 2; y: f.win.bottom ? f.island.y - 20 : f.island.y + f.island.height - 9
        Repeater {
            model: 2
            Rectangle {
                id: e
                required property int index
                width: 30; height: f.blink ? 4 : 30; y: f.blink ? 13 : 0; radius: Math.min(15, height / 2); color: "#fbfaf5"; border.width: 2; border.color: "#1b1e23"
                readonly property real lx: near.hovered ? Math.max(-1, Math.min(1, (near.point.position.x - f.island.x - f.island.width / 2) / 160)) : f.look
                Rectangle { visible: !f.blink; width: 13; height: 13; radius: 7; color: "#1b1e23"; x: 8.5 + e.lx * 6; y: near.hovered ? 5 : 10 + (e.index ? 1 : 0); Behavior on x { NumberAnimation { duration: Theme.ms(180) } } Rectangle { x: 7; y: 2; width: 4; height: 4; radius: 2; color: "#ffffff" } }
            }
        }
    }
}
