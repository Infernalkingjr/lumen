import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."
import "pets.js" as Pets

// A cat comes past, right over the keyboard. The letters are only drawn: nothing gets typed anywhere
Scope {
    id: k
    property bool on: false
    property real way: 0
    property var typed: []
    readonly property bool can: !Game.on && !Sys.locked && !LowPower.on && Theme.ms(100) > 0
    function come() { if (on) return; typed = []; way = 0; on = true; walk.restart() }
    Timer { interval: Extras.opt("catwalk", "every") * 60000; repeat: true; running: k.can; onTriggered: if (!Lumen.panel && Hyprland.activeToplevel?.wayland?.fullscreen !== true) k.come() }
    Connections { target: Extras; function onAct(id, what) { if (id === "catwalk") k.come() } }
    onCanChanged: if (!can) { walk.stop(); on = false }
    NumberAnimation { id: walk; target: k; property: "way"; from: 0; to: 1; duration: 15000; onFinished: k.on = false }
    LazyLoader {
        active: k.on
        Overlay {
            id: o
            screen: Lumen.focusedScreen()
            readonly property int px: 6
            // it stops in the middle and sits for a moment
            readonly property bool sits: k.way > 0.47 && k.way < 0.62
            readonly property real x: -140 + (width + 280) * (k.way < 0.47 ? k.way : k.way < 0.62 ? 0.47 : k.way - 0.15) / 0.85
            readonly property int step: Math.floor(k.way * 100)
            onStepChanged: if (!sits && step % 2 && x > 0 && x < width - 130) k.typed = [...k.typed, { c: "asdfghjkl;'qwertyuiop[]zxcvbnm,./"[Math.floor(Math.random() * 33)], x: x + 30 + Math.random() * 70, s: step, r: Math.random() * 50 - 25 }].slice(-14)
            Repeater {
                model: ScriptModel { values: k.typed }
                Rectangle {
                    id: cap
                    required property var modelData
                    property real up: 0
                    x: modelData.x; y: o.height - 60 - up * 120; width: 38; height: 38; radius: Theme.r(10); color: Theme.surface; border.width: 1; border.color: Theme.overlay; rotation: modelData.r * up; opacity: Math.min(1, up * 8, (1 - up) * 2.5)
                    Label { anchors.centerIn: parent; text: cap.modelData.c.toUpperCase(); font.pixelSize: 17; font.weight: Font.DemiBold }
                    NumberAnimation on up { from: 0; to: 1; duration: 2600; easing.type: Easing.OutCubic }
                }
            }
            Canvas {
                id: cat
                width: 22 * o.px; height: 15 * o.px; x: Math.round(o.x); y: o.height - height + 1
                readonly property int frame: Math.floor(k.way * 110) % 4
                readonly property bool blink: o.sits && Math.floor(k.way * 100) % 5 === 3
                readonly property string key: [o.sits, o.sits ? 0 : frame, blink, Extras.opt("catwalk", "who")].join()
                onKeyChanged: requestPaint()
                onPaint: { const c = getContext("2d"), p = Pets.PETS[Extras.opt("catwalk", "who")], u = o.px; c.reset(); (o.sits ? p.sit : p.walk[frame]).forEach((r, y) => { for (let x = 0; x < r.length; x++) { const q = blink && r[x] === "e" ? "k" : r[x]; if (p.ink[q]) { c.fillStyle = p.ink[q]; c.fillRect(x * u, y * u, u, u) } } }) }
            }
        }
    }
}
