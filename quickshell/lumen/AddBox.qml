import QtQuick

// A one-line text box for the desktop, which only takes the keyboard while the mouse or cursor is in it.
Rectangle {
    id: box
    property string hint: "Add something"
    property bool plain: false       // no background
    property color ink: Theme.text
    property real size: 12
    property int most: 200
    property bool live: false        // what is typed is used as it is typed, for searching
    readonly property string typed: input.text
    signal add(string text)
    signal typing(bool on)
    implicitHeight: plain ? 22 : 32; implicitWidth: 160; radius: Theme.r(height / 2)
    color: plain ? "transparent" : Theme.alpha(ink, input.activeFocus ? 0.1 : 0.06)
    HoverHandler { id: boxHover; cursorShape: Qt.IBeamCursor }
    Label { anchors { left: parent.left; right: parent.right; leftMargin: input.anchors.leftMargin; verticalCenter: parent.verticalCenter }
            visible: !input.text && !input.activeFocus; text: box.hint; color: Theme.alpha(box.ink, 0.55); font.pixelSize: box.size }
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: box.plain ? 0 : 14; rightMargin: box.plain ? 0 : 14 }
        verticalAlignment: TextInput.AlignVCenter
        clip: true; maximumLength: box.most
        color: box.ink; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
        font.family: Theme.font; font.pixelSize: box.size
        onAccepted: { const t = text.trim(); text = ""; if (t) box.add(t) }
        Keys.onEscapePressed: { text = ""; focus = false }
        // the desktop can only take the keyboard from a click in here, so be ready when the mouse arrives
        readonly property bool wants: boxHover.hovered || activeFocus
        onWantsChanged: box.typing(wants)
    }
}
