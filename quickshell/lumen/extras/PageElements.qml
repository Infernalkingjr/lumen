import QtQuick
import QtQuick.Layouts
import ".."
import "elements.js" as Table

// The periodic table. Point at one, or type its name, sign or number
ColumnLayout {
    id: p
    property var at: Table.ALL[0]
    property var found: []
    readonly property var inks: ({ a: Theme.red, e: Theme.mix(Theme.red, Theme.yellow, 0.6), t: Theme.blue, p: Theme.cyan, m: Theme.green, n: Theme.yellow, h: Theme.mix(Theme.yellow, Theme.green, 0.5), g: Theme.magenta, l: Theme.accent2, c: Theme.mix(Theme.magenta, Theme.red, 0.5), u: Theme.overlay })
    spacing: 14
    ToolHead { title: "Periodic table"; about: "Masses in brackets are the best known kind, because none is stable"; Entry { implicitWidth: 170; implicitHeight: 32; hint: "Iron, Fe or 26"; focus: true; Component.onCompleted: input.forceActiveFocus(); onTyped: t => { p.found = Table.find(t); if (p.found.length) p.at = p.found[0] } } }
    RowLayout {
        Layout.fillWidth: true; spacing: 18
        Rectangle {
            implicitWidth: 104; implicitHeight: 104; radius: Theme.r(18); color: Theme.alpha(p.inks[p.at.family], 0.22)
            Label { x: 11; y: 8; text: p.at.n; color: Theme.subtext; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold }
            Label { anchors.centerIn: parent; text: p.at.symbol; font.family: Theme.big; font.pixelSize: Theme.px(44); font.weight: Font.Bold }
        }
        ColumnLayout {
            spacing: 3; Layout.fillWidth: true
            Label { text: p.at.name; font.family: Theme.big; font.pixelSize: Theme.px(26); font.weight: Font.Bold }
            Label { text: Table.FAMILY[p.at.family]; color: p.inks[p.at.family]; font.weight: Font.DemiBold }
            Label { text: "Mass " + p.at.mass + ",  period " + p.at.period + (p.at.group ? ",  group " + p.at.group : "") + ",  " + p.at.n + (p.at.n === 1 ? " proton" : " protons"); color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
    }
    Item {
        id: grid
        Layout.fillWidth: true; Layout.fillHeight: true
        readonly property real one: Math.min(width / 18, 40)
        Repeater {
            model: Table.ALL
            Rectangle {
                id: el
                required property var modelData
                readonly property bool lit: !p.found.length || p.found.includes(modelData)
                x: (modelData.col - 1) * grid.one; y: (modelData.row - 1) * grid.one - (modelData.row > 8 ? grid.one * 0.6 : 0); width: grid.one - 3; height: width; radius: Theme.r(8)
                color: Theme.alpha(p.inks[modelData.family], p.at === modelData ? 0.75 : 0.24); opacity: lit ? 1 : 0.22
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 2; text: el.modelData.n; font.pixelSize: 8; color: Theme.subtext }
                Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 } text: el.modelData.symbol; font.pixelSize: 14; font.weight: Font.DemiBold }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: p.at = el.modelData }
            }
        }
    }
    Flow { Layout.fillWidth: true; spacing: 12; Repeater { model: Object.keys(Table.FAMILY); Row { required property string modelData; spacing: 5; Rectangle { width: 9; height: 9; radius: 4.5; anchors.verticalCenter: parent.verticalCenter; color: p.inks[parent.modelData] } Label { text: Table.FAMILY[parent.modelData]; font.pixelSize: Theme.px(11); color: Theme.subtext } } } }
}
