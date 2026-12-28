import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: box
    readonly property bool ownKeys: true
    implicitHeight: 38
    font.pixelSize: 14
    contentItem: Text {
        leftPadding: 14
        text: box.displayText
        color: win.ink
        font: box.font
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    indicator: Icon { x: box.width - width - 10; anchors.verticalCenter: parent.verticalCenter; name: "expand_more"; size: 18; color: win.soft }
    background: Rectangle {
        radius: 12
        color: win.veil(.06)
        border.width: box.activeFocus ? 2 : 0
        border.color: theme.accent
    }
    delegate: ItemDelegate {
        id: choice
        required property int index
        width: box.width
        height: 34
        highlighted: box.highlightedIndex === index
        contentItem: Text { text: box.textAt(choice.index); color: win.ink; font.pixelSize: 14; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        background: Rectangle { color: choice.highlighted ? win.veil(.1) : "transparent"; radius: 10 }
    }
    popup: Popup {
        y: box.height + 2
        width: box.width
        padding: 4
        implicitHeight: Math.min(260, contentItem.implicitHeight + 8)
        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: box.popup.visible ? box.delegateModel : null }
        background: Rectangle { color: win.raised; radius: 12 }
    }
}
