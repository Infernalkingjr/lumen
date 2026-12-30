import QtQuick
import ".."

// A line to type in
Rectangle {
    id: f
    property alias text: input.text
    property alias input: input
    property string hint
    property bool wrong: false
    property bool mono: false
    property int most: 200
    property real size: 13
    signal typed(string text)
    signal enter(string text)
    implicitHeight: 36; implicitWidth: 160; radius: Theme.r(12); color: Theme.alpha(Theme.text, input.activeFocus ? 0.1 : 0.07); border.width: wrong ? 1 : 0; border.color: Theme.red
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: f.most; activeFocusOnTab: true
        color: Theme.text; font.family: f.mono ? Theme.mono : Theme.font; font.pixelSize: Theme.px(f.size); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
        onTextEdited: f.typed(text)
        onAccepted: f.enter(text)
        Label { visible: !input.text; anchors { fill: parent; leftMargin: input.leftPadding } text: f.hint; color: Theme.muted; font.pixelSize: Theme.px(f.size) }
    }
}
