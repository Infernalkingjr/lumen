import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

// One piece of a bar somebody built. Not there while it has nothing to show.
Loader {
    id: piece
    required property string modelData
    property date now
    property bool live: true         // the island can be seen
    property int tall: 36
    property bool steady: false      // keep the room, whatever is in it
    property bool stretches: false   // a space on the full-width bar: the island says how wide
    property real room: 0
    readonly property bool colourful: Prefs.info === "full"
    readonly property var gear: UPower.devices.values.filter(d => d.ready && !d.isLaptopBattery && d.type !== UPowerDeviceType.LinePower && d.type !== UPowerDeviceType.Battery && d.percentage > 0)
    readonly property bool lowBattery: Sys.batteryPct <= Prefs.low && !Sys.charging
    readonly property var extra: modelData.startsWith("x.") ? Extras.get(modelData.slice(2)) : null
    visible: modelData.startsWith("x.") ? extra?.kind === "piece" && (item?.shown ?? true) : ({
        cover: Play.shown, title: Play.shown && Play.has, wave: Play.shown, wifi: Sys.netType !== "", brightness: Sys.hasBrightness, battery: Sys.hasBattery, percent: Sys.hasBattery,
        gear: gear.length > 0, weather: Weather.ready, notifs: Notifs.history.length > 0, keyboard: Keyboard.code !== "", temp: Stats.temp > 0
    })[modelData] ?? true
    active: extra !== null || visible
    Component.onCompleted: if (extra?.kind === "piece") setSource("extras/" + extra.file, { piece: piece }); else if (!modelData.startsWith("x.")) sourceComponent = own
    readonly property var own: ({ workspaces: spaces, clock: clock, day: day, date: date, cover: cover, title: title, wave: wave, network: network, wifi: wifi, speed: speed, volume: volume, brightness: brightness, battery: battery,
        percent: percent, gear: things, weather: weather, notifs: notifs, keyboard: keyboard, cpu: cpu, mem: mem, temp: temp, gap: gap })[modelData] ?? null

    component Words: Label { font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
    // an extra: over a number, and then that isn't drawn itself
    component Rolls: Loader {
        property color tone: Theme.text
        active: (Motion.on || Extras.on("rollnums"))
        sourceComponent: RollText { text: parent.parent.text; font: parent.parent.font; color: parent.tone }
    }
    component Both: RowLayout {
        id: both
        property string icon
        property string text
        property string widest      // so the island doesn't move with every number
        property color tint: Theme.text
        signal scrolled(int delta)
        spacing: 5
        Icon { name: both.icon; size: 15; filled: true; color: piece.colourful ? both.tint : Theme.subtext }
        Words { text: both.text; color: roll.active ? "transparent" : Theme.text; Rolls { id: roll } Layout.maximumWidth: 110; Layout.minimumWidth: both.widest ? Math.ceil(most.advanceWidth) : 0 }
        TextMetrics { id: most; font.family: Theme.bar; font.pixelSize: Theme.barPx(12); text: both.widest }
        WheelHandler { onWheel: e => both.scrolled(e.angleDelta.y) }
    }

    Component { id: spaces; Workspaces {} }
    Component { id: clock; Words { text: Theme.time(Theme.told(piece.now), false, (Prefs.seconds && !LowPower.on)); font.pixelSize: Theme.barPx(14); font.weight: Font.Bold; color: roll.active ? "transparent" : Theme.text; Rolls { id: roll; active: (Motion.on || Extras.on("rollnums")) && !(Prefs.seconds && !LowPower.on) } } }
    Component { id: day; Words { text: Qt.formatDateTime(piece.now, "ddd"); color: Theme.subtext } }
    Component { id: date; Words { text: Qt.formatDateTime(piece.now, piece.parent && Prefs.pieces.includes("day") ? "d MMM" : "ddd d MMM"); color: Theme.subtext } }
    Component {
        id: cover
        Rectangle {
            implicitWidth: 22; implicitHeight: 22; radius: 11; color: Theme.alpha(Theme.accent, 0.25); clip: true
            Image { anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(44, 44) }
            Icon { anchors.centerIn: parent; visible: Play.art === ""; name: "music_note"; size: 14; color: Theme.accent }
        }
    }
    Component { id: title; Words { text: Play.title + (Play.artist ? " · " + Play.artist : ""); color: Theme.subtext; width: piece.steady ? 180 : Math.min(implicitWidth, 220) } }
    Component {
        id: wave
        Item {
            implicitWidth: Play.playing ? bars.implicitWidth : 14; implicitHeight: 16
            Wave { id: bars; anchors.centerIn: parent; height: 16; visible: Play.playing; on: visible && piece.live }
            Icon { anchors.centerIn: parent; visible: !Play.playing; name: "pause"; size: 14; color: Theme.accent }
        }
    }
    Component { id: network; Icon { name: Sys.netIcon; size: 16; color: Theme.subtext } }
    Component { id: wifi; Both { icon: Sys.netIcon; tint: Theme.blue; text: Sys.netType === "wifi" ? Sys.ssid : Sys.netType === "ethernet" ? "Wired" : "Off" } }
    Component {
        id: speed
        RowLayout {
            spacing: 8
            Both { icon: "arrow_downward"; tint: Theme.blue; text: NetSpeed.down; widest: "888M" }
            Both { icon: "arrow_upward"; tint: Theme.green; text: NetSpeed.up; widest: "888M" }
        }
    }
    Component { id: volume; Both { icon: Sys.volumeIcon; text: Math.round(Sys.volume * 100) + "%"; widest: piece.steady ? "100%" : ""; onScrolled: d => Sys.setVolume(Sys.volume + (d > 0 ? 0.05 : -0.05)) } }
    Component { id: brightness; Both { icon: "light_mode"; tint: Theme.yellow; text: Math.round(Sys.brightness * 100) + "%"; widest: piece.steady ? "100%" : ""; onScrolled: d => Sys.setBrightness(Math.max(0.05, Sys.brightness + (d > 0 ? 0.05 : -0.05))) } }
    Component { id: battery; Icon { name: Sys.batteryIcon; size: 16; color: piece.lowBattery ? Theme.red : piece.colourful ? Theme.green : Theme.subtext } }
    Component { id: percent; Words { text: Sys.batteryPct + "%"; color: roll.active ? "transparent" : roll.tone; Rolls { id: roll; tone: piece.lowBattery ? Theme.red : piece.colourful ? Theme.text : Theme.subtext } } }
    Component {
        id: things
        RowLayout {
            spacing: 8
            Repeater {
                model: piece.gear.slice(0, 3)
                Both {
                    required property var modelData
                    icon: ({ [UPowerDeviceType.Mouse]: "mouse", [UPowerDeviceType.Keyboard]: "keyboard", [UPowerDeviceType.GamingInput]: "sports_esports", [UPowerDeviceType.Phone]: "smartphone" })[modelData.type] ?? "headphones"
                    tint: Theme.green; text: Math.round(modelData.percentage * 100) + "%"
                }
            }
        }
    }
    Component { id: weather; Both { icon: Weather.icon(Weather.now.sky, Weather.night); tint: Weather.tone(Weather.now.sky); text: Weather.temp } }
    Component { id: notifs; Both { icon: "notifications"; tint: Theme.yellow; text: Notifs.history.length } }
    Component { id: keyboard; Words { text: Keyboard.code; color: Theme.subtext } }
    Component { id: cpu; Both { icon: "memory"; tint: Theme.accent; text: Stats.cpuText; widest: "88%" } }
    Component { id: mem; Both { icon: "memory_alt"; tint: Theme.cyan; text: Stats.memText; widest: "8.8G" } }
    Component { id: temp; Both { icon: "thermostat"; tint: Stats.heat; text: Stats.tempText } }
    Component { id: gap; Item { implicitWidth: piece.stretches ? piece.room : 18; implicitHeight: 1 } }
}
