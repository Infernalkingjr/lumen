import QtQuick
import ".."

// Rain, snow and fog over the wallpaper, like the sky outside or as picked
Shade {
    id: w
    readonly property string what: Extras.opt("skyfall", "what")
    readonly property string sky: what !== "real" ? what : Weather.ready ? Weather.now.sky : ""
    readonly property real much: ({ little: 0.35, some: 0.65, lots: 1 })[Extras.opt("skyfall", "much")]
    frag: "skyfall"; paints: false; level: 3; sharp: 1
    property real storm: /storm|thunder/.test(sky) ? 1 : 0
    property real rain: /rain|drizzle|shower|storm|thunder/.test(sky) ? much : 0
    property real snow: /snow/.test(sky) ? much : 0
    property real fog: /fog|mist/.test(sky) ? 0.4 + 0.6 * much : 0
    moves: rain + snow + fog > 0
    visible: moves
    Behavior on rain { NumberAnimation { duration: Theme.ms(2500) } }
    Behavior on snow { NumberAnimation { duration: Theme.ms(2500) } }
    Behavior on fog { NumberAnimation { duration: Theme.ms(2500) } }
}
