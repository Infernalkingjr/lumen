import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

// Settings in a window of its own: Lumen's half and the computer's, and a search through all of it.
FloatingWindow {
    id: win
    title: "Lumen Settings"
    implicitWidth: 980; implicitHeight: 680
    minimumSize: Qt.size(720, 460)
    color: "transparent"
    onVisibleChanged: if (!visible) Lumen.settingsOpen = false
    onClosed: Lumen.settingsOpen = false
    readonly property var pages: [
        { head: "Lumen" }, { id: "look", icon: "palette", name: "Look" }, { id: "themes", icon: "format_paint", name: "Themes", tab: true }, { id: "walls", icon: "image", name: "Wallpapers", tab: true }, { id: "scenes", icon: "layers", name: "Scenes", tab: true },
        { id: "style", icon: "style", name: "Style" }, { id: "fonts", icon: "text_fields", name: "Fonts" }, { id: "island", icon: "schedule", name: "Island" }, { id: "widgets", icon: "widgets", name: "Widgets", tab: true },
        { id: "notifs", icon: "notifications", name: "Notifications" }, { id: "desktop", icon: "desktop_windows", name: "Desktop" }, { id: "keys", icon: "keyboard_command_key", name: "Keys", tab: true }, { id: "zen", icon: "spa", name: Zen.name }, { id: "action", icon: "touch_app", name: "Action button" }, { id: "extras", icon: "extension", name: "Extras" }, { id: "weird", icon: "science", name: "Weird things" }, { id: "system", icon: "download", name: "Updates" },
        { head: "Computer" }, { id: "wifi", icon: "wifi", name: "Wi-Fi", own: "WifiPage.qml" }, { id: "bluetooth", icon: "bluetooth", name: "Bluetooth", own: "BluetoothPage.qml" }, { id: "sound", icon: "volume_up", name: "Sound", own: "SoundPage.qml" },
        { id: "screens", icon: "monitor", name: "Screens", pc: true }, { id: "keyboard", icon: "keyboard", name: "Keyboard", pc: true }, { id: "mouse", icon: "mouse", name: "Mouse and touchpad", pc: true }, { id: "power", icon: "battery_full", name: "Power", pc: true },
        { id: "defaults", icon: "apps", name: "Default apps", pc: true }, { id: "about", icon: "info", name: "About", pc: true }
    ]
    readonly property var at: pages.find(p => p.id === Lumen.settingsPage) ?? pages[1]
    readonly property string find: Lumen.settingsFind
    function leave() { if (search.text) search.text = ""; else Lumen.settingsOpen = false }
    function go(id) { search.text = ""; Lumen.settingsPage = id }
    Component.onCompleted: { Computer.look(); search.text = Lumen.settingsWant; search.forceActiveFocus() }
    Component.onDestruction: Lumen.settingsFind = ""
    Connections { target: Lumen; function onSettingsRaise() { search.text = Lumen.settingsWant; search.forceActiveFocus(); const t = Hyprland.toplevels.values.find(t => t.title === win.title); if (t) Lumen.dispatch(`hl.dsp.focus({ window = "address:0x${t.address}" })`) } }

    Rectangle {
        id: back
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.94)
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) leave();
            else if (e.key === Qt.Key_F && (e.modifiers & Qt.ControlModifier)) search.forceActiveFocus();
            else return;
            e.accepted = true;
        }
        RowLayout {
            anchors { fill: parent; margins: 14 }
            spacing: 14
            ColumnLayout {
                Layout.preferredWidth: 210; Layout.maximumWidth: 210; Layout.fillHeight: true; spacing: 8
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(20); color: Theme.alpha(Theme.text, 0.07)
                    border.width: search.activeFocus ? 1 : 0; border.color: Theme.alpha(Theme.accent, 0.6)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14; rightMargin: 12 }
                        Icon { name: "search"; size: 18; color: Theme.subtext }
                        TextInput {
                            id: search
                            Layout.fillWidth: true; clip: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                            onTextChanged: Lumen.settingsFind = text.trim().toLowerCase()
                            Keys.onEscapePressed: win.leave()
                            Keys.onDownPressed: side.step(1)
                            Keys.onUpPressed: side.step(-1)
                            Label { visible: !search.text; anchors.fill: parent; text: "Search"; color: Theme.muted }
                        }
                    }
                }
                ListView {
                    id: side
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                    model: win.pages
                    function step(by) { const l = win.pages.filter(p => p.id), i = l.findIndex(p => p.id === win.at.id) + by; if (l[i]) { win.go(l[i].id); positionViewAtIndex(win.pages.indexOf(l[i]), ListView.Contain) } }
                    delegate: Item {
                        id: row
                        required property var modelData
                        readonly property bool sel: win.find === "" && modelData.id === win.at.id
                        width: ListView.view.width; height: modelData.head ? 34 : 36
                        Label { visible: row.modelData.head !== undefined; text: row.modelData.head ?? ""; color: Theme.subtext; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold; anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 6 } }
                        Rectangle {
                            visible: row.modelData.id !== undefined
                            anchors.fill: parent; radius: Theme.r(18); color: row.sel ? Theme.accent : hov.hovered ? Theme.alpha(Theme.text, 0.08) : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.anim } }
                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                spacing: 11
                                Icon { name: row.modelData.icon ?? ""; size: 18; filled: row.sel; color: row.sel ? Theme.accentFg : Theme.text }
                                Label { text: row.modelData.name ?? ""; color: row.sel ? Theme.accentFg : Theme.text; font.weight: row.sel ? Font.DemiBold : Font.Normal; Layout.fillWidth: true }
                                Rectangle { visible: row.modelData.id === "system" && Updates.available; implicitWidth: 8; implicitHeight: 8; radius: 4; color: row.sel ? Theme.accentFg : Theme.accent }
                            }
                            HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: win.go(row.modelData.id) }
                        }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(20); color: Theme.alpha(Theme.text, 0.035); clip: true
                ColumnLayout {
                    anchors { fill: parent; margins: 18 }
                    spacing: 12
                    RowLayout {
                        visible: win.find !== "" || !win.at.tab
                        Layout.fillWidth: true
                        Label { text: win.find ? "Search" : win.at.name; font.pixelSize: Theme.px(20); font.weight: Font.Bold; Layout.fillWidth: true }
                        PillButton { visible: !win.find && ["screens", "keyboard", "mouse"].includes(win.at.id) && Computer.changed; text: "Undo my changes"; icon: "restart_alt"; onClicked: Computer.reset() }
                        PillButton { visible: !win.find && win.at.id === "look" && Prefs.changed; text: "Reset all"; icon: "restart_alt"; onClicked: Prefs.reset() }
                    }
                    Loader {
                        id: page
                        visible: win.find === ""
                        transform: Translate { id: rise }
                        readonly property string which: win.at.id ?? ""
                        onWhichChanged: if (Motion.on) { rise.y = 14; opacity = 0; rising.restart() }
                        ParallelAnimation {
                            id: rising
                            NumberAnimation { target: rise; property: "y"; to: 0; duration: Motion.move; easing.type: Easing.OutQuint }
                            NumberAnimation { target: page; property: "opacity"; to: 1; duration: Motion.quick }
                        }
                        Layout.fillWidth: true; Layout.fillHeight: true
                        sourceComponent: win.at.tab ? tab : win.at.pc ? pc : win.at.own ? own : mine
                    }
                    // every page under each other, with only what matches
                    Loader { active: win.find !== ""; visible: active; Layout.fillWidth: true; Layout.fillHeight: true; sourceComponent: all }
                }
            }
        }
    }
    Component { id: mine; SettingsPage { app: true; group: win.at.id; goTo: t => win.go(t) } }
    Component { id: tab; Loader { source: ({ themes: "ThemesPage.qml", walls: "WallsPage.qml", scenes: "ScenesPage.qml", widgets: "WidgetsPage.qml", keys: "KeysPage.qml" })[win.at.id] ?? "" } }
    Component { id: pc; Flickable { contentHeight: cp.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds; ComputerPage { id: cp; width: parent.width; group: win.at.id } } }
    Component { id: own; Item { Loader { anchors { left: parent.left; right: parent.right; top: parent.top } source: win.at.own ?? ""; onLoaded: item.alone = true } } }
    Component {
        id: all
        Flickable {
            contentHeight: found.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: found
                width: parent.width; spacing: 0
                Flow {
                    Layout.fillWidth: true; Layout.bottomMargin: 10; spacing: 6; visible: names.count > 0
                    Repeater { id: names; model: win.pages.filter(p => p.id && p.name.toLowerCase().includes(win.find)); PillButton { required property var modelData; icon: modelData.icon; text: modelData.name; onClicked: win.go(modelData.id) } }
                }
                Repeater { model: ["look", "style", "island", "notifs", "desktop", "zen", "action", "extras", "weird", "system"]; SettingsPage { required property string modelData; app: true; group: modelData; whole: true; goTo: t => win.go(t); Layout.fillWidth: true; Layout.preferredHeight: implicitHeight } }
                Repeater { model: ["screens", "keyboard", "mouse", "power", "defaults"]; ComputerPage { required property string modelData; group: modelData; Layout.fillWidth: true; Layout.preferredHeight: implicitHeight } }
            }
        }
    }
}
