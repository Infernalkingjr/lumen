import QtQuick
import Quickshell
import ".."
import "Light.js" as Light

Shade {
    readonly property string when: Extras.opt("train", "when")
    readonly property var light: when === "now" ? Light.at(clock.date.getHours() + clock.date.getMinutes() / 60, Prefs.dayAt, Prefs.nightAt) : { dusk: when === "evening" ? 1 : 0, night: when === "night" ? 1 : 0 }
    frag: "trainwindow"
    property real dusk: light.dusk * (1 - light.night * 0.6)
    property real night: light.night
    Behavior on dusk { NumberAnimation { duration: Theme.ms(1500) } }
    Behavior on night { NumberAnimation { duration: Theme.ms(1500) } }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
