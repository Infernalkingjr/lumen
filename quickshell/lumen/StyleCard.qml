import QtQuick
import "PrefRules.js" as Rules

// One style to pick: a small screen with the island drawn the way it would look.
Rectangle {
    id: card
    required property var modelData
    readonly property var s: Object.assign({}, Rules.START, modelData.set)
    readonly property bool on: Prefs.style === modelData.id
    readonly property string face: Fonts.use(s.barFont)
    readonly property color ink: s.ink === "black" && Theme.dark ? "#0b0b0c" : Theme.bg
    height: 122; radius: Theme.r(16)
    color: Theme.surface
    border.width: on ? 2 : 1; border.color: on ? Theme.accent : Theme.alpha(Theme.text, m.containsMouse ? 0.2 : 0.08)

    Rectangle {
        id: screen_
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
        height: 66; radius: Theme.r(10); clip: true
        gradient: Gradient { GradientStop { position: 0; color: Theme.mix(Theme.surface2, Theme.accent, 0.3) } GradientStop { position: 1; color: Theme.surface2 } }
        Rectangle {
            id: pill
            readonly property int gap: card.s.attach ? 0 : 6
            readonly property int past: card.s.attach ? 12 : 0
            width: Math.min(parent.width - 12, row.implicitWidth + 18); height: 21 + past
            x: card.s.side === "left" ? 6 : (parent.width - width) / 2
            y: card.s.place === "bottom" ? parent.height - 21 - gap : gap - past
            radius: card.s.corners === "square" ? 0 : card.s.corners === "soft" ? 5 : 11
            color: card.ink; border.width: card.s.edge ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.25)
            Row {
                id: row
                x: (parent.width - width) / 2; y: pill.past; height: 21; spacing: 5
                Repeater {
                    model: card.s.workspaces ? 3 : 0
                    Rectangle {
                        required property int index
                        readonly property bool num: card.s.spaces === "numbers"
                        anchors.verticalCenter: parent.verticalCenter
                        width: num ? 11 : index === 0 ? 11 : 5; height: num ? 11 : 5; radius: card.s.corners === "round" ? height / 2 : card.s.corners === "soft" ? 3 : 0
                        color: index === 0 ? Theme.accent : Theme.alpha(Theme.text, 0.25)
                    }
                }
                Label { visible: card.s.day; height: 21; text: "Sun"; font.family: card.face; font.pixelSize: 9 * Fonts.scale(card.s.barFont); color: Theme.subtext }
                Label { height: 21; text: card.s.seconds ? "12:48:05" : "12:48"; font.family: card.face; font.pixelSize: 11 * Fonts.scale(card.s.barFont); font.weight: Font.Bold }
                Repeater {
                    model: card.s.info === "full" ? [Theme.green, Theme.blue, Theme.yellow] : []
                    Rectangle { required property color modelData; anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: modelData }
                }
                Label { visible: card.s.percent; height: 21; text: "46%"; font.family: card.face; font.pixelSize: 9 * Fonts.scale(card.s.barFont); color: Theme.subtext }
            }
        }
    }
    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 8; bottomMargin: 8 }
        Label { text: card.modelData.name; font.weight: Font.DemiBold; font.pixelSize: Theme.px(12); width: parent.width }
        Label { text: card.modelData.about; color: Theme.subtext; font.pixelSize: Theme.px(10); width: parent.width }
    }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.setStyle(card.modelData.id) }
}
