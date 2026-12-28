import QtQuick
import QtQuick.Layouts

// The AIs on this computer, one of them picked, and where what it sees goes.
ColumnLayout {
    id: picker
    property string use: ""
    signal picked(string id)
    spacing: 4
    Repeater {
        model: win.account.ai.list
        Rectangle {
            id: row
            required property var modelData
            readonly property bool sel: picker.use === modelData.id
            Layout.fillWidth: true
            implicitHeight: words.implicitHeight + 20
            radius: 14
            color: sel ? win.veil(.11) : hover.hovered ? win.veil(.06) : "transparent"
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.name
            Accessible.checked: sel
            Accessible.onPressAction: picker.picked(modelData.id)
            Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: row.sel ? "radio_button_checked" : "radio_button_unchecked"; size: 19; color: row.sel ? theme.accent : win.soft }
            Column {
                id: words
                x: 42; width: parent.width - 54
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { width: parent.width; text: row.modelData.name; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 12
                    text: row.modelData.id === "claude" ? qsTr("Uses Haiku and your Claude plan.")
                        : (row.modelData.model ? qsTr("Uses %1.").arg(row.modelData.model) : qsTr("Uses the model OpenCode starts with.")) + " " + qsTr("Some free models keep what they're sent.")
                }
            }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: picker.picked(row.modelData.id) }
        }
    }
}
