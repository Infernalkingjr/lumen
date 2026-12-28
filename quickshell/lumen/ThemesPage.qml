import QtQuick
import QtQuick.Layouts

// Theme cards with a little mock-up of each theme, and the theme maker in their place.
Item {
    id: page
    property var making: null        // the theme the maker starts from
    readonly property var current: Lumen.themes.find(t => t.id === Lumen.themeId && t.bg !== undefined) ?? Lumen.themes.find(t => t.bg !== undefined) ?? null
    property string note
    property bool bad: false
    Connections { target: Lumen; function onThemeNote(text, bad) { page.note = text; page.bad = bad; noteTimer.restart() } }
    Timer { id: noteTimer; interval: 6000; onTriggered: { page.note = ""; page.bad = false } }
    Loader {
        anchors.fill: parent
        active: page.making !== null
        sourceComponent: Component { ThemeMaker { from: page.making; onDone: page.making = null } }
    }
    ColumnLayout {
        anchors.fill: parent
        visible: !page.making
        spacing: 10
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Label { text: "Themes"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { text: "Add a friend's"; icon: "content_paste"; onClicked: Lumen.addTheme() }
            PillButton { text: "Make your own"; icon: "add"; primary: true; onClicked: page.making = page.current }
        }
        Label {
            text: page.note || "Colours your island, window borders, terminal, lock screen, mouse cursor, Chromium and GTK apps. Material You picks colours from your wallpaper."
            color: page.bad ? Theme.yellow : page.note ? Theme.accent : Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true
            Layout.minimumHeight: Theme.px(12) * 2.5; verticalAlignment: Text.AlignTop   // a short message doesn't move the cards
        }
        // Cursor styles, drawn in the current theme's colours.
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: Lumen.cursors
                Rectangle {
                    id: cur
                    required property var modelData
                    readonly property bool sel: Lumen.cursorId === modelData.id
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 62
                    radius: Theme.r(16)
                    color: cm.containsMouse ? Theme.surface2 : Theme.surface
                    border.width: sel ? 2 : 1
                    border.color: sel ? Theme.accent : Theme.alpha(Theme.text, 0.1)
                    Behavior on color { ColorAnimation { duration: Theme.anim } }
                    scale: cm.pressed ? 0.96 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }
                    Image {
                        visible: cur.modelData.preview !== ""
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 7 }
                        source: cur.modelData.preview !== "" ? "file://" + cur.modelData.preview : ""
                        height: 30; width: 90
                        fillMode: Image.PreserveAspectFit
                        smooth: true; mipmap: true
                    }
                    Icon {
                        visible: cur.modelData.preview === ""
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
                        name: "arrow_selector_tool"; size: 24; color: Theme.subtext
                    }
                    Label {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
                        text: cur.modelData.name
                        color: cur.sel ? Theme.accent : Theme.subtext
                        font.pixelSize: Theme.px(11); font.weight: Font.DemiBold
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Lumen.setCursor(cur.modelData.id) }
                }
            }
        }
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.floor(width / 3)
            cellHeight: 150
            model: Lumen.themes
            delegate: Item {
                id: cell
                required property var modelData
                readonly property var t: modelData
                readonly property bool sel: Lumen.themeId === t.id
                readonly property bool hasColors: t.bg !== undefined
                width: grid.cellWidth; height: grid.cellHeight

                Rectangle {
                    id: card
                    anchors { fill: parent; margins: 6 }
                    radius: Theme.r(18)
                    color: cell.hasColors ? cell.t.bg : Theme.surface
                    border.width: cell.sel ? 3 : 1
                    border.color: cell.sel ? Theme.accent : Theme.alpha(Theme.text, 0.1)
                    scale: ma.pressed ? 0.96 : ma.containsMouse ? 1.02 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
                    clip: true

                    // mock island + window
                    Rectangle {
                        x: (parent.width - width) / 2; y: 10
                        width: 74; height: 14; radius: Theme.r(7)
                        color: cell.hasColors ? cell.t.surface : Theme.surface2
                        Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 5; radius: 2.5
                                    color: cell.hasColors ? cell.t.accent : Theme.accent }
                        Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5
                                    color: cell.hasColors ? cell.t.text : Theme.text }
                    }
                    Rectangle {
                        x: 14; y: 32; width: parent.width - 28; height: 46; radius: Theme.r(9)
                        color: cell.hasColors ? cell.t.surface : Theme.surface2
                        border.width: 1.5
                        border.color: cell.hasColors ? cell.t.accent : Theme.accent
                        Column {
                            x: 10; y: 9; spacing: 5
                            Rectangle { width: 60; height: 5; radius: 2.5; color: cell.hasColors ? cell.t.text : Theme.text }
                            Row {
                                spacing: 4
                                Repeater {
                                    model: cell.hasColors ? [cell.t.red, cell.t.green, cell.t.blue, cell.t.accent2] : []
                                    Rectangle { required property color modelData; width: 16; height: 5; radius: 2.5; color: modelData }
                                }
                            }
                            Rectangle { width: 40; height: 5; radius: 2.5; color: cell.hasColors ? Qt.alpha(cell.t.text, 0.4) : Theme.muted }
                        }
                    }
                    RowLayout {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
                        Label {
                            text: cell.t.name
                            color: cell.hasColors ? cell.t.text : Theme.text
                            font.pixelSize: Theme.px(13); font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }
                        Icon {
                            visible: cell.t.dynamic === true
                            name: "auto_awesome"; size: 16
                            color: cell.hasColors ? cell.t.accent : Theme.accent
                        }
                        Icon {
                            visible: cell.sel
                            name: "check_circle"; size: 18; filled: true
                            color: cell.hasColors ? cell.t.accent : Theme.accent
                        }
                    }
                    MouseArea {
                        id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Lumen.setTheme(cell.t.id)
                    }
                    // yours: change it or give it to a friend
                    Row {
                        visible: cell.t.made === true && (ma.containsMouse || edit.hovered)
                        anchors { right: parent.right; top: parent.top; margins: 6 }
                        HoverHandler { id: edit }
                        spacing: 2
                        IconButton { icon: "ios_share"; iconSize: 17; iconColor: cell.t.text; onClicked: Lumen.shareTheme(cell.t.id) }
                        IconButton { icon: "edit"; iconSize: 17; iconColor: cell.t.text; onClicked: page.making = cell.t }
                    }
                }
            }
        }
    }
}
