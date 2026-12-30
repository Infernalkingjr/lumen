import QtQuick
import QtQuick.Layouts

// One setting: a name, a few words if they help, and its control on the right
Rectangle {
    id: row
    property string icon
    property string title
    property string about
    default property alias control: slot.data
    property alias below: more.data     // under the name, over the whole width
    // searching in the settings: only the ones with those words stay
    property string where            // more words it can be found by
    readonly property bool hit: Lumen.settingsFind === "" || (title + " " + about + " " + where).toLowerCase().includes(Lumen.settingsFind)
    property bool when: true         // its own reason to be there, instead of `visible`
    visible: when && hit
    border.width: Theme.style ? 0 : 1; Layout.fillWidth: true; Layout.preferredHeight: implicitHeight
    implicitHeight: more.implicitHeight > 0 ? 54 + more.implicitHeight + 12 : 54; radius: Theme.r(16)
    color: Theme.surface
    border.color: Theme.alpha(Theme.text, 0.08)
    Dress { kind: "row"; fill: row.color }
    RowLayout {
        anchors { left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 14 }
        height: 54
        spacing: 14
        Icon { name: row.icon; size: 20; color: Theme.subtext }
        ColumnLayout {
            spacing: 1; Layout.fillWidth: true
            Label { text: row.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
            Label { visible: text !== ""; text: row.about; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
        }
        RowLayout { id: slot; Layout.fillWidth: false }
    }
    ColumnLayout { id: more; anchors { left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 14 } y: 54 }
}
