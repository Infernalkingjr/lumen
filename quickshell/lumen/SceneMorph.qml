import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// While a scene is switched: a still picture of the old desktop lies over everything, then opens in a circle
// that grows out of the island, with the new desktop behind it.
Variants {
    model: Scenes.busy && Scenes.morph ? Quickshell.screens : []
    PanelWindow {
        id: win
        required property var modelData
        property bool told: false
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "lumen-morph"

        ScreencopyView {
            id: shot
            anchors.fill: parent
            captureSource: win.modelData
            live: false
            visible: false
            onHasContentChanged: if (hasContent && !win.told) { win.told = true; seen.start() }
        }
        // one more frame, so the picture is on the screen before anything changes behind it
        Timer { id: seen; interval: 50; onTriggered: Scenes.isCovered() }
        Item {
            id: hole
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                id: circle
                readonly property real cx: Prefs.side === "left" ? parent.width * 0.12 : Prefs.side === "right" ? parent.width * 0.88 : parent.width / 2
                readonly property real cy: Prefs.place === "bottom" ? parent.height : 0
                property real part: 0
                readonly property real far: 2.1 * Math.hypot(parent.width, parent.height)
                width: far * part; height: width; radius: width / 2
                x: cx - width / 2; y: cy - height / 2
            }
        }
        MultiEffect {
            id: old
            anchors.fill: parent
            visible: shot.hasContent
            source: shot
            maskEnabled: true
            maskSource: hole
            maskInverted: true
            maskThresholdMin: 0.5; maskSpreadAtMin: 0.5
            // the old desktop sinks back a little as it goes
            scale: 1 + 0.04 * circle.part
        }
        Connections { target: Scenes; function onReveal() { opening.start() } }
        NumberAnimation { id: opening; target: circle; property: "part"; to: 1; duration: 1150; easing.type: Easing.InOutCubic }
    }
}
