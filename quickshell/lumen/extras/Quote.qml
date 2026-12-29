import QtQuick
import QtQuick.Effects
import ".."

Item {
    id: q
    readonly property bool card: Extras.opt("quote", "card")
    readonly property string words: Extras.opt("quote", "text")
    readonly property color ink: card || Theme.dark ? Theme.text : Theme.bg
    readonly property real wide: card ? 288 : 460
    readonly property real size: (card ? 21 : 38) * (words.length > 140 ? 0.62 : words.length > 70 ? 0.78 : 1)
    implicitWidth: Math.min(wide, Math.max(80, probe.implicitWidth + 2)) + (card ? 0 : 24); implicitHeight: col.implicitHeight + (card ? 0 : 24)
    Text { id: probe; visible: false; text: q.words; font: big.font }
    layer.enabled: !card
    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Theme.dark ? Theme.bg : Theme.text; shadowOpacity: 0.75; shadowBlur: 1; blurMax: 24; shadowVerticalOffset: 0 }
    Column {
        id: col
        x: q.card ? 0 : 12; y: x; width: q.implicitWidth - 2 * x; spacing: q.size * 0.32
        Rectangle { width: q.size * 0.9; height: Math.max(3, q.size * 0.1); radius: height / 2; color: Theme.accent }
        Text { id: big; width: parent.width; text: q.words; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: q.ink; font.family: Theme.big; font.pixelSize: Theme.bigPx(q.size); font.weight: Font.Bold; font.letterSpacing: Prefs.bigFont === "Inter" ? -q.size * 0.022 : 0; lineHeight: 1.04 }
        Label { visible: text !== ""; width: parent.width; text: Extras.opt("quote", "by"); color: q.card ? Theme.subtext : Theme.alpha(q.ink, 0.8); font.pixelSize: Math.max(12, q.size * 0.42); font.weight: Font.Medium }
    }
}
