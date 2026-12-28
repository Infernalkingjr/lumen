import QtQuick
import QtQuick.Layouts

// The tour: opens by itself the first time, and from Settings. Enter goes on, Escape leaves.
Item {
    id: root
    implicitWidth: 560
    implicitHeight: col.implicitHeight + 40
    property int page: 0
    readonly property var pages: [
        { title: "This is the island", about: "Everything opens from here. It grows when you need it and shrinks when you're done.", body: island },
        { title: "Keys worth knowing", about: "Super is the Windows key, or Command on a Mac. Super+K shows every shortcut.", body: keys },
        { title: "Pick a theme", about: "It colours your whole desktop. Material You takes its colours from your wallpaper.", body: themes },
        { title: "That's it", about: "The rest is in Studio.", body: rest }
    ]
    function go(by) { if (page + by >= pages.length) Lumen.close(); else page = Math.max(0, page + by) }
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onReturnPressed: go(1)
    Keys.onRightPressed: if (page < pages.length - 1) go(1)
    Keys.onLeftPressed: go(-1)

    component Line: RowLayout {
        property alias icon: ic.name
        property alias title: a.text
        property alias about: b.text
        Layout.fillWidth: true; spacing: 14
        Rectangle { implicitWidth: 40; implicitHeight: 40; radius: Theme.r(14); color: Theme.alpha(Theme.accent, 0.18); Icon { id: ic; anchors.centerIn: parent; color: Theme.accent; size: 21 } }
        ColumnLayout {
            spacing: 1; Layout.fillWidth: true
            Label { id: a; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold; Layout.fillWidth: true }
            Label { id: b; color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
        spacing: 16
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            Label { text: root.pages[root.page].title; font.pixelSize: Theme.px(22); font.weight: Font.Bold; Layout.fillWidth: true }
            Label { text: root.pages[root.page].about; color: Theme.subtext; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
        Loader {
            id: body
            Layout.fillWidth: true
            sourceComponent: root.pages[root.page].body
            onLoaded: { opacity = 0; fade.restart() }
            NumberAnimation { id: fade; target: body; property: "opacity"; to: 1; duration: Theme.ms(220) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Row {
                spacing: 6; Layout.fillWidth: true
                Repeater {
                    model: root.pages.length
                    Rectangle {
                        required property int index
                        width: index === root.page ? 20 : 7; height: 7; radius: 3.5
                        color: index === root.page ? Theme.accent : Theme.alpha(Theme.text, 0.2)
                        Behavior on width { NumberAnimation { duration: Theme.ms(200); easing.type: Easing.OutCubic } }
                    }
                }
            }
            PillButton { visible: root.page === 0; text: "Skip"; onClicked: Lumen.close() }
            PillButton { visible: root.page > 0; text: "Back"; onClicked: root.go(-1) }
            PillButton { text: root.page === root.pages.length - 1 ? "Done" : "Next"; primary: true; onClicked: root.go(1) }
        }
    }

    Component {
        id: island
        ColumnLayout {
            spacing: 12
            Line { icon: "left_click"; title: "Click it"; about: "Wi-Fi, sound, brightness and your notifications" }
            Line { icon: "right_click"; title: "Right-click it"; about: "Studio: themes, wallpapers, widgets, apps and settings" }
            Line { icon: "mouse"; title: "Rest the pointer on it"; about: "The date, what's playing and what your apps are doing" }
        }
    }
    Component {
        id: keys
        GridLayout {
            columns: 2; columnSpacing: 12; rowSpacing: 10
            Repeater {
                model: [["Space", "Apps, sums and search"], ["E", "Every workspace"], ["Ctrl+A", "Control centre"], ["Ctrl+T", "Themes"],
                        ["Ctrl+W", "Wallpapers"], ["Ctrl+V", "What you copied"], ["Escape", "Lock, sleep, shut down"], ["K", "Every shortcut"]]
                RowLayout {
                    id: k
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 8
                    Row {
                        spacing: 4
                        Repeater {
                            model: ["Super", ...k.modelData[0].split("+")]
                            Rectangle {
                                required property string modelData
                                width: Math.max(28, cap.implicitWidth + 14); height: 26; radius: Theme.r(8)
                                color: Theme.surface2; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
                                Label { id: cap; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold }
                            }
                        }
                    }
                    Label { text: k.modelData[1]; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                }
            }
        }
    }
    Component {
        id: themes
        GridLayout {
            columns: 3; columnSpacing: 8; rowSpacing: 8
            Repeater {
                model: Lumen.themes.filter(t => t.bg !== undefined).slice(0, 12)
                Rectangle {
                    id: th
                    required property var modelData
                    readonly property bool sel: Lumen.themeId === modelData.id
                    Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 44; radius: Theme.r(14)
                    color: modelData.bg
                    border.width: sel ? 2 : 1; border.color: sel ? modelData.accent : Theme.alpha(Theme.text, 0.15)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                        spacing: 8
                        Rectangle { implicitWidth: 12; implicitHeight: 12; radius: Theme.r(6); color: th.modelData.accent }
                        Label { text: th.modelData.name; color: th.modelData.text; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.fillWidth: true }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Lumen.setTheme(th.modelData.id) }
                }
            }
        }
    }
    Component {
        id: rest
        ColumnLayout {
            spacing: 12
            Line { icon: "widgets"; title: "Widgets"; about: "Put a clock, to-do list or calendar on your wallpaper" }
            Line { icon: "timer"; title: "Focus timer"; about: "Type \"focus 25\" in the launcher. Notifications wait until it's over" }
            Line { icon: "settings"; title: "Settings"; about: "The clock, text size, lock screen and updates. This tour is there too, under System" }
        }
    }
}
