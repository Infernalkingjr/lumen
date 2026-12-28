import QtQuick
import QtQuick.Layouts

// The top of a page inside the control centre: back, a name, and a switch.
RowLayout {
    id: head
    property string title
    property string about
    property bool hasSwitch: true
    property bool hasBack: true
    property bool on: false
    property bool busy: false
    signal back()
    signal toggled()
    Layout.fillWidth: true
    spacing: 8
    IconButton { visible: head.hasBack; icon: "arrow_back"; onClicked: head.back() }
    ColumnLayout {
        spacing: 0; Layout.fillWidth: true
        Label { text: head.title; font.pixelSize: Theme.px(16); font.weight: Font.Bold; Layout.fillWidth: true }
        Label { visible: text !== ""; text: head.about; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
    }
    Icon { visible: head.busy; name: "progress_activity"; size: 17; color: Theme.subtext; RotationAnimation on rotation { running: head.busy; from: 0; to: 360; loops: Animation.Infinite; duration: 900 } }
    Switch { visible: head.hasSwitch; on: head.on; onToggled: head.toggled() }
}
