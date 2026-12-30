import QtQuick
import ".."

// A thin box around the island. The name of what's open sits in its upper line, and closed it's between two brackets
SkinBox {
    id: s
    component Bit: Text { textFormat: Text.PlainText; font.family: Theme.mono; font.pixelSize: 13; color: Theme.muted; renderType: Text.NativeRendering }
    Rectangle { visible: !s.shut; anchors { fill: parent; margins: 5; topMargin: s.head ? 12 : 5 } color: "transparent"; border.width: 1; border.color: Theme.overlay }
    Rectangle { visible: s.shut; y: s.win.bottom && s.hangs ? 0 : parent.height - 1; width: parent.width; height: 1; color: Theme.overlay }
    Bit { visible: s.shut; x: 2; height: parent.height; verticalAlignment: Text.AlignVCenter; text: "["; color: Theme.accent; font.pixelSize: 17 }
    Bit { visible: s.shut; anchors.right: parent.right; anchors.rightMargin: 2; height: parent.height; verticalAlignment: Text.AlignVCenter; text: "]"; color: Theme.accent; font.pixelSize: 17 }
    Rectangle {
        visible: s.open; x: 18; y: 3; width: name.implicitWidth + 12; height: 18; color: Theme.ground
        Bit { id: name; x: 6; anchors.verticalCenter: parent.verticalCenter; text: s.title.toLowerCase(); color: Theme.accent; font.weight: Font.Bold }
    }
    Rectangle {
        visible: s.open; anchors { right: parent.right; rightMargin: 18 } y: 3; width: esc.implicitWidth + 12; height: 18; color: Theme.ground
        Bit { id: esc; x: 6; anchors.verticalCenter: parent.verticalCenter; text: "esc"; color: m.containsMouse ? Theme.text : Theme.muted }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Lumen.close() }
    }
}
