import QtQuick
import Quickshell.Widgets

// The chosen picture, cropped to fit. A click shows the next one from a folder.
ClippingRectangle {
    id: v
    property color ink: Theme.text
    color: Photo.source ? "transparent" : Theme.alpha(ink, 0.08)
    Image {
        anchors.fill: parent
        source: Photo.source; fillMode: Image.PreserveAspectCrop; asynchronous: true; autoTransform: true; retainWhileLoading: true
        sourceSize.width: v.width * 2
    }
    Column {
        visible: Photo.note !== ""
        anchors.centerIn: parent; width: parent.width - 24; spacing: 8
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "add_photo_alternate"; size: 34; color: v.ink }
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 3; text: Photo.path ? Photo.note : "Choose a picture"; color: v.ink; font.pixelSize: 12; font.weight: Font.Medium }
    }
    MouseArea {
        anchors.fill: parent; enabled: Photo.note !== "" || Photo.many
        cursorShape: Qt.PointingHandCursor
        onClicked: Photo.note ? Lumen.openStudio("widgets") : Photo.next()
    }
}
