import QtQuick
import QtQuick.Effects
import Quickshell

Column {
    // no card behind it, so light on dark in every theme
    readonly property color ink: Theme.dark ? Theme.text : Theme.bg
    readonly property color shade: Theme.dark ? Theme.bg : Theme.text
    spacing: Prefs.bigFont === "Inter" ? -6 : 4
    // a soft shadow keeps it readable on any wallpaper
    layer.enabled: true
    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: shade; shadowOpacity: 0.8; shadowBlur: 1; blurMax: 24; shadowVerticalOffset: 0 }
    Label {
        text: Theme.time(truth.hovered ? clock.date : Theme.told(clock.date), true); HoverHandler { id: truth; enabled: Extras.on("lyingclock") }
        font.family: Theme.big; font.pixelSize: Theme.bigPx(112); font.weight: Font.Bold; font.letterSpacing: Prefs.bigFont === "Inter" ? -4 : 0
        font.features: { "tnum": 1 }
        color: parent.ink
        leftPadding: 12; rightPadding: 12
    }
    Label {
        text: Qt.formatDateTime(clock.date, "dddd d MMMM")
        font.family: Theme.big; font.pixelSize: Theme.bigPx(24); font.weight: Font.Medium; color: Theme.dark ? Theme.accent : Theme.mix(Theme.bg, Theme.accent, 0.25)
        leftPadding: 18; bottomPadding: 12
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
