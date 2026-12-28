import QtQuick
import QtQuick.Layouts
import Quickshell

// Settings, in groups. The groups are on top, and one shows at a time.
Item {
    id: page
    readonly property var groups: [
        { id: "look", name: "Look" }, { id: "style", name: "Style" }, { id: "fonts", name: "Fonts" }, { id: "island", name: "Island" }, { id: "notifs", name: "Notifications" },
        { id: "desktop", name: "Desktop" }, { id: "system", name: "System" }
    ]

    component Chips: RowLayout {
        id: chips
        property var options             // [{ v, name }]
        property var value
        signal picked(var v)
        spacing: 4
        Repeater {
            model: chips.options
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: chips.value === modelData.v
                implicitWidth: Math.max(46, t.implicitWidth + 24); implicitHeight: 28; radius: Theme.r(14)
                color: on ? Theme.accent : Theme.alpha(Theme.text, hov.hovered ? 0.12 : 0.06)
                Label { id: t; anchors.centerIn: parent; text: chip.modelData.name; font.pixelSize: Theme.px(12); font.weight: Font.Medium; color: chip.on ? Theme.accentFg : Theme.text }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: chips.picked(chip.modelData.v) }
            }
        }
    }
    // one setting: a name, a few words if they help, and its control on the right
    component Row_: Rectangle {
        id: row
        property string icon
        property string title
        property string about
        default property alias control: slot.data
        Layout.fillWidth: true
        implicitHeight: 54; radius: Theme.r(16)
        color: Theme.surface
        border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
        RowLayout {
            anchors { fill: parent; leftMargin: 16; rightMargin: 14 }
            spacing: 14
            Icon { name: row.icon; size: 20; color: Theme.subtext }
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { text: row.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { visible: text !== ""; text: row.about; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            }
            RowLayout { id: slot; Layout.fillWidth: false }
        }
    }
    // a theme, one step at a time
    component ThemePick: Row_ {
        id: tp
        property string key
        readonly property int at: Lumen.themes.findIndex(t => t.id === Prefs.all[key])
        readonly property var th: Lumen.themes[at] ?? null
        function step(by) { const n = Lumen.themes.length; if (n) Prefs.set(key, Lumen.themes[at < 0 ? 0 : (at + by + n) % n].id) }
        IconButton { icon: "chevron_left"; onClicked: tp.step(-1) }
        Rectangle {
            implicitWidth: 170; implicitHeight: 32; radius: Theme.r(16)
            color: tp.th?.bg ?? Theme.surface2; border.width: 1; border.color: Theme.alpha(tp.th?.accent !== undefined ? Qt.color(tp.th.accent) : Theme.text, 0.5)
            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                spacing: 8
                Rectangle { implicitWidth: 10; implicitHeight: 10; radius: 5; color: tp.th?.accent ?? Theme.accent }
                Label { text: tp.th?.name ?? "Not there any more"; color: tp.th?.text ?? Theme.text; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.fillWidth: true }
            }
        }
        IconButton { icon: "chevron_right"; onClicked: tp.step(1) }
    }
    function hours(list) { return list.map(h => ({ v: h, name: Prefs.clock12 ? (h % 12 || 12) + (h < 12 ? " AM" : " PM") : h + ":00" })) }
    component Toggle: Row_ {
        id: tg
        property string key
        Switch { on: Prefs.all[tg.key]; onToggled: Prefs.set(tg.key, !Prefs.all[tg.key]) }
    }
    component Choice: Row_ {
        id: ch
        property string key
        property var options
        Chips { options: ch.options; value: Prefs.all[ch.key]; onPicked: v => Prefs.set(ch.key, v) }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Label { text: "Settings"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { visible: Prefs.changed; text: "Reset all"; icon: "restart_alt"; onClicked: Prefs.reset() }
        }
        Chips {
            options: page.groups.map(g => ({ v: g.id, name: g.name }))
            value: Lumen.settingsGroup
            onPicked: v => Lumen.settingsGroup = v
        }
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentHeight: body.item?.implicitHeight ?? 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Loader {
                id: body
                width: parent.width
                sourceComponent: ({ look: look, style: style, fonts: fonts, island: island, notifs: notifs, desktop: desktop, system: system })[Lumen.settingsGroup] ?? look
            }
        }
    }

    Component {
        id: look
        ColumnLayout {
            spacing: 8
            Row_ { icon: "palette"; title: "Theme"; about: Theme.name; PillButton { text: "Change"; onClicked: Lumen.studioTab = "themes" } }
            Row_ {
                icon: "routine"; title: "Light and dark by time"; about: "One theme for the day, another for the night"
                Switch { on: Prefs.autoTheme; onToggled: DayNight.toggle() }
            }
            ThemePick { visible: Prefs.autoTheme; key: "dayTheme"; icon: "light_mode"; title: "Day"; about: "A theme you pick yourself stays until the next switch" }
            Choice { visible: Prefs.autoTheme; key: "dayAt"; icon: "schedule"; title: "Day starts at"; options: page.hours([5, 6, 7, 8, 9]) }
            ThemePick { visible: Prefs.autoTheme; key: "nightTheme"; icon: "dark_mode"; title: "Night" }
            Choice { visible: Prefs.autoTheme; key: "nightAt"; icon: "schedule"; title: "Night starts at"; options: page.hours([17, 18, 19, 20, 21, 22]) }
            Row_ { icon: "image"; title: "Wallpaper"; PillButton { text: "Change"; onClicked: Lumen.studioTab = "walls" } }
            Choice { key: "textSize"; icon: "format_size"; title: "Text size"; options: [{ v: 0.92, name: "Small" }, { v: 1, name: "Normal" }, { v: 1.12, name: "Large" }] }
            Choice { key: "opacity"; icon: "opacity"; title: "Island background"; options: [{ v: 1, name: "Solid" }, { v: 0.85, name: "Glass" }, { v: 0.7, name: "Clear" }] }
            Row_ {
                icon: "lock"; title: "Lock screen"
                Chips { options: [{ v: "simple", name: "Simple" }, { v: "clock", name: "Big clock" }]; value: Lumen.lockId; onPicked: v => Lumen.setLock(v) }
            }
            Toggle { key: "animations"; icon: "animation"; title: "Animations"; about: "The island and its menus. Windows keep theirs" }
        }
    }
    Component {
        id: style
        ColumnLayout {
            spacing: 8
            Grid {
                id: styles
                Layout.fillWidth: true
                columns: 3; spacing: 8
                Repeater { model: Prefs.styles; StyleCard { width: (styles.width - 16) / 3 } }
            }
            Label { text: Prefs.style === "" ? "Your own mix" : "Change any part of it"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.leftMargin: 4; Layout.topMargin: 4 }
            Toggle { key: "original"; icon: "history"; title: "Original menus and music"; about: "Off adds arrows for Wi-Fi, Bluetooth and sound, a bigger music card and bars that follow the sound" }
            Choice { key: "place"; icon: "swap_vert"; title: "Edge of the screen"; options: [{ v: "top", name: "Top" }, { v: "bottom", name: "Bottom" }] }
            Choice { key: "side"; icon: "swap_horiz"; title: "Side"; options: [{ v: "left", name: "Left" }, { v: "center", name: "Middle" }, { v: "right", name: "Right" }] }
            Choice { key: "attach"; icon: "vertical_align_top"; title: "Attached or floating"; about: "Around a MacBook's camera it's always attached"; options: [{ v: false, name: "Floating" }, { v: true, name: "Attached" }] }
            Choice { key: "corners"; icon: "rounded_corner"; title: "Corners"; options: [{ v: "round", name: "Round" }, { v: "soft", name: "Soft" }, { v: "square", name: "Square" }] }
            Choice { key: "barSize"; icon: "height"; title: "Height"; options: [{ v: 26, name: "Tiny" }, { v: 30, name: "Small" }, { v: 36, name: "Normal" }, { v: 42, name: "Tall" }] }
            Choice { key: "ink"; icon: "format_color_fill"; title: "Colour"; about: "Black only in dark themes"; options: [{ v: "theme", name: "Theme" }, { v: "black", name: "Black" }] }
            Toggle { key: "edge"; icon: "border_style"; title: "Thin outline" }
            Choice { key: "info"; icon: "info"; title: "What's on it"; about: "Everything adds volume, weather, notifications and brightness"; options: [{ v: "text", name: "Little" }, { v: "icons", name: "Icons" }, { v: "full", name: "Everything" }] }
            Choice { key: "spaces"; icon: "more_horiz"; title: "Workspaces as"; options: [{ v: "dots", name: "Dots" }, { v: "numbers", name: "Numbers" }] }
        }
    }
    Component { id: fonts; FontPicker {} }
    Component {
        id: island
        ColumnLayout {
            spacing: 8
            Row_ {
                icon: "visibility"; title: "Show the island"; about: "Menus and shortcuts still work when it's hidden"
                Switch { on: !Lumen.islandHidden; onToggled: Lumen.islandHidden = !Lumen.islandHidden }
            }
            Choice { key: "clock12"; icon: "schedule"; title: "Clock"; options: [{ v: false, name: "24 hours" }, { v: true, name: "12 hours" }] }
            Toggle { key: "seconds"; icon: "timer"; title: "Seconds" }
            Toggle { key: "day"; icon: "today"; title: "Day of the week" }
            Toggle { key: "date"; icon: "calendar_today"; title: "Date"; about: "Always, not only when you point at the island" }
            Toggle { key: "workspaces"; icon: "more_horiz"; title: "Workspaces" }
            Toggle { key: "layout"; icon: "keyboard"; title: "Keyboard language" }
            Toggle { key: "music"; icon: "music_note"; title: "Music"; about: "The cover and the moving bars while something plays" }
            Toggle { key: "network"; icon: "wifi"; title: "Network" }
            Toggle { key: "battery"; icon: "battery_full"; title: "Battery"; visible: Sys.hasBattery }
            Toggle { key: "percent"; icon: "percent"; title: "Battery percentage"; about: "Always, not only when it's low"; visible: Sys.hasBattery && Prefs.battery }
        }
    }
    Component {
        id: notifs
        ColumnLayout {
            spacing: 8
            Row_ { icon: "notifications_off"; title: "Do not disturb"; about: "They still end up in the control centre"; Switch { on: Lumen.dnd; onToggled: Lumen.dnd = !Lumen.dnd } }
            Choice { key: "popup"; icon: "timer"; title: "Popups stay for"; options: [3, 6, 10, 20].map(n => ({ v: n, name: n + " s" })) }
        }
    }
    Component {
        id: desktop
        ColumnLayout {
            spacing: 8
            Row_ { icon: "widgets"; title: "Widgets"; Switch { on: Desktop.on; onToggled: Desktop.toggleAll() } }
            Row_ { icon: "dashboard_customize"; title: "Which widgets, and how they look"; PillButton { text: "Change"; onClicked: Lumen.studioTab = "widgets" } }
            Toggle { key: "dock"; icon: "dock_to_bottom"; title: "Dock"; about: "Pinned and open apps at the bottom. Right-click one to pin it" }
            Toggle { visible: Prefs.dock; key: "dockHide"; icon: "keyboard_arrow_down"; title: "Hide the dock"; about: "It comes up when you touch the bottom edge" }
            Choice { visible: Prefs.dock; key: "dockSize"; icon: "photo_size_select_small"; title: "Dock size"; options: [{ v: 36, name: "Small" }, { v: 44, name: "Normal" }, { v: 54, name: "Big" }] }
            Row_ {
                visible: Prefs.startHidden.length > 0
                icon: "visibility_off"; title: "Apps that start hidden"; about: "Click one to take it off the list"
                Repeater { model: Prefs.startHidden; PillButton { required property string modelData; text: DesktopEntries.heuristicLookup(modelData)?.name ?? modelData; icon: "close"; onClicked: Prefs.flip("startHidden", modelData) } }
            }
            Row_ { icon: "swipe_vertical"; title: "Natural scrolling, touchpad"; about: "The page follows your fingers, like on a phone"; Switch { on: Scroll.pad; onToggled: Scroll.flipPad() } }
            Row_ { icon: "mouse"; title: "Natural scrolling, mouse"; about: "The same for the wheel"; Switch { on: Scroll.mouse; onToggled: Scroll.flipMouse() } }
            Row_ { icon: "coffee"; title: "Stay awake"; about: "The screen doesn't lock or turn off by itself"; Switch { on: Sys.caffeine; onToggled: Sys.setCaffeine(!Sys.caffeine) } }
            Row_ { icon: "nightlight"; title: "Night light"; Switch { on: Sys.nightLight; onToggled: Sys.setNightLight(!Sys.nightLight) } }
            Row_ { icon: "sports_esports"; title: "Game mode"; about: "No blur, animations or widgets, and notifications wait"; Switch { on: Game.on; onToggled: Game.toggle() } }
            Row_ { icon: "energy_savings_leaf"; title: "Low power"; about: "No blur, animations or moving wallpaper, and your computer's own power saver"; Switch { on: LowPower.on; onToggled: LowPower.toggle() } }
            Choice { key: "saveAt"; visible: Sys.hasBattery; icon: "battery_saver"; title: "Low power by itself"; about: "At this much battery, until you plug in"; options: [0, 10, 20, 30, 50].map(n => ({ v: n, name: n ? n + "%" : "Never" })) }
        }
    }
    Component {
        id: system
        ColumnLayout {
            spacing: 8
            Component.onCompleted: { if (!Updates.checked) Updates.check(); Updates.askLogin() }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: up.implicitHeight + 28; radius: Theme.r(16)
                color: Theme.surface
                border.width: 1; border.color: Updates.available ? Theme.alpha(Theme.accent, 0.5) : Theme.alpha(Theme.text, 0.08)
                ColumnLayout {
                    id: up
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; leftMargin: 16 }
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true; spacing: 14
                        Icon { name: Updates.problem ? "error" : Updates.available ? "download" : "check_circle"; size: 20; color: Updates.problem ? Theme.yellow : Updates.available ? Theme.accent : Theme.subtext }
                        ColumnLayout {
                            spacing: 1; Layout.fillWidth: true
                            Label { text: "Lumen " + Updates.version; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Label {
                                Layout.fillWidth: true; color: Theme.subtext; font.pixelSize: Theme.px(11)
                                wrapMode: Text.Wrap; maximumLineCount: 3
                                text: Updates.installing ? "Updating. The island goes away for a few seconds"
                                    : Updates.checking ? "Looking for updates"
                                    : Updates.problem ? Updates.problem
                                    : Updates.available ? (Updates.local ? "The project folder has changes" : "Version " + Updates.latest + " is out")
                                    : Updates.checked ? "Up to date" : ""
                            }
                        }
                        PillButton { visible: Updates.mine !== "" && !Updates.available; text: "What's new"; onClicked: Lumen.panel = "whatsnew" }
                        PillButton { visible: !Updates.available || Updates.problem !== ""; text: "Check"; icon: "refresh"; busy: Updates.checking; enabled: !Updates.checking && !Updates.installing; onClicked: Updates.check() }
                        PillButton { visible: Updates.available; text: "Update"; icon: "download"; primary: true; busy: Updates.installing; enabled: !Updates.installing && !Updates.checking; onClicked: Updates.install() }
                    }
                    ColumnLayout {
                        visible: Updates.available && Updates.notes.length > 0
                        Layout.fillWidth: true; Layout.leftMargin: 34; spacing: 3
                        Repeater {
                            model: Updates.notes
                            Label { required property string modelData; text: "·  " + modelData; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
                        }
                    }
                }
            }
            Row_ {
                visible: Updates.loginAble
                icon: "lock"; title: "Login screen"
                about: Updates.loginNew ? "There's a new version" : Updates.loginHere ? "Run it again after changing your wallpaper or theme" : "One that matches Lumen. It asks for your password"
                PillButton { text: Updates.loginNew ? "Update" : Updates.loginHere ? "Match my wallpaper" : "Install"; primary: Updates.loginNew; busy: Updates.loginBusy; enabled: !Updates.loginBusy; onClicked: Updates.installLogin() }
            }
            Row_ { icon: "tour"; title: "The tour"; about: "The first steps again"; PillButton { text: "Show"; onClicked: Lumen.panel = "welcome" } }
            Toggle { key: "checkUpdates"; icon: "update"; title: "Look for updates once a day"; about: "Nothing is installed until you press Update" }
            Choice { key: "low"; visible: Sys.hasBattery; icon: "battery_2_bar"; title: "Low battery warning"; options: [10, 15, 20, 30].map(n => ({ v: n, name: n + "%" })) }
            Choice { key: "last"; visible: Sys.hasBattery; icon: "battery_alert"; title: "Last warning"; about: "Stays until you plug in"; options: [3, 5, 8].map(n => ({ v: n, name: n + "%" })) }
        }
    }
}
