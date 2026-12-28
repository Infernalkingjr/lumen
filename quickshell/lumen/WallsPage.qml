import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets

// Your wallpapers in ~/Pictures/Wallpapers.
ColumnLayout {
    spacing: 10
    Component.onCompleted: Lumen.makeThumbs()

    RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            Label { text: "Wallpapers"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
            Label { text: folder.count + " in ~/Pictures/Wallpapers · right-click one to delete it"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        PillButton { icon: "shuffle"; text: "Random"; onClicked: Lumen.lumen(["wall", "random"]) }
        PillButton { icon: "folder_open"; text: "Folder"; onClicked: { Lumen.close(); Quickshell.execDetached(["nautilus", Lumen.wallDir]) } }
        PillButton { icon: "travel_explore"; text: "Get more"; primary: true; onClicked: Lumen.studioTab = "discover" }
    }

    FolderListModel {
        id: folder
        folder: "file://" + Lumen.wallDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp", "*.gif", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.m4v",
                      "*.JPG", "*.JPEG", "*.PNG", "*.GIF", "*.MP4", "*.WEBM"]
        showDirs: false
        sortField: FolderListModel.Time
    }

    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.floor(width / 3)
        cellHeight: Math.floor(cellWidth * 9 / 16) + 4
        model: folder
        delegate: Item {
            id: cell
            required property string filePath
            required property string fileName
            readonly property bool sel: Lumen.wallpaper === filePath
            width: grid.cellWidth; height: grid.cellHeight
            ClippingRectangle {
                anchors { fill: parent; margins: 5 }
                radius: Theme.r(14)
                color: Theme.surface2
                scale: ma.pressed ? 0.96 : ma.containsMouse ? 1.03 : 1
                Behavior on scale { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
                z: ma.containsMouse ? 1 : 0
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(480, 270)
                    // the cached thumbnail, or the real file until the thumbnail exists
                    source: Lumen.thumbsVersion >= 0 ? Lumen.thumb(cell.filePath) : ""
                    onStatusChanged: if (status === Image.Error) source = "file://" + cell.filePath
                }
                Rectangle {
                    anchors.fill: parent; radius: Theme.r(14)
                    color: "transparent"
                    border.width: cell.sel ? 3 : 0
                    border.color: Theme.accent
                }
                // animated walls get a little badge
                Rectangle {
                    readonly property string kind: Lumen.wallKind(cell.filePath)
                    visible: kind !== "image"
                    anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                    width: badge.implicitWidth + 14; height: 22; radius: Theme.r(11)
                    color: Theme.alpha(Theme.bg, 0.75)
                    Row {
                        id: badge; anchors.centerIn: parent; spacing: 3
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: parent.parent.kind === "live" ? "auto_awesome" : parent.parent.kind === "gif" ? "gif" : "play_arrow"
                            size: 14; filled: true; color: Theme.text
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.parent.kind === "live" ? "Live" : parent.parent.kind === "gif" ? "GIF" : "Video"
                            font.pixelSize: Theme.px(10); font.weight: Font.DemiBold
                        }
                    }
                }
                Rectangle {
                    visible: cell.sel
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 24; height: 24; radius: Theme.r(12); color: Theme.accent
                    Icon { anchors.centerIn: parent; name: "check"; size: 16; color: Theme.accentFg }
                }
                MouseArea {
                    id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton) confirm.visible = true;
                        else Lumen.setWallpaper(cell.filePath);
                    }
                }
                // delete confirmation
                Rectangle {
                    id: confirm
                    visible: false
                    anchors.fill: parent; radius: Theme.r(14)
                    color: Theme.alpha(Theme.bg, 0.88)
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        Label { text: "Delete this wallpaper?"; Layout.alignment: Qt.AlignHCenter; font.pixelSize: Theme.px(12) }
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            PillButton { text: "Keep"; onClicked: confirm.visible = false }
                            PillButton {
                                text: "Delete"; danger: true
                                onClicked: {
                                    Quickshell.execDetached(["rm", "-f", cell.filePath, Lumen.thumbDir + "/" + cell.fileName + ".jpg"]);
                                    confirm.visible = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
