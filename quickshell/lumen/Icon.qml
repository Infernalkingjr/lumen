import QtQuick

// A Material Symbols glyph by name, e.g. Icon { name: "wifi" }.
Text {
    property string name
    property real size: 20
    property bool filled: false
    text: name
    textFormat: Text.PlainText
    color: Theme.text
    font.family: Theme.icons
    font.pixelSize: size
    font.variableAxes: ({ "FILL": filled ? 1 : 0, "wght": 450, "opsz": 24 })
    renderType: PanelSizes.blown ? Text.CurveRendering : Text.NativeRendering       // pixels can't be made bigger
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
}
