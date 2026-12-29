import QtQuick
import Quickshell
import ".."

// The time in dots. The ones that are off are there too, very faint
Item {
    id: d
    readonly property var glyphs: ({ "0": "0111010001100011000110001100010111000000".slice(0, 35), "1": "00100011000010000100001000010001110", "2": "01110100010000100010001000100011111", "3": "11111000100010000010000011000101110", "4": "00010001100101010010111110001000010", "5": "11111100001111000001000011000101110",
        "6": "00110010001000011110100011000101110", "7": "11111000010001000100010000100001000", "8": "01110100011000101110100011000101110", "9": "01110100011000101111000010001001100", ":": "0010100", " ": "0000000" })
    readonly property real gap: 9
    readonly property real big: 7.4
    readonly property color ink: Theme.dark ? Theme.text : Theme.bg
    readonly property string time: Theme.time(clock.date, true)
    readonly property bool secs: Extras.opt("dotclock", "red")
    implicitWidth: grid.width + 44; implicitHeight: grid.height + 44
    Rectangle { anchors.fill: parent; radius: Theme.r(26); color: Theme.dark ? Theme.alpha(Theme.bg, 0.86) : Theme.alpha(Theme.text, 0.86); border.width: 1; border.color: Theme.alpha(d.ink, 0.1) }
    Canvas {
        id: grid
        x: 22; y: 22
        readonly property int cols: [...d.time].reduce((a, ch) => a + (ch === ":" ? 1 : 5) + 1, -1) + 2
        width: cols * d.gap; height: 9 * d.gap + 12
        readonly property string key: [d.time, d.ink, cols].join()
        onKeyChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), g = d.gap; c.reset();
            const lit = new Set(); let x0 = 1;
            for (const ch of d.time) { const w = ch === ":" ? 1 : 5, s = d.glyphs[ch] ?? ""; for (let i = 0; i < s.length; i++) if (s[i] === "1") lit.add((x0 + i % w) + "," + (1 + Math.floor(i / w))); x0 += w + 1 }
            for (let y = 0; y < 9; y++) for (let x = 0; x < cols; x++) { const on = lit.has(x + "," + y), r = (on ? d.big : 3) / 2; c.fillStyle = Theme.alpha(d.ink, on ? 1 : 0.13); c.beginPath(); c.arc(x * g + g / 2, y * g + g / 2, r, 0, 6.2832); c.fill() }
        }
    }
    // sixty small steps along the bottom
    Row {
        x: 22; y: 22 + 9 * d.gap + 4; spacing: 0; visible: d.secs
        Repeater { model: 30; Item { required property int index; width: grid.width / 30; height: 8; Rectangle { anchors.centerIn: parent; readonly property bool now: d.secs && Math.floor(clock.date.getSeconds() / 2) === parent.index; width: now ? 6 : 2.5; height: width; radius: width / 2; color: now ? "#ff3b30" : Theme.alpha(d.ink, 0.25) } } }
    }
    SystemClock { id: clock; precision: d.secs && !Desktop.covered && !LowPower.on ? SystemClock.Seconds : SystemClock.Minutes }
}
