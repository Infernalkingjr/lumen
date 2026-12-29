import QtQuick
import Quickshell
import ".."
import "Light.js" as Light

// The light of the day over the wallpaper. It stands still between minutes, so it costs nothing
Item {
    id: d
    property var win
    readonly property int level: 2
    readonly property var now: Light.at(clock.date.getHours() + clock.date.getMinutes() / 60, Prefs.dayAt, Prefs.nightAt)
    readonly property real dark: now.night * ({ none: 0, some: 0.38, lots: 0.6 })[Extras.opt("daylight", "dim")]
    readonly property real warm: Extras.opt("daylight", "tint") ? now.dusk : 0
    Rectangle {
        anchors.fill: parent; opacity: d.warm
        gradient: Gradient {
            GradientStop { position: 0; color: d.now.morning ? "#266f8fc0" : "#3a5a3a78" }
            GradientStop { position: 0.55; color: d.now.morning ? "#30f3b489" : "#46e0703c" }
            GradientStop { position: 1; color: d.now.morning ? "#4cffd9a0" : "#66ff9c45" }
        }
    }
    Rectangle { anchors.fill: parent; color: "#03060f"; opacity: d.dark; Behavior on opacity { NumberAnimation { duration: Theme.ms(1500) } } }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
