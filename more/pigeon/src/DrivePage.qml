import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: page

    DropArea {
        id: drop
        anchors.fill: parent
        onDropped: d => { if (d.hasUrls) win.uploadFiles(win.localPaths(d.urls)) }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.leftMargin: 8
            spacing: 14
            Text { text: "Drive"; color: win.ink; font.pixelSize: 19; font.weight: Font.DemiBold }
            Text { Layout.fillWidth: true; visible: win.driveFree >= 0; text: qsTr("%1 free").arg(win.size(win.driveFree)); color: win.soft; font.pixelSize: 13 }
            Item { Layout.fillWidth: true; visible: win.driveFree < 0 }
            Btn { text: qsTr("Upload"); icon: "upload"; primary: true; onClicked: { win.pickingFor = "drive"; core.pickFiles(qsTr("Upload to Drive")) } }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: win.driveFiles
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Rectangle {
                id: row
                required property var modelData
                width: list.width
                height: 46
                radius: 14
                color: rowHover.hovered ? win.veil(.06) : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData.name
                Icon {
                    x: 12; anchors.verticalCenter: parent.verticalCenter; size: 20; color: win.soft
                    name: { const k = row.modelData.type.split("/")[0]; return ({ video: "movie", image: "image", audio: "music_note" })[k] || (/zip|rar|7z|tar|java-archive/.test(row.modelData.type) ? "folder_zip" : "draft") }
                }
                Text { x: 46; width: side.x - x - 16; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideMiddle }
                Item { id: side; x: parent.width - 290 }
                Row {
                    visible: !rowHover.hovered
                    anchors.verticalCenter: parent.verticalCenter
                    x: side.x
                    Text { width: 110; text: row.modelData.shared ? qsTr("Link on") : ""; color: theme.accent; font.pixelSize: 12 }
                    Text { width: 80; text: win.size(row.modelData.size); color: win.soft; font.pixelSize: 12 }
                    Text { width: 86; horizontalAlignment: Text.AlignRight; text: win.shortDate(row.modelData.date, translator.language); color: win.soft; font.pixelSize: 12 }
                }
                HoverHandler { id: rowHover }
                Row {
                    visible: rowHover.hovered
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    IconBtn { icon: "link"; tip: qsTr("Copy link. Anyone with it can open the file."); onClicked: win.shareFile(row.modelData, false) }
                    IconBtn { icon: "mail"; tip: qsTr("Email the link"); onClicked: win.shareFile(row.modelData, true) }
                    IconBtn { visible: row.modelData.shared; icon: "link_off"; tip: qsTr("Turn the link off"); onClicked: win.unshareFile(row.modelData) }
                    IconBtn { icon: "open_in_new"; tip: qsTr("Open in browser"); onClicked: core.openLink(row.modelData.link) }
                    IconBtn { icon: "delete"; tip: qsTr("Delete"); onClicked: win.trashFile(row.modelData) }
                }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 10
                visible: list.count === 0
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "cloud"; size: 34; color: win.faint }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: win.soft; font.pixelSize: 14
                    text: win.driveLoading ? qsTr("Loading…") : win.driveProblem || qsTr("Drop files here to upload them.")
                }
            }
        }
    }
    Rectangle { anchors { fill: parent; margins: 8 } visible: drop.containsDrag; radius: 20; color: win.veil(.08); border.width: 2; border.color: theme.accent }
}
