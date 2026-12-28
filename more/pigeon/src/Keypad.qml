import QtQuick

// 1 to 9, *, 0 and #.
Grid {
    id: pad
    property real size: 52
    signal pressed(string key)
    columns: 3
    spacing: 8
    Repeater {
        model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
        Rectangle {
            required property string modelData
            objectName: "key" + modelData
            width: pad.size * 1.35; height: pad.size * .8; radius: height / 2
            color: win.veil(tap.pressed ? .2 : hover.hovered ? .12 : .06)
            Accessible.role: Accessible.Button
            Accessible.name: modelData
            Accessible.onPressAction: pad.pressed(modelData)
            Text { anchors.centerIn: parent; text: parent.modelData; color: win.ink; font.pixelSize: 18; font.weight: Font.Medium }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: tap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: pad.pressed(parent.modelData) }
        }
    }
}
