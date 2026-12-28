import QtQuick

// The buttons of a connected app's widget or activity.
Row {
    id: b
    property string app
    property string from
    property var actions: []
    spacing: 6
    Repeater {
        model: b.actions
        Rectangle {
            id: btn
            required property var modelData
            readonly property color fg: ma.containsMouse ? Theme.accentFg : Theme.text
            implicitHeight: 28; implicitWidth: row.implicitWidth + (modelData.label ? 22 : 12); radius: Theme.r(14)
            color: ma.containsMouse ? Theme.accent : Theme.alpha(Theme.accent, 0.18)
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 5
                Icon { visible: btn.modelData.icon !== ""; name: btn.modelData.icon; size: 16; color: btn.fg; anchors.verticalCenter: parent.verticalCenter }
                Label { visible: text !== ""; text: btn.modelData.label; font.pixelSize: Theme.px(12); color: btn.fg; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Apps.run(b.app, btn.modelData.id, b.from) }
        }
    }
}
