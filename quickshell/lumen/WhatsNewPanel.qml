import QtQuick
import QtQuick.Layouts

// What came with this version. Opens by itself after an update, and from Settings.
Item {
    id: root
    implicitWidth: Math.round(440 * Math.max(1, Prefs.textSize))
    implicitHeight: col.implicitHeight + 36
    Component.onCompleted: { Updates.askLogin(); Updates.askMore() }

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
        Extra {
            visible: Updates.loginAble
            icon: "lock"; title: "Login screen"
            about: done ? "You have the newest one" : "Asks for your password in a terminal window"
            done: Updates.loginHere && !Updates.loginNew; here: Updates.loginHere; busy: Updates.loginBusy
            onWanted: Updates.installLogin()
        }
        Repeater {
            model: Updates.extras.filter(x => !x.here || x.fresh)
            Extra {
                required property var modelData
                icon: modelData.icon; title: modelData.name
                about: busy ? "Installing it now. You can close this" : here ? "There's a new version" : modelData.about
                here: modelData.here; busy: Updates.moreBusy === modelData.id; wait: Updates.moreBusy !== ""
                onWanted: Updates.getMore(modelData.id)
            }
        }
        PillButton { Layout.alignment: Qt.AlignRight; text: "Done"; onClicked: Lumen.close() }
    }

    // something next to Lumen that can be installed or updated
    component Extra: Rectangle {
        id: extra
        property string icon
        property string title
        property string about
        property bool done
        property bool here
        property bool busy
        property bool wait       // another one is being installed
        signal wanted()
        Layout.fillWidth: true
        implicitHeight: inside.implicitHeight + 24; radius: Theme.r(16)
        color: Theme.surface
        border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
        RowLayout {
            id: inside
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 12 }
            spacing: 12
            Icon { name: extra.icon; size: 20; color: Theme.accent }
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { text: extra.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { text: extra.about; color: Theme.subtext; font.pixelSize: Theme.px(11); wrapMode: Text.Wrap; Layout.fillWidth: true }
            }
            PillButton {
                visible: !extra.done
                text: extra.here ? "Update" : "Install"; icon: "download"; primary: true
                busy: extra.busy; enabled: !extra.busy && !extra.wait
                onClicked: extra.wanted()
            }
        }
    }
}
