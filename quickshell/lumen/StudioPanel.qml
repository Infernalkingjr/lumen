import QtQuick
import QtQuick.Layouts

// Themes · Wallpapers · Widgets and connected apps · Discover (download wallpapers) · Apps (install apps). Lives inside the island.
Item {
    id: root
    implicitWidth: 940
    implicitHeight: 560

    readonly property var tabs: [
        { id: "themes", icon: "palette", label: "Themes" },
        { id: "walls", icon: "image", label: "Wallpapers" },
        { id: "scenes", icon: "layers", label: "Scenes" },
        { id: "widgets", icon: "widgets", label: "Widgets" },
        { id: "discover", icon: "travel_explore", label: "Discover" },
        { id: "apps", icon: "storefront", label: "Apps" },
        { id: "settings", icon: "settings", label: "Settings" },
        { id: "keys", icon: "keyboard", label: "Keys" }
    ]

    RowLayout {
        anchors { fill: parent; margins: 14 }
        spacing: 14

        // sidebar
        ColumnLayout {
            Layout.preferredWidth: 170
            Layout.maximumWidth: 170
            Layout.fillWidth: false
            Layout.fillHeight: true
            spacing: 4
            Label {
                text: "Studio"; font.pixelSize: Theme.px(20); font.weight: Font.Bold
                Layout.leftMargin: 10; Layout.topMargin: 6; Layout.bottomMargin: 10
            }
            Repeater {
                model: root.tabs
                Rectangle {
                    id: tab
                    required property var modelData
                    readonly property bool sel: Lumen.studioTab === modelData.id
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: Theme.r(21)
                    color: sel ? Theme.accent : ma.containsMouse ? Theme.alpha(Theme.text, 0.08) : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.anim } }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14 }
                        spacing: 12
                        Icon { name: tab.modelData.icon; size: 20; filled: tab.sel; color: tab.sel ? Theme.accentFg : Theme.text }
                        Label { text: tab.modelData.label; color: tab.sel ? Theme.accentFg : Theme.text
                                font.weight: tab.sel ? Font.DemiBold : Font.Normal; Layout.fillWidth: true }
                        // a new version is out
                        Rectangle { visible: tab.modelData.id === "settings" && Updates.available; implicitWidth: 8; implicitHeight: 8; radius: 4; Layout.rightMargin: 16; color: tab.sel ? Theme.accentFg : Theme.accent }
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Lumen.studioTab = tab.modelData.id }
                }
            }
            Item { Layout.fillHeight: true }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: Theme.r(16)
                color: Theme.alpha(Theme.text, 0.05)
                ColumnLayout {
                    anchors { fill: parent; margins: 12 }
                    spacing: 6
                    Label { text: Theme.name; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Row {
                        spacing: 4
                        Repeater {
                            model: [Theme.accent, Theme.accent2, Theme.red, Theme.yellow, Theme.green, Theme.blue, Theme.magenta]
                            Rectangle { required property color modelData; width: 14; height: 14; radius: Theme.r(7); color: modelData }
                        }
                    }
                }
            }
        }

        // page
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.r(20)
            color: Theme.alpha(Theme.text, 0.035)
            clip: true
            Loader {
                id: page
                anchors { fill: parent; margins: 14 }
                source: ({ themes: "ThemesPage.qml", walls: "WallsPage.qml", widgets: "WidgetsPage.qml", scenes: "ScenesPage.qml", discover: "DiscoverPage.qml", apps: "AppsPage.qml", settings: "SettingsPage.qml", keys: "KeysPage.qml" })[Lumen.studioTab]
                onLoaded: { opacity = 0; pageIn.restart() }
                NumberAnimation { id: pageIn; target: page; property: "opacity"; to: 1; duration: Theme.ms(220) }
            }
        }
    }
}
