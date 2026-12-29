import QtQuick

Text {
    property string name
    property real size: 20
    text: name; textFormat: Text.PlainText; color: Look.text
    font.family: "Material Symbols Rounded"; font.pixelSize: size; font.variableAxes: ({ "FILL": 1, "wght": 450, "opsz": 24 })
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
}
