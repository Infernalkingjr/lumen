import QtQuick
import QtQuick.Layouts
import Quickshell

// The computer's half of the Settings window: screens, keyboard, mouse, power, apps, about.
Item {
    id: page
    property string group: "screens"
    implicitHeight: body.item?.implicitHeight ?? 0
    Loader { id: body; width: parent.width; sourceComponent: ({ screens: screens, keyboard: keyboard, mouse: mouse, power: power, defaults: defaults, about: about })[page.group] ?? about }
    component Num: SetRow {      // a slider for one of Computer's numbers
        id: num
        property string key
        property real from
        property real to
        property var words: v => v
        Slider { text: num.words(Computer.value(num.key) ?? num.from); Layout.preferredWidth: 260; implicitHeight: 28; value: ((Computer.value(num.key) ?? num.from) - num.from) / (num.to - num.from); icon: num.icon; onMoved: v => Computer.set(num.key, Math.round((num.from + v * (num.to - num.from)) * 100) / 100) }
    }
    component Flip: SetRow { id: fl; property string key; Switch { on: Computer.value(fl.key) ?? false; onToggled: Computer.set(fl.key, !on) } }
    component Many: Flow {       // choices that need more than one line
        id: many
        property var options: []
        property var value
        signal picked(var v)
        Layout.fillWidth: true; spacing: 6
        Repeater { model: many.options; PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: many.value === modelData.v; onClicked: many.picked(modelData.v) } }
    }

    Component {
        id: screens
        ColumnLayout {
            spacing: 8
            Rectangle {
                visible: Computer.trying !== null
                Layout.fillWidth: true; implicitHeight: 60; radius: Theme.r(16); color: Theme.alpha(Theme.accent, 0.16); border.width: 1; border.color: Theme.accent
                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 14 }
                    spacing: 8
                    Label { text: "Does this look right?"; font.weight: Font.DemiBold }
                    Label { text: "It goes back in " + Computer.tryLeft; color: Theme.subtext; Layout.fillWidth: true }
                    PillButton { text: "Go back"; onClicked: Computer.backScreen() }
                    PillButton { text: "Keep it"; primary: true; onClicked: Computer.keepScreen() }
                }
            }
            Repeater {
                model: ScriptModel { values: Computer.screens; objectProp: "name" }
                ColumnLayout {
                    id: sc
                    required property var modelData
                    readonly property var mode: Computer.shape(modelData)
                    readonly property var modes: (modelData.availableModes ?? []).map(m => /^(\d+x\d+)@([\d.]+)Hz$/.exec(m)).filter(m => m)
                    readonly property string size: modelData.width + "x" + modelData.height
                    readonly property var rates: modes.filter(m => m[1] === size).map(m => m[2])
                    Layout.fillWidth: true; spacing: 8
                    Label { visible: Lumen.settingsFind === ""; text: modelData.name.startsWith("eDP") ? "Built-in screen" : (modelData.make + " " + modelData.model).trim() || modelData.name; font.weight: Font.Bold; Layout.leftMargin: 4; Layout.topMargin: 4 }
                    SetRow {
                        icon: "fit_screen"; title: "Size of everything"; where: "scale zoom display screen " + sc.modelData.name
                        SetChips { visible: opts.length <= 7; property var opts: Computer.scales(sc.modelData); options: opts.map(s => ({ v: s, name: Math.round(s * 100) + "%" })); value: opts.find(s => Math.abs(s - sc.modelData.scale) < 0.01); onPicked: v => Computer.tryScreen(sc.modelData.name, { scale: Math.round(v * 1e6) / 1e6 }) }
                    }
                    SetRow {
                        icon: "aspect_ratio"; title: "Resolution"; about: sc.size.replace("x", " × ") + (sc.size === sc.modes[0]?.[1] ? "" : ". The best is " + (sc.modes[0]?.[1] ?? "").replace("x", " × ")); where: "display screen"
                        below: Many { visible: options.length > 1; options: [...new Set(sc.modes.map(m => m[1]))].slice(0, 24).map(m => ({ v: m, name: m.replace("x", " × ") })); value: sc.size; onPicked: v => Computer.tryScreen(sc.modelData.name, { mode: v + "@" + sc.modes.find(m => m[1] === v)[2], scale: 1 }) }
                    }
                    SetRow {
                        when: sc.rates.length > 1
                        icon: "speed"; title: "Refresh rate"; about: "Higher is smoother and uses more battery"; where: "hz hertz display screen"
                        SetChips { options: sc.rates.slice(0, 7).map(r => ({ v: r, name: Math.round(r) + " Hz" })); value: sc.rates.find(r => Math.abs(r - sc.modelData.refreshRate) < 0.05); onPicked: v => Computer.tryScreen(sc.modelData.name, { mode: sc.size + "@" + v }) }
                    }
                    SetRow {
                        icon: "screen_rotation"; title: "Turned"; where: "rotate display screen"
                        SetChips { options: [{ v: 0, name: "No" }, { v: 1, name: "Left" }, { v: 2, name: "Upside down" }, { v: 3, name: "Right" }]; value: sc.modelData.transform; onPicked: v => Computer.tryScreen(sc.modelData.name, { turn: v }) }
                    }
                    SetRow {
                        when: Computer.screens.length > 1
                        icon: "splitscreen"; title: "Where it is"; about: "Seen from the other screen"; where: "display position arrange"
                        SetChips { options: [{ v: "left", name: "Left" }, { v: "right", name: "Right" }, { v: "up", name: "Above" }, { v: "down", name: "Below" }]; value: sc.mode.where; onPicked: v => Computer.tryScreen(sc.modelData.name, { where: v }) }
                    }
                    Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }
                }
            }
            SetRow { when: Sys.hasBrightness; icon: "brightness_medium"; title: "Brightness"; where: "display screen"; Slider { Layout.preferredWidth: 240; implicitHeight: 28; value: Sys.brightness; icon: "brightness_medium"; onMoved: v => Sys.setBrightness(v) } }
            Repeater {       // an extra, off at first
                model: ScriptModel { values: Extras.on("outbright") ? Computer.outside : []; objectProp: "bus" }
                Component.onCompleted: Computer.lookOutside()
                SetRow { id: os; required property var modelData; icon: "brightness_medium"; title: "Brightness, " + modelData.name; about: modelData.port; where: "display screen outside monitor"
                         Slider { Layout.preferredWidth: 240; implicitHeight: 28; value: os.modelData.value; icon: "brightness_medium"; onMoved: v => Computer.setOutside(os.modelData.bus, v) } }
            }
            SetRow { icon: "nightlight"; title: "Night light"; about: "Warmer colours, easier on the eyes"; Switch { on: Sys.nightLight; onToggled: Sys.setNightLight(!Sys.nightLight) } }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: keyboard
        ColumnLayout {
            id: kb
            property bool adding: false
            property string find: ""
            readonly property var mine: String(Computer.value("layouts") ?? "").split(",").filter(l => l)
            readonly property string turn: /(?:^|,)(grp:[a-z_]+)/.exec(Computer.value("options") ?? "")?.[1] ?? ""
            function name(id) { return Computer.allLayouts.find(l => l.id === id)?.name ?? id }
            spacing: 8
            SetRow {
                icon: "language"; title: "Layouts"; where: "keyboard language input"
                about: kb.mine.length > 1 ? "The first one is what it starts with. Click one to take it off" : "What the keys type"
                PillButton { text: kb.adding ? "Done" : "Add"; icon: kb.adding ? "check" : "add"; onClicked: { kb.adding = !kb.adding; kb.find = "" } }
                below: ColumnLayout {
                    Layout.fillWidth: true; spacing: 8
                    Many { options: kb.mine.map(l => ({ v: l, name: kb.name(l) })); value: kb.mine[0]; onPicked: v => { if (kb.mine.length > 1) Computer.set("layouts", kb.mine.filter(l => l !== v).join(",")) } }
                    Rectangle {
                        visible: kb.adding
                        Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07)
                        TextInput { id: lf; anchors { fill: parent; leftMargin: 14; rightMargin: 14 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); clip: true
                                    onVisibleChanged: if (visible) { text = ""; forceActiveFocus() } onTextChanged: kb.find = text.toLowerCase(); Label { visible: !lf.text; anchors.fill: parent; text: "A language or country"; color: Theme.muted } }
                    }
                    Many { visible: kb.adding; options: Computer.allLayouts.filter(l => !kb.mine.includes(l.id) && (l.name.toLowerCase().includes(kb.find) || l.id === kb.find)).slice(0, 18).map(l => ({ v: l.id, name: l.name })); onPicked: v => { Computer.set("layouts", [...kb.mine, v].join(",")); kb.adding = false } }
                }
            }
            SetRow {
                when: kb.mine.length > 1
                icon: "keyboard_command_key"; title: "Switch layouts with"; where: "keyboard language"
                SetChips { options: [{ v: "", name: "Nothing" }, { v: "grp:alt_shift_toggle", name: "Alt+Shift" }, { v: "grp:win_space_toggle", name: "Super+Space" }, { v: "grp:caps_toggle", name: "Caps Lock" }]; value: kb.turn
                           onPicked: v => Computer.set("options", [...String(Computer.value("options") ?? "").split(",").filter(o => o && !o.startsWith("grp:")), v].filter(o => o).join(",")) }
            }
            Num { key: "rate"; from: 10; to: 80; icon: "keyboard"; title: "Repeat speed"; about: "While a key is held"; where: "keyboard"; words: v => Math.round(v) + " a second" }
            Num { key: "delay"; from: 150; to: 800; icon: "timer"; title: "Wait before repeating"; where: "keyboard delay"; words: v => Math.round(v) + " ms" }
            Flip { key: "numlock"; icon: "pin"; title: "Num Lock on at the start"; where: "keyboard" }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: mouse
        ColumnLayout {
            spacing: 8
            Num { key: "speed"; from: -1; to: 1; icon: "speed"; title: "Pointer speed"; about: "Mouse and touchpad"; where: "sensitivity"; words: v => (v > 0 ? "+" : "") + Math.round(v * 100) }
            SetRow {
                icon: "trending_up"; title: "Acceleration"; about: "Off moves the same distance every time, which is what most games want"; where: "mouse pointer"
                SetChips { options: [{ v: "adaptive", name: "On" }, { v: "flat", name: "Off" }]; value: Computer.value("accel") || "adaptive"; onPicked: v => Computer.set("accel", v) }
            }
            Flip { key: "left"; icon: "back_hand"; title: "Left-handed"; about: "Swaps the two buttons"; where: "mouse" }
            SetRow { icon: "mouse"; title: "Natural scrolling, mouse"; about: "The page follows your finger"; Switch { on: Scroll.mouse; onToggled: Scroll.flipMouse() } }
            SetRow { icon: "swipe_vertical"; title: "Natural scrolling, touchpad"; about: "The page follows your fingers, like on a phone"; Switch { on: Scroll.pad; onToggled: Scroll.flipPad() } }
            Num { key: "glide"; from: 0.1; to: 2; icon: "swipe_vertical"; title: "Scroll speed"; about: "Touchpad"; words: v => Math.round(v * 100) + "%" }
            Flip { key: "tap"; icon: "touch_app"; title: "Tap to click"; about: "Touchpad" }
            Flip { key: "typing"; icon: "keyboard"; title: "Ignore it while typing"; about: "Touchpad" }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: power
        ColumnLayout {
            spacing: 8
            SetRow {
                when: Sys.hasBattery
                icon: Sys.batteryIcon; title: "Battery, " + Sys.batteryPct + "%"; where: "health"
                about: (Sys.charging ? "Plugged in" : "On battery") + (Computer.about.health > 0 ? ". It holds " + Computer.about.health + "% of what it did when it was new" : "")
            }
            SetRow {
                when: Computer.profile !== ""
                icon: "speed"; title: "How hard it works"; about: "Low power picks Saver by itself"; where: "performance profile battery"
                SetChips { options: [{ v: "power-saver", name: "Saver" }, { v: "balanced", name: "Balanced" }, { v: "performance", name: "Fast" }]; value: Computer.profile; onPicked: v => Computer.setProfile(v) }
            }
            SetRow { icon: "energy_savings_leaf"; title: "Low power"; about: "No blur, animations or moving wallpaper, and your computer's own power saver"; Switch { on: LowPower.on; onToggled: LowPower.toggle() } }
            SetChoice { key: "saveAt"; when: Sys.hasBattery; icon: "battery_saver"; title: "Low power by itself"; about: "At this much battery, until you plug in"; options: [0, 10, 20, 30, 50].map(n => ({ v: n, name: n ? n + "%" : "Never" })) }
            SetChoice { key: "low"; when: Sys.hasBattery; icon: "battery_2_bar"; title: "Low battery warning"; options: [10, 15, 20, 30].map(n => ({ v: n, name: n + "%" })) }
            SetRow { icon: "coffee"; title: "Stay awake"; about: "The screen doesn't lock or turn off by itself"; Switch { on: Sys.caffeine; onToggled: Sys.setCaffeine(!Sys.caffeine) } }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: defaults
        ColumnLayout {
            spacing: 8
            Repeater {
                model: Computer.apps
                SetRow {
                    id: ap
                    required property var modelData
                    property bool open: false
                    icon: ({ terminal: "terminal", browser: "language", mail: "mail", files: "folder", text: "description", pictures: "image", video: "movie", music: "music_note", pdf: "picture_as_pdf" })[modelData.id] ?? "apps"
                    title: modelData.name; about: modelData.list.find(a => a.id === modelData.now)?.name ?? "Nothing chosen"; where: "default app opens"
                    PillButton { visible: ap.modelData.list.length > 1; text: ap.open ? "Close" : "Change"; onClicked: ap.open = !ap.open }
                    below: Many { visible: ap.open; options: ap.modelData.list.map(a => ({ v: a.id, name: a.name })); value: ap.modelData.now; onPicked: v => Computer.setApp(ap.modelData.id, v) }
                }
            }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
    Component {
        id: about
        ColumnLayout {
            spacing: 0
            Repeater {
                model: Lumen.settingsFind === "" ? [...Computer.about.rows, { name: "Lumen", text: Updates.version }] : []
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredHeight: 38; Layout.leftMargin: 6
                    Label { text: modelData.name; color: Theme.subtext; Layout.preferredWidth: 130 }
                    Label { text: modelData.text; font.weight: Font.DemiBold; Layout.fillWidth: true }
                }
            }
            Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
        }
    }
}
