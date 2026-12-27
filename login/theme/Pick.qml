import QtQuick

// A quiet button: icon and/or text, with an optional menu of choices.
Item {
    id: pick
    required property var look          // the root item: colours and scale
    property string icon
    property string text
    property string tip                // shown below icon-only buttons
    property var choices: []           // list of names; empty means a plain button
    property int current: -1
    property bool menuUp: false
    property bool filled: false        // a pill with an edge
    property color tint: look.subtext  // when nothing points at it
    property real fontSize: 14
    property int weight: Font.Medium
    property bool open: false
    property int sel: -1
    readonly property real s: look.s
    signal clicked()
    signal picked(int index)
    signal done()                      // menu closed, give the focus back

    function press() {
        if (choices.length === 0) { clicked(); return }
        if (open) { close(); return }
        sel = current
        open = true
        forceActiveFocus()
    }
    function close() { open = false; done() }
    function choose(i) {
        if (i >= 0 && i < choices.length) picked(i)
        close()
    }

    implicitWidth: row.implicitWidth + (text === "" ? 22 : 28) * s
    implicitHeight: 42 * s
    activeFocusOnTab: visible
    z: open ? 10 : 0
    onActiveFocusChanged: if (!activeFocus) open = false

    Keys.onPressed: e => {
        e.accepted = true
        const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space
        if (open && e.key === Qt.Key_Down) sel = (sel + 1) % choices.length
        else if (open && e.key === Qt.Key_Up) sel = (sel + choices.length - 1) % choices.length
        else if (open && enter) choose(sel)
        else if (enter) press()
        else if (e.key === Qt.Key_Escape) close()
        else e.accepted = false
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: pick.look.alpha(pick.look.ink, (pick.filled ? 0.07 : 0) + (mouse.pressed ? 0.16 : mouse.containsMouse || pick.open ? 0.1 : 0))
        border.width: pick.activeFocus && !pick.open ? 2 : pick.filled ? 1 : 0
        border.color: pick.activeFocus || pick.open ? pick.look.accent : pick.look.alpha(pick.look.ink, 0.12)
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8 * pick.s
        Icon {
            visible: pick.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: pick.icon; size: 20 * pick.s; color: pick.filled ? pick.look.accent : label.color
        }
        Text {
            id: label
            visible: text !== ""
            width: Math.min(implicitWidth, 220 * pick.s)
            anchors.verticalCenter: parent.verticalCenter
            text: pick.text; textFormat: Text.PlainText; elide: Text.ElideRight
            color: mouse.containsMouse || pick.open || pick.activeFocus || pick.weight > Font.Medium ? pick.look.ink : pick.tint
            font { family: pick.look.fontName; pixelSize: pick.fontSize * pick.s; weight: pick.weight }
        }
        Icon {
            visible: pick.choices.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: "down"; size: 16 * pick.s; color: pick.look.subtext
            rotation: pick.menuUp ? 180 : 0
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: pick.press()
    }

    Text {
        anchors { top: parent.bottom; topMargin: 4 * pick.s; horizontalCenter: parent.horizontalCenter }
        visible: pick.tip !== "" && (mouse.containsMouse || pick.activeFocus)
        text: pick.tip
        color: pick.look.ink
        font { family: pick.look.fontName; pixelSize: 13 * pick.s }
    }

    Rectangle {
        id: menu
        visible: opacity > 0
        opacity: pick.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        x: pick.menuUp ? 0 : (pick.width - width) / 2
        y: pick.menuUp ? -height - 8 * pick.s : pick.height + 8 * pick.s
        width: Math.max(220 * pick.s, items.widest + 12 * pick.s)
        height: items.height + 12 * pick.s
        radius: 18 * pick.s
        color: pick.look.surface
        border { width: 1; color: pick.look.alpha(pick.look.ink, 0.1) }
        MouseArea { anchors.fill: parent } // clicks on the edge don't fall through
        Column {
            id: items
            property real widest: 0
            x: 6 * pick.s; y: 6 * pick.s
            width: parent.width - 12 * pick.s
            Repeater {
                model: pick.choices
                Rectangle {
                    id: item
                    required property string modelData
                    required property int index
                    width: items.width; height: 40 * pick.s; radius: 12 * pick.s
                    color: pick.sel === index ? pick.look.alpha(pick.look.ink, 0.1) : "transparent"
                    Component.onCompleted: items.widest = Math.max(items.widest, name.implicitWidth + 62 * pick.s)
                    Text {
                        id: name
                        anchors { left: parent.left; leftMargin: 14 * pick.s; verticalCenter: parent.verticalCenter }
                        text: item.modelData; textFormat: Text.PlainText
                        color: pick.look.ink
                        font { family: pick.look.fontName; pixelSize: 14 * pick.s }
                    }
                    Icon {
                        anchors { right: parent.right; rightMargin: 14 * pick.s; verticalCenter: parent.verticalCenter }
                        visible: pick.current === item.index
                        name: "check"; size: 16 * pick.s; color: pick.look.accent
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: pick.open
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: pick.sel = item.index
                        onClicked: pick.choose(item.index)
                    }
                }
            }
        }
    }
}
