import QtQuick
import Quickshell
import ".."
import "Light.js" as Light

// The town is drawn once a second and only the river moves all the time, which is a seventh of the work.
// The windows are like real ones: most are lit in the evening, few in the middle of the night
Item {
    id: s
    property var win
    readonly property int level: 1
    readonly property string when: Extras.opt("city", "when")
    readonly property real h: when === "evening" ? Prefs.nightAt + 0.3 : when === "night" ? 22 : when === "day" ? 13 : clock.date.getHours() + clock.date.getMinutes() / 60
    readonly property var light: Light.at(h, Prefs.dayAt, Prefs.nightAt)
    property real dusk: light.dusk * (1 - light.night * 0.6)
    property real night: light.night
    property real awake: h < 5 ? 0.9 - 0.75 * Light.step(0, 2, h) : h < 12 ? 0.15 + 0.5 * Light.step(5, 7, h) : h < 22.5 ? 0.35 + 0.65 * Light.step(16, 19.5, h) : 1 - 0.1 * (h - 22.5) / 1.5
    Behavior on dusk { NumberAnimation { duration: Theme.ms(1500) } }
    Behavior on night { NumberAnimation { duration: Theme.ms(1500) } }
    Behavior on awake { NumberAnimation { duration: Theme.ms(3000) } }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Component.onCompleted: win.whole++
    Component.onDestruction: if (win) win.whole--
    readonly property real shore: Math.round(height * 0.695)       // a little above the water, so the two meet behind the quay
    component Part: ShaderEffect {
        property real time: 40
        property size res: Qt.size(s.width, s.height)
        property real dusk: s.dusk
        property real night: s.night
        property real awake: s.awake
        property point part: Qt.point(y / Math.max(1, s.height), height / Math.max(1, s.height))
        width: s.width; fragmentShader: Qt.resolvedUrl("../live/city.frag.qsb")
        layer.enabled: true; layer.smooth: true; layer.textureSize: Qt.size(Math.max(1, width * 0.7), Math.max(1, height * 0.7))
    }
    Part { id: town; height: s.shore }
    Part { id: river; y: s.shore; height: s.height - s.shore }
    Timer { interval: 100; repeat: true; running: s.win?.seen === true; property int n: 0; onTriggered: { river.time += 0.1; if (++n % 10 === 0) town.time = river.time } }
}
