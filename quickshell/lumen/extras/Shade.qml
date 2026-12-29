import QtQuick
import ".."

// A shader over the wallpaper: 20 times a second, and only while somebody can see it.
ShaderEffect {
    id: s
    property var win
    property string frag
    property bool paints: true       // nothing of the wallpaper can be seen through it
    property int level: 1            // scenes 1, light 2, weather 3
    property bool moves: true
    property real sharp: 0.7
    property real time: 40
    property size res: Qt.size(width, height)
    layer.enabled: true; layer.smooth: true
    layer.textureSize: Qt.size(Math.max(1, width * sharp), Math.max(1, height * sharp))
    fragmentShader: Qt.resolvedUrl("../live/" + frag + ".frag.qsb")
    Timer { interval: 50; repeat: true; running: s.moves && s.win?.seen === true; onTriggered: s.time += 0.05 }
    Component.onCompleted: if (paints) win.whole++
    Component.onDestruction: if (paints && win) win.whole--
}
