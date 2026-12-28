import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "AppSchema.js" as Schema

Rectangle {
    id: card
    property var n
    property bool popup: false
    implicitHeight: col.implicitHeight + 24
    radius: Theme.r(Theme.radiusSmall + 4)
    color: popup ? Theme.alpha(Theme.bg, 0.9) : Theme.alpha(Theme.text, 0.06)
    border.width: popup ? 1 : 0
    border.color: n?.urgency === NotificationUrgency.Critical ? Theme.red : Theme.alpha(Theme.text, 0.08)

    RowLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 12
        Item {
            id: pic
            Layout.alignment: Qt.AlignTop
            implicitWidth: 36; implicitHeight: 36
            readonly property string src: (/^(\/|file:|image:)/.test(card.n?.image ?? "") ? card.n.image : "") || (card.n?.appIcon ? (Quickshell.iconPath(card.n.appIcon, true) || "") : "")
            Rectangle { anchors.fill: parent; radius: Theme.r(10); color: Theme.alpha(Theme.accent, 0.18); visible: pic.src === "" }
            Icon { anchors.centerIn: parent; name: card.n?.symbol || "notifications"; color: card.n?.sticky ? Theme.red : Theme.accent; size: 20; visible: pic.src === "" }
            ClippingRectangle {
                anchors.fill: parent; radius: Theme.r(10); color: "transparent"; visible: pic.src !== ""
                Image { anchors.fill: parent; source: pic.src; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(72, 72) }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Label { text: card.n?.appName ?? ""; font.pixelSize: Theme.px(11); color: Theme.subtext; Layout.fillWidth: true }
                Icon {
                    name: "close"; size: 16; color: Theme.subtext
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                        onClicked: card.popup ? Notifs.dismissPopup(card.n) : card.n.dismiss()
                    }
                }
            }
            Label { text: card.n?.summary ?? ""; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold; Layout.fillWidth: true }
            Label {
                text: card.n?.plain ? card.n.body : Schema.markup(card.n?.body ?? ""); visible: text !== ""
                textFormat: card.n?.plain ? Text.PlainText : Text.StyledText // connected apps send plain text only
                wrapMode: Text.Wrap; maximumLineCount: 4
                font.pixelSize: Theme.px(12); color: Theme.subtext; Layout.fillWidth: true
            }
            Flow {
                Layout.fillWidth: true; Layout.topMargin: 4
                spacing: 6
                visible: (card.n?.actions?.length ?? 0) > 0
                Repeater {
                    model: card.n?.actions ?? []
                    Rectangle {
                        required property var modelData
                        implicitWidth: al.implicitWidth + 22; implicitHeight: 28; radius: Theme.r(14)
                        color: am.containsMouse ? Theme.accent : Theme.alpha(Theme.accent, 0.18)
                        Label { id: al; anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: Theme.px(12)
                                color: am.containsMouse ? Theme.accentFg : Theme.text }
                        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: parent.modelData.invoke() }
                    }
                }
            }
        }
    }
}
