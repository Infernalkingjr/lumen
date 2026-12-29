import QtQuick

// The forum in the island. Its button makes it a window.
Item {
    implicitWidth: Forum.on ? 780 : 460
    implicitHeight: Forum.on ? 540 : view.implicitHeight + 32
    ForumView { id: view; anchors { fill: parent; margins: 14 } }
}
