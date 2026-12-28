import QtQuick

// An on/off switch with its label.
Item {
    id: toggle
    property string text: ""
    property string note: ""
    property bool on: false
    signal clicked()
    implicitHeight: words.implicitHeight + 16
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.checked: on
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Column {
        id: words
        anchors { left: parent.left; right: knob.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 3
        Text { width: parent.width; text: toggle.text; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight }
        Text { width: parent.width; visible: text !== ""; text: toggle.note; color: win.soft; font.pixelSize: 12; wrapMode: Text.Wrap }
    }
    Rectangle {
        id: knob
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 40; height: 22; radius: 11
        color: toggle.on ? theme.accent : win.veil(.16)
        border.width: toggle.activeFocus ? 2 : 0
        border.color: win.ink
        Rectangle { x: toggle.on ? 21 : 3; y: 3; width: 16; height: 16; radius: 8; color: toggle.on ? theme.accentForeground : win.soft }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: toggle.clicked() }
}
