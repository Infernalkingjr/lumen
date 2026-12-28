import QtQuick
import QtQuick.Layouts

// What came with this version. Opens by itself after an update, and from Settings.
Item {
    id: root
    implicitWidth: Math.round(440 * Math.max(1, Prefs.textSize))
    implicitHeight: col.implicitHeight + 36
    Component.onCompleted: Updates.askLogin()

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 14
        RowLayout {
            Layout.fillWidth: true
            Label { text: "What's new"; font.pixelSize: Theme.px(20); font.weight: Font.Bold; Layout.fillWidth: true }
            Label { text: "Lumen " + Updates.mine; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: Updates.myNotes
                RowLayout {
                    required property string modelData
                    Layout.fillWidth: true; spacing: 10
                    Rectangle { implicitWidth: 6; implicitHeight: 6; radius: 3; color: Theme.accent; Layout.alignment: Qt.AlignTop; Layout.topMargin: 6 }
                    Label { text: parent.modelData; wrapMode: Text.Wrap; Layout.fillWidth: true }
                }
            }
        }
        Rectangle {
            visible: Updates.loginAble
            Layout.fillWidth: true
            implicitHeight: login.implicitHeight + 24; radius: Theme.r(16)
            color: Theme.surface
            border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
            RowLayout {
                id: login
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 12 }
                spacing: 12
                Icon { name: "lock"; size: 20; color: Theme.accent }
                ColumnLayout {
                    spacing: 1; Layout.fillWidth: true
                    Label { text: "Login screen"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Label {
                        text: Updates.loginHere && !Updates.loginNew ? "You have the newest one" : "Asks for your password in a terminal window"
                        color: Theme.subtext; font.pixelSize: Theme.px(11); wrapMode: Text.Wrap; Layout.fillWidth: true
                    }
                }
                PillButton {
                    visible: !Updates.loginHere || Updates.loginNew
                    text: Updates.loginHere ? "Update" : "Install"; icon: "download"; primary: true
                    busy: Updates.loginBusy; enabled: !Updates.loginBusy
                    onClicked: Updates.installLogin()
                }
            }
        }
        PillButton { Layout.alignment: Qt.AlignRight; text: "Done"; onClicked: Lumen.close() }
    }
}
