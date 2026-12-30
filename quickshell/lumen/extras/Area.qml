import QtQuick
import ".."

// More than one line to type in
Rectangle {
    id: a
    property alias text: box.text
    property alias box: box
    property string hint
    radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.06); implicitHeight: 160; implicitWidth: 300
    Flickable {
        id: fl
        anchors { fill: parent; margins: 14 } clip: true; contentHeight: box.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        function show(r) { if (contentY >= r.y) contentY = r.y; else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height }
        TextEdit {
            id: box
            width: fl.width; height: Math.max(implicitHeight, fl.height); wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            onCursorRectangleChanged: fl.show(cursorRectangle)
            Label { visible: !box.text; width: parent.width; text: a.hint; color: Theme.muted; wrapMode: Text.Wrap }
        }
    }
}
