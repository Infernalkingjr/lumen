import QtQuick
import Quickshell.Widgets

// Someone's picture, or their first letter. Groups have a sign of their own.
Item {
    id: f
    property string name
    property string symbol
    property int size: 34
    readonly property string src: symbol ? "" : Forum.faces[name] ?? ""
    implicitWidth: size; implicitHeight: size
    Rectangle { anchors.fill: parent; radius: Theme.r(width / 2); color: Theme.alpha(Theme.accent, 0.2); visible: f.src === "" }
    Icon { anchors.centerIn: parent; visible: f.symbol !== ""; name: f.symbol; size: f.size * 0.54; color: Theme.accent }
    Label { anchors.centerIn: parent; visible: !f.symbol && f.src === ""; text: f.name.charAt(0).toUpperCase(); color: Theme.accent; font.weight: Font.Bold; font.pixelSize: Theme.px(f.size * 0.42) }
    ClippingRectangle {
        anchors.fill: parent; radius: Theme.r(width / 2); color: "transparent"; visible: f.src !== ""
        Image { anchors.fill: parent; source: f.src ? "file://" + f.src : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(f.size * 2, f.size * 2) }
    }
}
