import QtQuick

// The forum in the island. Its button makes it a window.
Item {
    implicitWidth: Forum.on && !Zen.chatsOff ? 780 : 460
    implicitHeight: Forum.on && !Zen.chatsOff ? 540 : (view.item?.implicitHeight ?? 0) + 32
    Loader { id: view; anchors { fill: parent; margins: 14 } source: Zen.chatsOff ? "ZenForum.qml" : "ForumView.qml" }
}
