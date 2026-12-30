import QtQuick
import QtQuick.Layouts
import Quickshell

// Settings, in groups. The groups are on top, and one shows at a time.
Item {
    id: page
    property bool whole: false       // as tall as what's in it, for the search
    implicitHeight: whole ? body.item?.implicitHeight ?? 0 : 0
    property bool app: false         // in the Settings window, which has its own names on the left
    property string group: Lumen.settingsGroup
    property var goTo: tab => Lumen.studioTab = tab
    readonly property var groups: [
        { id: "look", name: "Look" }, { id: "style", name: "Style" }, { id: "fonts", name: "Fonts" }, { id: "island", name: "Island" }, { id: "notifs", name: "Notifications" },
        { id: "desktop", name: "Desktop" }, { id: "system", name: "System" }
    ]

    function hours(list) { return list.map(h => ({ v: h, name: Prefs.clock12 ? (h % 12 || 12) + (h < 12 ? " AM" : " PM") : h + ":00" })) }
    ColumnLayout {
        anchors.fill: parent
        spacing: 12
        RowLayout {
            visible: !page.app
            Layout.fillWidth: true
            Label { text: "Settings"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { visible: Prefs.changed; text: "Reset all"; icon: "restart_alt"; onClicked: Prefs.reset() }
        }
        SetChips {
            visible: !page.app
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
                sourceComponent: ({ look: look, style: style, fonts: fonts, island: island, notifs: notifs, desktop: desktop, system: system, action: action, extras: extras, weird: weird, zen: zen })[page.group] ?? look
            }
        }
    }

    Component { id: zen; ZenPage {} }
    Component {
        id: look
        ColumnLayout {
            id: col1
            spacing: 8
            GlideAll { row: col1; down: true; pops: false }
            SetRow { icon: "palette"; title: "Theme"; about: Theme.name; PillButton { text: "Change"; onClicked: page.goTo("themes") } }
            SetRow {
                icon: "routine"; title: "Light and dark by time"; about: "One theme for the day, another for the night"
                Switch { on: Prefs.autoTheme; onToggled: DayNight.toggle() }
            }
            SetTheme { when: Prefs.autoTheme; key: "dayTheme"; icon: "light_mode"; title: "Day"; about: "A theme you pick yourself stays until the next switch" }
            SetChoice { when: Prefs.autoTheme; key: "dayAt"; icon: "schedule"; title: "Day starts at"; options: page.hours([5, 6, 7, 8, 9]) }
            SetTheme { when: Prefs.autoTheme; key: "nightTheme"; icon: "dark_mode"; title: "Night" }
            SetChoice { when: Prefs.autoTheme; key: "nightAt"; icon: "schedule"; title: "Night starts at"; options: page.hours([17, 18, 19, 20, 21, 22]) }
            SetRow { icon: "image"; title: "Wallpaper"; PillButton { text: "Change"; onClicked: page.goTo("walls") } }
            SetChoice { key: "textSize"; icon: "format_size"; title: "Text size"; options: [{ v: 0.92, name: "Small" }, { v: 1, name: "Normal" }, { v: 1.12, name: "Large" }] }
            SetChoice { key: "opacity"; icon: "opacity"; title: "Island background"; options: [{ v: 1, name: "Solid" }, { v: 0.85, name: "Glass" }, { v: 0.7, name: "Clear" }] }
            SetRow {
                icon: "lock"; title: "Lock screen"
                SetChips { options: [{ v: "simple", name: "Simple" }, { v: "clock", name: "Big clock" }]; value: Lumen.lockId; onPicked: v => Lumen.setLock(v) }
            }
            SetToggle { key: "animations"; icon: "animation"; title: "Animations"; about: "The island and its menus. Windows keep theirs" }
            SetChoice { when: Prefs.animations; key: "motion"; icon: "gesture"; title: "Motion"; about: "Smooth: things glide aside for new ones"; options: [{ v: "classic", name: "Classic" }, { v: "smooth", name: "Smooth" }] }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: style
        ColumnLayout {
            id: col2
            spacing: 8
            GlideAll { row: col2; down: true; pops: false }
            Loader {     // not in the search: a hidden grid never stops working out its size
                id: styles
                active: Lumen.settingsFind === ""; visible: active
                Layout.fillWidth: true
                sourceComponent: Grid { columns: 3; spacing: 8; Repeater { model: Prefs.styles; StyleCard { width: (styles.width - 16) / 3 } } }
            }
            Label { visible: Lumen.settingsFind === ""; text: Prefs.style === "" ? "Your own mix" : "Change any part of it"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.leftMargin: 4; Layout.topMargin: 4 }
            SetToggle { key: "original"; icon: "history"; title: "Original menus and music"; about: "Off adds arrows for Wi-Fi, Bluetooth and sound, a bigger music card and bars that follow the sound" }
            SetChoice { key: "place"; icon: "swap_vert"; title: "Edge of the screen"; options: [{ v: "top", name: "Top" }, { v: "bottom", name: "Bottom" }] }
            SetChoice { key: "side"; icon: "swap_horiz"; title: "Side"; options: [{ v: "left", name: "Left" }, { v: "center", name: "Middle" }, { v: "right", name: "Right" }] }
            SetChoice { key: "attach"; icon: "vertical_align_top"; title: "Attached or floating"; options: [{ v: false, name: "Floating" }, { v: true, name: "Attached" }] }
            SetChoice { key: "corners"; icon: "rounded_corner"; title: "Corners"; options: [{ v: "round", name: "Round" }, { v: "soft", name: "Soft" }, { v: "square", name: "Square" }] }
            SetChoice { key: "barSize"; icon: "height"; title: "Height"; options: [{ v: 26, name: "Tiny" }, { v: 30, name: "Small" }, { v: 36, name: "Normal" }, { v: 42, name: "Tall" }] }
            SetChoice { key: "barWidth"; icon: "width"; title: "Width"; about: "Steady: it doesn't get longer and shorter with every number. Auto does that around a Mac's camera"; options: [{ v: "auto", name: "Auto" }, { v: "fit", name: "Fits" }, { v: "steady", name: "Steady" }] }
            SetChoice { key: "ink"; icon: "format_color_fill"; title: "Colour"; about: "Black only in dark themes"; options: [{ v: "theme", name: "Theme" }, { v: "black", name: "Black" }] }
            SetToggle { key: "edge"; icon: "border_style"; title: "Thin outline" }
            SetChoice { key: "info"; icon: "info"; title: "What's on it"; about: "Everything adds volume, weather, notifications and brightness"; options: [{ v: "text", name: "Little" }, { v: "icons", name: "Icons" }, { v: "full", name: "Everything" }] }
            SetChoice { key: "spaces"; icon: "more_horiz"; title: "Workspaces as"; options: [{ v: "dots", name: "Dots" }, { v: "numbers", name: "Numbers" }] }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component { id: fonts; FontPicker {} }
    Component { id: action; ActionPage {} }
    Component { id: extras; ExtrasPage {} }
    Component { id: weird; ExtrasPage { weird: true } }
    Component {
        id: island
        ColumnLayout {
            id: col3
            spacing: 8
            GlideAll { row: col3; down: true; pops: false }
            SetRow {
                icon: "visibility"; title: "Show the island"; about: "Menus and shortcuts still work when it's hidden"
                Switch { on: !Lumen.islandHidden; onToggled: Lumen.islandHidden = !Lumen.islandHidden }
            }
            SetRow {
                icon: "dashboard_customize"; title: "Build your own bar"; where: "pieces drag order"
                about: Prefs.built ? "A style from Style replaces it. Save it in a scene to keep it" : "Pick what's on the island, and where"
                PillButton { visible: Prefs.built; text: "Back to normal"; icon: "undo"; onClicked: Prefs.set("pieces", []) }
                below: Loader { active: Lumen.settingsFind === ""; visible: active; Layout.fillWidth: true; sourceComponent: BarBuilder {} }
            }
            SetChoice { key: "clock12"; icon: "schedule"; title: "Clock"; options: [{ v: false, name: "24 hours" }, { v: true, name: "12 hours" }] }
            SetToggle { key: "seconds"; icon: "timer"; title: "Seconds" }
            SetToggle { key: "day"; icon: "today"; title: "Day of the week"; when: !Prefs.built }
            SetToggle { key: "date"; icon: "calendar_today"; title: "Date"; about: "Always, not only when you point at the island"; when: !Prefs.built }
            SetToggle { key: "workspaces"; icon: "more_horiz"; title: "Workspaces"; when: !Prefs.built }
            SetToggle { key: "layout"; icon: "keyboard"; title: "Keyboard language"; when: !Prefs.built }
            SetToggle { key: "music"; icon: "music_note"; title: "Music"; about: "The cover and the moving bars while something plays"; when: !Prefs.built }
            SetToggle { key: "network"; icon: "wifi"; title: "Network"; when: !Prefs.built }
            SetToggle { key: "battery"; icon: "battery_full"; title: "Battery"; when: Sys.hasBattery && !Prefs.built }
            SetToggle { key: "percent"; icon: "percent"; title: "Battery percentage"; about: "Always, not only when it's low"; when: Sys.hasBattery && Prefs.battery && !Prefs.built }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: notifs
        ColumnLayout {
            id: col4
            spacing: 8
            GlideAll { row: col4; down: true; pops: false }
            SetRow { icon: "notifications_off"; title: "Do not disturb"; about: "They still end up in the control centre"; Switch { on: Lumen.dnd; onToggled: Lumen.dnd = !Lumen.dnd } }
            SetChoice { key: "popup"; icon: "timer"; title: "Popups stay for"; options: [3, 6, 10, 20].map(n => ({ v: n, name: n + " s" })) }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: desktop
        ColumnLayout {
            id: col5
            spacing: 8
            GlideAll { row: col5; down: true; pops: false }
            SetRow { icon: "widgets"; title: "Widgets"; Switch { on: Desktop.on; onToggled: Desktop.toggleAll() } }
            SetRow { icon: "dashboard_customize"; title: "Which widgets, and how they look"; PillButton { text: "Change"; onClicked: page.goTo("widgets") } }
            SetRow { when: Lumen.settingsFind === ""; icon: "touch_app"; title: "Action button"; about: Action.key ? Action.keyName : "One key that does what you pick"; PillButton { text: Action.key ? "Change" : "Set up"; onClicked: Lumen.openSettings("action") } }
            SetToggle { key: "switcher"; icon: "select_window"; title: "Alt+Tab with pictures"; about: "Your windows, last used first. Type to search them" }
            SetToggle { key: "draw"; icon: "draw"; title: "Draw on screenshots"; about: "The Print key opens Lumen's own, with arrows, boxes, blur and text"; where: "screenshot print" }
            SetToggle { key: "dock"; icon: "dock_to_bottom"; title: "Dock"; about: "Pinned and open apps at the bottom. Right-click one to pin it" }
            SetToggle { when: Prefs.dock; key: "dockHide"; icon: "keyboard_arrow_down"; title: "Hide the dock"; about: "It comes up when you touch the bottom edge" }
            SetChoice { when: Prefs.dock; key: "dockSize"; icon: "photo_size_select_small"; title: "Dock size"; options: [{ v: 36, name: "Small" }, { v: 44, name: "Normal" }, { v: 54, name: "Big" }] }
            SetRow {
                when: Prefs.startHidden.length > 0
                icon: "visibility_off"; title: "Apps that start hidden"; about: "Click one to take it off the list"
                Repeater { model: Prefs.startHidden; PillButton { required property string modelData; text: DesktopEntries.heuristicLookup(modelData)?.name ?? modelData; icon: "close"; onClicked: Prefs.flip("startHidden", modelData) } }
            }
            SetRow { when: !page.app; icon: "swipe_vertical"; title: "Natural scrolling, touchpad"; about: "The page follows your fingers, like on a phone"; Switch { on: Scroll.pad; onToggled: Scroll.flipPad() } }
            SetRow { when: !page.app; icon: "mouse"; title: "Natural scrolling, mouse"; about: "The same for the wheel"; Switch { on: Scroll.mouse; onToggled: Scroll.flipMouse() } }
            SetRow { icon: "coffee"; title: "Stay awake"; about: "The screen doesn't lock or turn off by itself"; Switch { on: Sys.caffeine; onToggled: Sys.setCaffeine(!Sys.caffeine) } }
            SetRow { icon: "nightlight"; title: "Night light"; Switch { on: Sys.nightLight; onToggled: Sys.setNightLight(!Sys.nightLight) } }
            SetRow { icon: "sports_esports"; title: "Game mode"; about: "No blur, animations or widgets, and notifications wait"; Switch { on: Game.on; onToggled: Game.toggle() } }
            SetRow { icon: "energy_savings_leaf"; title: "Low power"; about: "No blur, animations or moving wallpaper, and your computer's own power saver"; Switch { on: LowPower.on; onToggled: LowPower.toggle() } }
            SetChoice { key: "saveAt"; when: Sys.hasBattery && !page.app; icon: "battery_saver"; title: "Low power by itself"; about: "At this much battery, until you plug in"; options: [0, 10, 20, 30, 50].map(n => ({ v: n, name: n ? n + "%" : "Never" })) }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: system
        ColumnLayout {
            id: col6
            spacing: 8
            GlideAll { row: col6; down: true; pops: false }
            Component.onCompleted: { if (!Updates.checked) Updates.check(); Updates.askLogin(); Updates.askMore() }
            Rectangle {
                visible: Lumen.settingsFind === ""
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
            SetRow {
                when: Updates.loginAble
                icon: "lock"; title: "Login screen"
                about: Updates.loginNew ? "There's a new version" : Updates.loginHere ? "Run it again after changing your wallpaper or theme" : "One that matches Lumen. It asks for your password"
                PillButton { text: Updates.loginNew ? "Update" : Updates.loginHere ? "Match my wallpaper" : "Install"; primary: Updates.loginNew; busy: Updates.loginBusy; enabled: !Updates.loginBusy; onClicked: Updates.installLogin() }
            }
            Repeater {
                model: Updates.extras
                SetRow {
                    id: more
                    required property var modelData
                    icon: modelData.icon; title: modelData.name
                    about: modelData.fresh ? "There's a new version" : modelData.here ? "Installed" : modelData.about + ". A terminal shows how it goes"
                    PillButton { visible: !more.modelData.here || more.modelData.fresh; text: more.modelData.fresh ? "Update" : "Get"; icon: "download"; primary: more.modelData.fresh
                                 busy: Updates.moreBusy === more.modelData.id; enabled: Updates.moreBusy === ""; onClicked: Updates.getMore(more.modelData.id) }
                }
            }
            SetRow {
                icon: "chat"; title: "AI for Ask"; where: "assistant claude opencode"
                about: Ask.ai.list.length ? "Super+period. Short ones work without it" : "Install Claude Code or OpenCode for the longer ones"
                Component.onCompleted: Ask.look()
                SetChips { visible: Ask.ai.list.length > 0; options: [...Ask.ai.list.map(a => ({ v: a.id, name: a.name })), { v: "off", name: "Off" }]; value: Ask.ai.use || "off"; onPicked: v => Ask.choose(v) }
            }
            SetRow {
                icon: "forum"; title: "Lumen Forum"; where: "chat messages dm connect"
                about: Forum.on ? (Forum.me ? "Connected as " + Forum.me : "Connected") + ". It looks like your desktop" : Forum.connecting ? "Press Connect in your browser" : Forum.problem || "Chat in the island, and the forum looks like your desktop"
                PillButton { visible: Forum.on; text: "Open"; onClicked: { Lumen.settingsOpen = false; Lumen.panel = "forum" } }
                PillButton { text: Forum.on ? "Disconnect" : "Connect"; primary: !Forum.on; busy: Forum.connecting; enabled: !Forum.connecting; onClicked: Forum.on ? Forum.disconnect() : Forum.connect() }
            }
            SetToggle { key: "forumNotes"; when: Forum.on; icon: "mark_chat_unread"; title: "Show new forum messages"; about: "DMs and groups" }
            SetToggle { key: "forumWall"; when: Forum.on; icon: "image"; title: "My wallpaper on the forum"; about: "It's sent there, but only you see it" }
            SetRow { icon: "tour"; title: "The tour"; about: "The first steps again"; PillButton { text: "Show"; onClicked: Lumen.panel = "welcome" } }
            SetToggle { key: "checkUpdates"; icon: "update"; title: "Look for updates once a day"; about: "Nothing is installed until you press Update" }
            SetChoice { key: "low"; when: Sys.hasBattery && !page.app; icon: "battery_2_bar"; title: "Low battery warning"; options: [10, 15, 20, 30].map(n => ({ v: n, name: n + "%" })) }
            SetChoice { key: "last"; when: Sys.hasBattery; icon: "battery_alert"; title: "Last warning"; about: "Stays until you plug in"; options: [3, 5, 8].map(n => ({ v: n, name: n + "%" })) }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
}
