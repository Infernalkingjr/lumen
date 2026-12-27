import QtQuick
import Quickshell.Widgets

// The picked apps as icons, or a way to pick some.
Item {
    id: g
    property real size: 44           // of an icon
    property real gap: 16
    property real rows: gap          // space between rows
    property int columns: 3
    property color plate: "transparent"
    property real plateRadius: 14
    property real pad: 0             // plate around the icon
    property color ink: Theme.text
    property bool names: false
    readonly property int count: Picks.apps.length
    readonly property real cell: size + pad * 2
    implicitWidth: count ? Math.min(columns, count) * (cell + gap) - gap : 150
    implicitHeight: count ? Math.ceil(count / columns) * (cell + rows + (names ? 16 : 0)) - rows : 64
    Grid {
        columns: g.columns; columnSpacing: g.gap; rowSpacing: g.rows
        Repeater {
            model: Picks.apps
            Item {
                id: app
                required property var modelData
                width: g.cell; height: g.cell + (g.names ? 16 : 0)
                Rectangle {
                    width: g.cell; height: g.cell; radius: g.plateRadius
                    color: ma.containsMouse && g.pad ? Qt.lighter(g.plate, 1.25) : g.plate
                    scale: ma.pressed ? 0.92 : ma.containsMouse && !g.pad ? 1.08 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }
                    IconImage { anchors.centerIn: parent; implicitSize: g.size; source: Picks.icon(app.modelData); asynchronous: true }
                }
                Label { visible: g.names; y: g.cell + 3; x: -g.gap / 2; width: g.cell + g.gap; horizontalAlignment: Text.AlignHCenter; text: app.modelData.name; color: g.ink; font.pixelSize: Theme.px(11); font.weight: Font.Medium }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Picks.run(app.modelData) }
            }
        }
    }
    Column {
        visible: g.count === 0
        anchors.centerIn: parent; spacing: 6
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "add_circle"; size: 30; color: g.ink }
        Label { text: "Pick some apps"; color: g.ink; font.pixelSize: Theme.px(12); font.weight: Font.Medium }
    }
    MouseArea { visible: g.count === 0; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Lumen.openStudio("widgets") }
}
