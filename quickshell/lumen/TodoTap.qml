import QtQuick

// Goes in a task's circle, which ticks it, or in its title, which opens it in Pigeon.
Item {
    id: tap
    property var row
    property bool title: false
    anchors { fill: parent; margins: title ? 0 : -6 }
    TapHandler { onTapped: if (tap.title) Todo.open(tap.row); else Todo.toggle(tap.row) }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
