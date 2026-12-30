import QtQuick
import ".."

// A line to write in
Rectangle {
    id: f
    property alias text: input.text
    property alias input: input
    property string about
    property bool wrong: false
    signal edited(string text)
    signal entered()
    implicitHeight: 34; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07); border.width: wrong ? 1 : 0; border.color: Theme.yellow
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 400; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
        onTextEdited: f.edited(text)
        onAccepted: f.entered()
        Label { visible: !input.text; anchors.fill: parent; text: f.about; color: Theme.muted; font.pixelSize: Theme.px(12) }
    }
}
