import QtQuick
import ".."

// Terminal: [ Save ], [x], and thin boxes with a plus on the corners
Item {
    id: e
    property var d
    readonly property string kind: d?.kind ?? ""
    readonly property bool on: d?.on ?? false
    component Sign: Text { color: Theme.muted; font.family: Theme.mono; font.pixelSize: 14; textFormat: Text.PlainText; renderType: Text.NativeRendering }
    // the brackets of a button
    Sign { visible: e.kind === "button"; anchors.verticalCenter: parent.verticalCenter; x: 1; text: "["; color: e.on ? Theme.accentFg : Theme.accent; font.pixelSize: Math.min(20, e.height * 0.6) }
    Sign { visible: e.kind === "button"; anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 1 } text: "]"; color: e.on ? Theme.accentFg : Theme.accent; font.pixelSize: Math.min(20, e.height * 0.6) }
    // a switch
    Sign { visible: e.kind === "switch"; anchors.centerIn: parent; text: e.on ? "[x]" : "[ ]"; color: e.on ? Theme.accent : Theme.muted; font.pixelSize: 17; font.weight: Font.Bold }
    // a slider in steps
    Repeater { model: e.kind === "slider" ? Math.floor(e.width / 9) : 0; Rectangle { required property int index; visible: x > 34 && x < e.width - 50; x: (index + 1) * 9; width: 2; height: e.height; color: Theme.bg } }
    // boxes
    Rectangle { visible: ["tile", "row", "card", "note"].includes(e.kind) && !(e.kind === "tile" && e.on); anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.overlay }
    Repeater {
        model: e.kind === "card" ? 4 : 0
        Rectangle {
            required property int index
            x: index % 2 ? e.width - 6 : -5; y: index > 1 ? e.height - 6 : -5; width: 11; height: 11; color: "transparent"
            Rectangle { x: 0; y: 5; width: 11; height: 1; color: Theme.text } Rectangle { x: 5; y: 0; width: 1; height: 11; color: Theme.text }
        }
    }
}
