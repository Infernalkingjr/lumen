import QtQuick

// An icon and a few words on the bar: what most of the pieces in extras/ are
Item {
    id: b
    property var piece
    property string icon
    property string text
    property color tint: Theme.text
    property int most: 160           // as wide as it gets
    property bool fixed: false       // always that wide, on a bar that keeps its width
    property bool taps: false        // clicking it does something of its own
    property bool shown: text !== ""
    signal tapped()
    implicitWidth: row.implicitWidth; implicitHeight: 24
    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter; spacing: 5
        Icon { visible: b.icon !== ""; anchors.verticalCenter: parent.verticalCenter; name: b.icon; size: 15; filled: true; color: b.piece?.colourful ? b.tint : Theme.subtext }
        Label { anchors.verticalCenter: parent.verticalCenter; text: b.text; width: b.fixed && b.piece?.steady ? b.most : Math.min(implicitWidth, b.most); font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
    }
    MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: b.taps; cursorShape: Qt.PointingHandCursor; onClicked: b.tapped() }
}
