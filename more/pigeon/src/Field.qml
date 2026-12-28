import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: field
    color: win.ink
    placeholderTextColor: win.soft
    selectionColor: theme.accent
    selectedTextColor: theme.accentForeground
    font.pixelSize: 14
    leftPadding: 14
    rightPadding: 14
    implicitHeight: 38
    selectByMouse: true
    Accessible.name: placeholderText
    background: Rectangle {
        radius: 12
        color: win.veil(field.activeFocus ? .11 : .06)
        border.width: field.activeFocus ? 2 : 0
        border.color: theme.accent
    }
}
