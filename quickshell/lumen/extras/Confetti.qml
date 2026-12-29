import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Paper over the screen you're looking at when the last thing on the list gets done (not when it's deleted)
Scope {
    id: c
    property int left: Todo.left
    property int done: Todo.done
    property bool on: false
    property int round: 0
    property int was: -1             // how many were left before this change
    property int had: 0
    readonly property string now: left + " " + done
    onNowChanged: later.restart()
    Timer { id: later; interval: 60; running: true; onTriggered: { if (c.was > 0 && c.left === 0 && c.done > c.had && !Game.on && !Sys.locked && Theme.ms(100) > 0) { c.round++; c.on = true; fall.restart() } c.was = c.left; c.had = c.done } }
    property real time: 0
    NumberAnimation { id: fall; target: c; property: "time"; from: 0; to: 5.2; duration: 5200; onFinished: c.on = false }
    LazyLoader {
        active: c.on
        Overlay {
            id: o
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            readonly property var inks: [Theme.accent, Theme.yellow, Theme.red, Theme.green, Theme.cyan, Theme.magenta]
            Repeater {
                model: 130
                Rectangle {
                    id: p
                    required property int index
                    // out of the two top corners, then paper falling through air
                    readonly property int side: index % 2 ? 1 : -1
                    readonly property real a: Math.random()
                    readonly property real b: Math.random()
                    readonly property real k: Math.random()
                    readonly property real t: Math.max(0, c.time - k * 0.35)
                    readonly property real gone: 1 - Math.exp(-t * 2.4)
                    x: (side < 0 ? -20 : o.width + 20) - side * gone * o.width * (0.1 + 0.62 * a) + Math.sin(t * (2 + 2 * b) + k * 6) * 16 * gone
                    y: o.height * (0.42 - gone * (0.2 + 0.5 * b)) + Math.max(0, t - 0.25) * Math.max(0, t - 0.25) / (t + 0.5) * o.height * (0.26 + 0.14 * k)
                    width: index % 5 === 0 ? 10 : 13 + 7 * a; height: index % 5 === 0 ? 10 : 8 + 4 * b; radius: index % 5 === 0 ? 5 : 1
                    color: o.inks[index % 6]; antialiasing: true; rotation: k * 360 + t * (80 + 200 * a) * side
                    opacity: Math.min(1, (5.2 - c.time) * 1.2)
                    transform: Rotation { origin.x: p.width / 2; origin.y: p.height / 2; axis { x: 1; y: p.b * 0.6; z: 0 } angle: p.k * 360 + p.t * (260 + 300 * p.b) }
                }
            }
        }
    }
}
