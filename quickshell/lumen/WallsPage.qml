import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets

// Your wallpapers in ~/Pictures/Wallpapers.
ColumnLayout {
    id: page
    spacing: 10
    Component.onCompleted: { Lumen.makeThumbs(); if (picky) again.restart() }

    // three extras: hiding some, sorting by colour, and another one for each screen. Without them the list is just the folder
    readonly property bool hides: Extras.on("wallnever")
    readonly property bool sorts: Extras.on("wallsort")
    readonly property bool each: Extras.on("wallscreens")
    readonly property bool shelves: Extras.on("wallfolders")
    property string sub: ""          // the folder that's open, "" is the one with all of them in it
    property string mover: ""        // the one that's being put in another folder
    readonly property string dir: Lumen.wallDir + (shelves && sub ? "/" + sub : "")
    readonly property bool picky: (hides || sorts) && !(shelves && sub)
    onShelvesChanged: sub = ""
    onSubChanged: { mover = ""; if (sub) Walls.makeThumbs(sub) }
    Connections { target: page.shelves ? Walls : null; function onSubsChanged() { if (page.sub && !Walls.subs.includes(page.sub)) page.sub = "" } }
    property bool rainbow: false
    property bool away: false        // looking at the hidden ones
    property string screen: ""       // the one a click is for, "" is all of them
    readonly property string current: each && screen ? Walls.path(screen) : Lumen.wallpaper
    readonly property int hidden: hides ? Walls.never.length : 0
    onPickyChanged: again.restart()
    onAwayChanged: again.restart()
    onHiddenChanged: { if (!hidden) away = false; again.restart() }
    onRainbowChanged: { if (rainbow) Walls.findHues(); again.restart() }
    ListModel { id: chosen }
    Timer { id: again; interval: 60; onTriggered: {
        if (!page.picky) return;
        let l = page.away ? Walls.gone() : Walls.list();
        if (page.sorts && page.rainbow) { const h = Walls.hues; l = l.map((w, i) => ({ w: w, i: i, h: h[w.fileName] ?? 9 })).sort((a, b) => a.h - b.h || a.i - b.i).map(x => x.w) }
        chosen.clear(); for (const w of l) chosen.append(w);
    } }
    Connections { target: page.picky ? Walls : null; function onCountChanged() { again.restart() } function onHuesChanged() { again.restart() } }
    Connections { target: page.sorts && page.rainbow ? Lumen : null; function onThumbsVersionChanged() { Walls.findHues() } }

    RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            Label { text: "Wallpapers"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
            Label { text: folder.count + " in ~/Pictures/Wallpapers" + (page.shelves && page.sub ? "/" + page.sub : "") + " · " + (page.away ? "click one to bring it back" : page.shelves ? "right-click one to move or delete it" : page.hides ? "right-click one to hide or delete it" : "right-click one to delete it"); color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        IconButton { visible: page.sorts; icon: "palette"; iconColor: page.rainbow ? Theme.accent : Theme.text; onClicked: page.rainbow = !page.rainbow }
        PillButton { icon: "shuffle"; text: "Random"; onClicked: if (page.hides) Walls.random(false); else Lumen.lumen(["wall", "random"]) }
        PillButton { icon: "folder_open"; text: "Folder"; onClicked: { Lumen.close(); Quickshell.execDetached(["nautilus", page.dir]) } }
        PillButton { icon: "travel_explore"; text: "Get more"; primary: true; onClicked: Lumen.studioTab = "discover" }
    }

    FolderListModel {
        id: folder
        folder: "file://" + page.dir.split("/").map(encodeURIComponent).join("/")
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp", "*.gif", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.m4v",
                      "*.JPG", "*.JPEG", "*.PNG", "*.GIF", "*.MP4", "*.WEBM"]
        showDirs: false
        sortField: FolderListModel.Time
    }

    RowLayout {
        visible: page.each || page.hidden > 0; Layout.fillWidth: true
        SetChips { visible: page.each; options: [{ v: "", name: "Every screen" }, ...Quickshell.screens.map(s => ({ v: s.name, name: s.name }))]; value: page.screen; onPicked: v => page.screen = v }
        PillButton { visible: page.each && page.screen !== "" && !!Walls.screens[page.screen]; text: "Same as the rest"; onClicked: Walls.setScreen(page.screen, "") }
        Item { Layout.fillWidth: true }
        PillButton { visible: page.hidden > 0; icon: page.away ? "arrow_back" : "visibility_off"; text: page.away ? "Back" : page.hidden + " put away"; onClicked: page.away = !page.away }
    }

    // an extra: folders for them
    RowLayout {
        visible: page.shelves; Layout.fillWidth: true; spacing: 6
        Flow {
            Layout.fillWidth: true; spacing: 6
            PillButton { implicitHeight: 30; text: "All"; icon: "photo_library"; primary: page.sub === ""; onClicked: page.sub = "" }
            Repeater { model: page.shelves ? Walls.subs : []; PillButton { required property string modelData; implicitHeight: 30; icon: "folder"; text: modelData; primary: page.sub === modelData; onClicked: page.sub = modelData } }
        }
        AddBox { implicitWidth: 170; Layout.preferredWidth: 170; hint: "New folder"; most: 40; onAdd: t => Walls.addSub(t) }
    }

    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.floor(width / 3)
        cellHeight: Math.floor(cellWidth * 9 / 16) + 4
        model: page.picky ? chosen : folder
        delegate: Item {
            id: cell
            required property string filePath
            required property string fileName
            readonly property bool sel: page.current === filePath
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
                    source: page.shelves && page.sub ? (Walls.version >= 0 ? "file://" + [Lumen.thumbDir, page.sub, cell.fileName + ".jpg"].join("/").split("/").map(encodeURIComponent).join("/") : "") : Lumen.thumbsVersion >= 0 ? Lumen.thumb(cell.filePath) : ""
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
                        if (e.button === Qt.RightButton) { page.mover = ""; confirm.visible = true }
                        else if (page.away) Walls.show(cell.fileName);
                        else if (page.each && page.screen) Walls.setScreen(page.screen, cell.filePath);
                        else Lumen.setWallpaper(cell.filePath);
                    }
                }
                // delete confirmation
                Rectangle {
                    id: confirm
                    visible: false
                    anchors.fill: parent; radius: Theme.r(14)
                    color: Theme.alpha(Theme.bg, 0.88)
                    Flow {
                        visible: page.mover === cell.filePath; anchors { fill: parent; margins: 10 } spacing: 6; clip: true
                        Repeater {
                            model: page.mover === cell.filePath ? ["", ...Walls.subs].filter(s => s !== page.sub) : []
                            PillButton { required property string modelData; implicitHeight: 28; icon: modelData ? "folder" : "photo_library"; text: modelData || "Out of the folder"; onClicked: { confirm.visible = false; page.mover = ""; Walls.move(cell.filePath, modelData) } }
                        }
                    }
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8; visible: page.mover !== cell.filePath
                        Label { text: "Delete this wallpaper?"; Layout.alignment: Qt.AlignHCenter; font.pixelSize: Theme.px(12) }
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            PillButton { text: "Keep"; onClicked: confirm.visible = false }
                            PillButton { visible: page.hides && !page.away; text: "Hide"; onClicked: { confirm.visible = false; Walls.hide(cell.fileName) } }
                            PillButton { visible: page.shelves && !page.away && (Walls.subs.length > 0); text: "Move"; onClicked: page.mover = cell.filePath }
                            PillButton {
                                text: "Delete"; danger: true
                                onClicked: {
                                    Quickshell.execDetached(["rm", "-f", cell.filePath, Lumen.thumbDir + "/" + (page.shelves && page.sub ? page.sub + "/" : "") + cell.fileName + ".jpg"]);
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
