import QtQuick
import "BindRules.js" as Rules

// A shortcut as little keys
Row {
    id: caps
    property string key
    property var parts: key ? Rules.parts(key) : []
    spacing: 4
    Repeater {
        model: caps.parts
        Rectangle {
            required property string modelData
            width: Math.max(26, kl.implicitWidth + 14); height: 24; radius: Theme.r(7)
            color: Theme.alpha(Theme.text, 0.08); border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
            Label { id: kl; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold }
        }
    }
}
