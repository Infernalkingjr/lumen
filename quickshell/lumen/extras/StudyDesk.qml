import QtQuick
import QtQuick.Layouts
import ".."

// One window for the school tools that are on, each on a page of its own
ExtraWindow {
    id: win
    readonly property var all: ({ homework: "PageWork", cards: "PageCards", grades: "PageGrades", solver: "PageSolve", graph: "PageGraph", formulas: "PageFormulas", elements: "PageElements", cite: "PageCite" })
    readonly property var pages: Object.keys(all).filter(id => Extras.on(id))
    readonly property string at: Extras.windows.filter(id => all[id]).pop() ?? ""
    property string page: ""
    onAtChanged: turn()
    Component.onCompleted: turn()
    // only one of them is open at a time
    function turn() { if (!at) return; page = at; if (Extras.windows.filter(id => all[id]).length > 1) Qt.callLater(only) }
    function only() { if (at) Extras.windows = Extras.windows.filter(id => !all[id] || id === at) }
    function go(id) { Extras.windows = [...Extras.windows.filter(w => !all[w]), id] }
    readonly property bool rail: pages.length > 1
    extra: page; title: Extras.get(page)?.name ?? "School"; implicitWidth: rail ? 900 : 724; implicitHeight: 640
    RowLayout {
        anchors.fill: parent; spacing: 18
        ColumnLayout {
            visible: win.rail; Layout.preferredWidth: 158; Layout.fillWidth: false; Layout.fillHeight: true; spacing: 3
            Repeater {
                model: win.pages
                Rectangle {
                    id: tab
                    required property string modelData
                    readonly property bool on: win.page === modelData
                    Layout.fillWidth: true; implicitHeight: 38; radius: Theme.r(13); color: on ? Theme.alpha(Theme.accent, 0.18) : over.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
                    Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; name: Extras.get(tab.modelData).icon; size: 18; filled: tab.on; color: tab.on ? Theme.accent : Theme.subtext }
                    Label { x: 38; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; text: Extras.get(tab.modelData).tab; font.weight: tab.on ? Font.DemiBold : Font.Medium; color: tab.on ? Theme.text : Theme.subtext }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.go(tab.modelData) }
                }
            }
            Item { Layout.fillHeight: true }
        }
        Loader { Layout.fillWidth: true; Layout.fillHeight: true; focus: true; source: win.page ? win.all[win.page] + ".qml" : "" }
    }
}
