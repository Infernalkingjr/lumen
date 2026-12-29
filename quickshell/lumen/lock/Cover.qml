import QtQuick
import QtQuick.Effects

// The cover of the song over everything, so soft that only its colours are left, and slowly turning. Drawn tiny and stretched: it costs next to nothing.
Item {
    id: root
    property string url
    property bool turning: true
    readonly property bool ready: a.status === Image.Ready || b.status === Image.Ready
    property bool first: true
    onUrlChanged: { if (!url) return; first = !first; (first ? a : b).source = url }
    Component.onCompleted: if (url) a.source = url
    Item {
        id: tiny
        width: 256; height: 144; anchors.centerIn: parent; scale: Math.max(root.width / width, root.height / height)
        layer.enabled: true; layer.smooth: true
        layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 48; saturation: 0.35; brightness: -0.08 }
        component Art: Image { sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true; anchors.centerIn: parent; width: 330; height: 330; Behavior on opacity { NumberAnimation { duration: Look.ms(1100) } } }
        Art { id: a; opacity: root.first && status === Image.Ready ? 1 : 0; rotation: turn.angle }
        Art { id: b; opacity: !root.first && status === Image.Ready ? 1 : 0; rotation: turn.angle }
        Item {
            anchors.fill: parent; opacity: 0.55
            Image { source: root.url; sourceSize: Qt.size(128, 128); asynchronous: true; width: 190; height: 190; x: 120; y: -30; rotation: -1.7 * turn.angle }
        }
    }
    Timer { id: turn; property real angle: 0; interval: 50; repeat: true; running: root.turning && root.visible && !Look.calm; onTriggered: angle = (angle + 0.22) % 3600 }
}
