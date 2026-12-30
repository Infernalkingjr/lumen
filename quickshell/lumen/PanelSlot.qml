import QtQuick

// Loads one island panel while it's open and fades it in once the island has grown.
Loader {
    id: slot
    property string name
    property string mode
    property real grow: 1            // an extra makes it bigger or smaller
    readonly property bool open: mode === name
    active: open
    asynchronous: false
    width: implicitWidth; height: implicitHeight
    anchors.horizontalCenter: parent.horizontalCenter
    transformOrigin: Item.Top; scale: open ? grow : 1
    opacity: 0
    onLoaded: fadeIn.restart()
    NumberAnimation { id: fadeIn; target: slot; property: "opacity"; from: 0; to: 1; duration: Theme.ms(260); easing.type: Easing.OutCubic }
    onOpenChanged: if (!open) opacity = 0
}
