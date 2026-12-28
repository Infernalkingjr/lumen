import QtQuick

// A Material Symbols picture by name, drawn the way Lumen draws them.
Text {
    property string name
    property real size: 20
    property bool filled: false
    text: name
    color: win.ink
    font.family: "Material Symbols Rounded"
    font.pixelSize: size
    font.variableAxes: ({ "FILL": filled ? 1 : 0, "wght": 450, "opsz": 24 })
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
    Accessible.ignored: true
}
