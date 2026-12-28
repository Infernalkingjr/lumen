import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell

// Bare: heavy white text straight on the wallpaper.
Item {
    id: look
    property string wid
    signal typing(bool on)
    readonly property color ink: Theme.dark ? "#ffffff" : Theme.bg     // light on dark in every theme
    readonly property color dim: Theme.alpha(ink, 0.75)
    readonly property color track: Theme.alpha(ink, 0.22)
    implicitWidth: (loader.item?.implicitWidth ?? 0) + 24
    implicitHeight: (loader.item?.implicitHeight ?? 0) + 24
    // a soft shadow keeps it readable on any wallpaper
    layer.enabled: true
    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.75; shadowBlur: 1; blurMax: 20; shadowVerticalOffset: 1 }

    component T: Label { color: look.ink; elide: Text.ElideRight }
    component Bar: Rectangle {
        property real part
        property color tone: look.ink
        implicitHeight: 4; radius: 2; color: look.track
        Rectangle { width: parent.width * Math.max(0, Math.min(1, parent.part)); height: parent.height; radius: parent.radius; color: parent.tone }
    }
    component Tap: Icon {
        signal clicked()
        color: look.ink; filled: true
        scale: ma.pressed ? 0.88 : 1
        MouseArea { id: ma; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    Loader {
        id: loader
        x: 12; y: 12
        sourceComponent: ({ clock: clock, calendar: calendar, todo: todo, music: music, stats: stats, weather: weather, month: month,
                             news: feed, mail: feed, birthdays: feed, phone: phone, photo: photo, shortcuts: shortcuts, smp: smp, calls: calls })[look.wid] ?? null
    }

    Component {
        id: clock
        Column {
            spacing: -4
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDateTime(c.date, "dddd  d MMMM").toUpperCase(); font.family: Theme.big; font.pixelSize: Theme.bigPx(32); font.weight: Font.Bold }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.time(c.date, true); font.family: Theme.big; font.pixelSize: Theme.bigPx(116); font.weight: Font.ExtraBold; font.letterSpacing: -3; font.features: { "tnum": 1 } }
            SystemClock { id: c; precision: SystemClock.Minutes }
        }
    }
    Component {
        id: calendar
        ColumnLayout {
            spacing: 14
            T { text: "Today"; visible: Events.shown.length === 0 || Events.shown[0].isToday; font.pixelSize: 17; font.weight: Font.Bold; font.letterSpacing: 1 }
            T { visible: Events.shown.length === 0; text: Events.empty; color: look.dim }
            Repeater {
                model: Events.shown
                ColumnLayout {
                    id: ev
                    required property var modelData
                    required property int index
                    spacing: 14
                    T { visible: !ev.modelData.isToday && (ev.index === 0 || Events.shown[ev.index - 1].isToday); text: "Tomorrow"; font.pixelSize: 17; font.weight: Font.Bold; font.letterSpacing: 1 }
                    RowLayout {
                        spacing: 9
                        Rectangle { implicitWidth: 2; Layout.fillHeight: true; color: Events.tone(ev.index) }
                        ColumnLayout {
                            spacing: 5
                            T { text: ev.modelData.title; font.weight: Font.DemiBold; Layout.maximumWidth: 230 }
                            T { text: ev.modelData.time === "all day" ? "All day" : ev.modelData.time; color: look.dim; font.weight: Font.Medium; font.pixelSize: 12 }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: todo
        ColumnLayout {
            spacing: 10
            T { text: "To-do"; font.pixelSize: 17; font.weight: Font.Bold; font.letterSpacing: 1 }
            Repeater {
                model: Todo.rows.slice(0, 8)
                RowLayout {
                    id: row
                    required property var modelData
                    required property int index
                    spacing: 9
                    opacity: modelData.done ? 0.55 : 1
                    Rectangle { implicitWidth: 14; implicitHeight: 14; border.width: 2; border.color: look.ink; color: row.modelData.done ? look.ink : "transparent"; TodoTap { row: row.modelData } }
                    T { text: row.modelData.text; font.weight: Font.DemiBold; font.strikeout: row.modelData.done; Layout.maximumWidth: 230; TodoTap { row: row.modelData; title: true } }
                    T { visible: text !== ""; text: row.modelData.when; font.pixelSize: 12; font.weight: Font.Medium; color: row.modelData.late ? "#ff8a80" : look.dim }
                }
            }
            T { visible: Todo.rows.length > 8; text: "and " + (Todo.rows.length - 8) + " more"; color: look.dim; font.pixelSize: 12 }
            AddBox { plain: true; ink: look.ink; size: 13; implicitWidth: 260; onAdd: t => Todo.add(t); onTyping: on => look.typing(on) }
        }
    }
    Component {
        id: music
        Rectangle {
            implicitWidth: 236; implicitHeight: 236
            color: Theme.alpha("#000000", 0.12); border.width: 2; border.color: look.ink
            ColumnLayout {
                anchors { fill: parent; margins: 16 }
                spacing: 4
                T { text: Play.title; font.pixelSize: 15; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
                T { visible: text !== ""; text: Play.artist; color: look.dim; Layout.fillWidth: true }
                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 36
                    opacity: Play.has ? 1 : 0.4; enabled: Play.has
                    Tap { name: "skip_previous"; size: 24; onClicked: Play.previous() }
                    Tap { name: Play.playing ? "pause" : "play_arrow"; size: 36; onClicked: Play.toggle() }
                    Tap { name: "skip_next"; size: 24; onClicked: Play.next() }
                }
                Item {
                    Layout.fillWidth: true; Layout.topMargin: 14; implicitHeight: 12
                    Bar { id: line; width: parent.width; height: 2; anchors.verticalCenter: parent.verticalCenter; part: Play.part }
                    Rectangle { visible: Play.timed; x: (parent.width - 4) * Play.part; width: 4; height: 12; color: look.ink }
                }
            }
        }
    }
    Component {
        id: stats
        ColumnLayout {
            spacing: 14
            component Big: T { Layout.alignment: Qt.AlignRight; font.pixelSize: 17; font.weight: Font.Bold; font.features: { "tnum": 1 } }
            RowLayout {
                spacing: 24
                Rectangle {
                    implicitWidth: 132; implicitHeight: 18; color: look.track
                    T { id: used; x: 6; anchors.verticalCenter: parent.verticalCenter; text: Stats.memUsed.toFixed(1) + " / " + Math.round(Stats.memTotal) + " GB"; font.pixelSize: 11; font.weight: Font.Bold }
                    // the same words again in dark, only where the bar is
                    Rectangle { width: parent.width * Stats.mem; height: parent.height; color: Theme.yellow; clip: true
                                Label { x: used.x; y: used.y; text: used.text; font: used.font; color: "#111111" } }
                }
                Item { Layout.fillWidth: true }
                Big { text: Math.round(Stats.mem * 100) + "% RAM" }
            }
            RowLayout {
                spacing: 6
                Repeater {
                    model: 8
                    Rectangle {
                        id: b
                        required property int index
                        readonly property real v: Stats.past[Stats.past.length - 8 + index] ?? 0
                        implicitWidth: 7; implicitHeight: 20; color: look.track
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, parent.height * b.v); color: b.v > 0.8 ? Theme.red : b.v > 0.4 ? Theme.yellow : Theme.green }
                    }
                }
                Rectangle { implicitWidth: 34; implicitHeight: 20; radius: 2; color: Stats.heat; T { anchors.centerIn: parent; text: Stats.tempText; color: "#111111"; font.pixelSize: 11; font.weight: Font.Bold } }
                Item { Layout.fillWidth: true }
                Big { text: Stats.cpuText + " CPU" }
            }
            RowLayout {
                spacing: 12
                Layout.topMargin: 6
                Icon { name: "hard_drive"; size: 30; color: look.ink }
                ColumnLayout {
                    spacing: 5
                    T { text: "Disk"; font.weight: Font.DemiBold; font.pixelSize: 12 }
                    Bar { Layout.fillWidth: true; part: Stats.disk; tone: Stats.disk > 0.9 ? Theme.red : look.ink }
                    T { text: Math.round(Stats.diskTotal - Stats.diskUsed) + " of " + Math.round(Stats.diskTotal) + " GB free"; font.pixelSize: 11; color: look.dim }
                }
            }
        }
    }
    Component {
        id: weather
        ColumnLayout {
            spacing: 12
            T { text: Weather.place || "Weather"; font.pixelSize: 17; font.weight: Font.Bold }
            AddBox { visible: !Weather.town; plain: true; ink: look.ink; size: 13; hint: "Which town?"; implicitWidth: 220; onAdd: t => Desktop.setTown(t); onTyping: on => look.typing(on) }
            WeatherNote { color: look.ink; Layout.maximumWidth: 260 }
            Row {
                visible: Weather.ready
                Repeater {
                    model: Weather.days.length
                    Rectangle {
                        id: d
                        required property int index
                        readonly property var day: Weather.days[index]
                        width: 60; height: 96; radius: 6; color: index === 0 ? Theme.alpha(look.ink, 0.16) : "transparent"
                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            T { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.dayName(d.index); font.weight: Font.Bold }
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: Weather.icon(d.day?.sky ?? ""); size: 26; filled: true; color: /clear/.test(d.day?.sky ?? "") ? Theme.yellow : look.ink }
                            T { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.deg(d.day?.high ?? 0); font.pixelSize: 16; font.weight: Font.Bold }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: month
        Column {
            spacing: 6
            Item {
                width: grid.width; height: 26
                Tap { name: "arrow_back"; size: 20; onClicked: grid.offset-- ; anchors.verticalCenter: parent.verticalCenter }
                T { anchors.centerIn: parent; text: grid.title.toUpperCase() + "   " + grid.year; font.pixelSize: 16; font.weight: Font.Bold }
                Tap { name: "arrow_forward"; size: 20; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; onClicked: grid.offset++ }
            }
            MonthGrid { id: grid; cellW: 34; cellH: 32; size: 13; ink: look.ink; dim: look.ink; mark: look.ink; markInk: "#111111" }
        }
    }
    Component {
        id: feed
        ColumnLayout {
            id: c
            readonly property var f: Feeds.of(look.wid)
            spacing: 14
            RowLayout {
                T { text: c.f.title; font.pixelSize: 17; font.weight: Font.Bold; font.letterSpacing: 1; Layout.fillWidth: true }
                T { text: c.f.count; font.weight: Font.Bold }
                TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid) }
            }
            Repeater {
                model: c.f.rows.slice(0, look.wid === "birthdays" ? 4 : 5)
                RowLayout {
                    id: r
                    required property var modelData
                    required property int index
                    spacing: 9
                    Rectangle { implicitWidth: 2; Layout.fillHeight: true; color: Events.tone(r.index) }
                    ColumnLayout {
                        spacing: 4
                        T { text: r.modelData.title; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.preferredWidth: 270 }
                        T { text: [r.modelData.sub, r.modelData.when].filter(x => x).join("  ·  "); color: look.dim; font.weight: Font.Medium; font.pixelSize: 12; Layout.preferredWidth: 270 }
                    }
                    TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid, r.modelData) }
                    HoverHandler { enabled: look.wid !== "birthdays"; cursorShape: Qt.PointingHandCursor }
                }
            }
            T { visible: text !== ""; text: c.f.note; color: look.dim; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.preferredWidth: 280 }
            T { visible: text !== ""; text: c.f.button; font.weight: Font.Bold; font.underline: true; TapHandler { onTapped: Feeds.open(look.wid) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
        }
    }
    Component {
        id: phone
        RowLayout {
            spacing: 16
            Item {   // a battery standing up
                implicitWidth: 34; implicitHeight: 58
                Rectangle { x: 10; width: 14; height: 5; radius: 2; color: look.ink }
                Rectangle {
                    y: 6; width: 34; height: 52; radius: 6; color: "transparent"; border.width: 3; border.color: look.ink
                    Rectangle { x: 6; width: 22; height: 40 * Math.max(0, Phone.level) / 100; y: 46 - height; radius: 2; color: Phone.tone }
                }
                Icon { visible: Phone.charging; anchors.centerIn: parent; anchors.verticalCenterOffset: 3; name: "bolt"; filled: true; size: 24; color: look.ink }
            }
            ColumnLayout {
                spacing: 2
                T { text: Phone.level >= 0 ? Phone.levelText : "Phone"; font.pixelSize: 26; font.weight: Font.Bold }
                T { text: Phone.known ? Phone.name + "  ·  " + Phone.seen : Phone.seen; color: look.dim; font.pixelSize: 12; font.weight: Font.Medium; Layout.maximumWidth: 230 }
            }
            Tap { visible: Phone.known && Phone.on; enabled: Phone.canRing; opacity: enabled ? 1 : 0.4; name: "notifications_active"; size: 26; onClicked: Phone.ring() }
        }
    }
    Component {
        id: photo
        Rectangle { implicitWidth: 340; implicitHeight: 236; color: "transparent"; border.width: 2; border.color: look.ink
                    PhotoView { anchors { fill: parent; margins: 8 } ink: look.ink } }
    }
    Component { id: shortcuts; PickGrid { size: 48; gap: 26; ink: look.ink } }
    Component {
        id: smp
        ColumnLayout {
            spacing: 4
            RowLayout {
                spacing: 9
                T { text: Smp.title; font.pixelSize: 17; font.weight: Font.Bold; font.letterSpacing: 1 }
                Rectangle { implicitWidth: 9; implicitHeight: 9; radius: 4.5; color: Smp.old ? look.dim : Smp.tone }
                T { text: Smp.stateText; color: look.dim; font.weight: Font.Medium }
            }
            T { visible: Smp.up; opacity: Smp.old ? 0.6 : 1; text: Smp.onText; font.pixelSize: 34; font.weight: Font.Bold }
            T { visible: text !== ""; opacity: Smp.old ? 0.6 : 1; text: Smp.names(8); font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.preferredWidth: 280 }
            T { Layout.topMargin: 4; text: [Smp.botText, Smp.up ? Smp.memory : "", Smp.lag].filter(x => x).join("  ·  "); visible: text !== ""; color: look.dim; font.pixelSize: 12; font.weight: Font.Medium }
            T { text: "This month: " + Smp.costText; color: look.dim; font.pixelSize: 12; font.weight: Font.Medium }
            T { visible: text !== ""; text: Smp.note; color: look.dim; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.preferredWidth: 280 }
        }
    }
    Component {
        id: calls
        ColumnLayout {
            spacing: 14
            ColumnLayout {
                spacing: 3
                T { text: Calls.missedText || "Calls"; font.pixelSize: 17; font.weight: Font.Bold; font.letterSpacing: 1 }
                RowLayout { spacing: 7
                            Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: Calls.connected ? Theme.green : look.dim }
                            T { text: Calls.phoneText; color: look.dim; font.pixelSize: 12; font.weight: Font.Medium } }
                TapHandler { onTapped: Calls.open() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            Repeater {
                model: Calls.missed.slice(0, 4)
                RowLayout {
                    id: r
                    required property var modelData
                    spacing: 9
                    Rectangle { implicitWidth: 2; Layout.fillHeight: true; color: Theme.red }
                    ColumnLayout {
                        spacing: 4
                        T { text: r.modelData.title; font.weight: Font.DemiBold; Layout.preferredWidth: 270 }
                        T { visible: text !== ""; text: [r.modelData.sub, r.modelData.when].filter(x => x).join("  ·  "); color: look.dim; font.weight: Font.Medium; font.pixelSize: 12; Layout.preferredWidth: 270 }
                    }
                    TapHandler { onTapped: Calls.open() }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
            }
            GridLayout {
                visible: Calls.people.length > 0
                columns: 3; columnSpacing: 14; rowSpacing: 8
                Repeater {
                    model: Calls.people
                    ColumnLayout {
                        id: p
                        required property var modelData
                        spacing: 1
                        T { text: p.modelData.name; font.weight: Font.DemiBold; font.underline: true; Layout.maximumWidth: 100 }
                        T { visible: text !== ""; text: p.modelData.number; color: look.dim; font.pixelSize: 10; Layout.maximumWidth: 100 }
                        TapHandler { onTapped: Calls.open() }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
        }
    }
}
