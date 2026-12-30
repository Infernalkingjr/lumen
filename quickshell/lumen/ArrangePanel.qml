import QtQuick
import QtQuick.Layouts

// Extra: hold the island and it opens like this, to put its pieces where you want them. The same builder as in the settings
Item {
    implicitWidth: 720; implicitHeight: col.implicitHeight + 40
    focus: true
    Component.onCompleted: forceActiveFocus()
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
        spacing: 14
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Icon { name: "dashboard_customize"; size: 21; color: Theme.accent }
            Label { text: "What's on the island"; font.pixelSize: Theme.px(16); font.weight: Font.DemiBold; Layout.fillWidth: true }
            PillButton { visible: Prefs.built; text: "Back to normal"; icon: "undo"; onClicked: Prefs.set("pieces", []) }
            PillButton { text: "Done"; primary: true; onClicked: Lumen.close() }
        }
        BarBuilder { Layout.fillWidth: true }
    }
}
