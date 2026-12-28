import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

// Glass: see-through, blurred cards. The frame draws the glass.
Item {
    id: look
    property string wid
    signal typing(bool on)
    readonly property color dim: Theme.alpha(Theme.text, 0.8)
    readonly property color track: Theme.alpha(Theme.text, 0.18)
    implicitWidth: loader.item?.implicitWidth ?? 0
    implicitHeight: loader.item?.implicitHeight ?? 0

    // content with room around it
    component Pad: Item {
        id: pad
        default property alias inside: box.data
        property real w: 268
        property real least: 0
        property alias spacing: box.spacing
        implicitWidth: w; implicitHeight: Math.max(least, box.implicitHeight + 28)
        ColumnLayout { id: box; anchors { fill: parent; margins: 14 } }
    }
    component Small: Label { font.pixelSize: 11; font.weight: Font.DemiBold; color: look.dim }

    Loader {
        id: loader
        sourceComponent: ({ clock: clock, calendar: calendar, todo: todo, music: music, stats: stats, weather: weather, month: month,
                             news: feed, mail: feed, birthdays: feed, phone: phone, photo: photo, shortcuts: shortcuts, smp: smp, calls: calls })[look.wid] ?? null
    }

    Component {
        id: clock
        Pad {
            spacing: 2
            Row {
                Layout.alignment: Qt.AlignHCenter
                Label { id: hm; text: Theme.time(c.date, true); font.family: Theme.big; font.pixelSize: Theme.bigPx(62); font.weight: Font.Bold; font.letterSpacing: -1; font.features: { "tnum": 1 } }
                Label { anchors.baseline: hm.baseline; text: Qt.formatDateTime(c.date, ":ss"); font.family: Theme.big; font.pixelSize: Theme.bigPx(34); font.weight: Font.DemiBold; color: look.dim; font.features: { "tnum": 1 } }
            }
            Label { Layout.alignment: Qt.AlignHCenter; text: Qt.formatDateTime(c.date, "dddd, d MMMM"); font.pixelSize: 14; font.weight: Font.Medium; color: look.dim }
            SystemClock { id: c; precision: SystemClock.Seconds; enabled: !Desktop.covered }
        }
    }
    Component {
        id: calendar
        Pad {
            least: 126
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 14
                ColumnLayout {
                    Layout.alignment: Qt.AlignTop
                    spacing: -2
                    Small { text: Qt.formatDate(Events.now, "ddd").toUpperCase(); color: Theme.accent }
                    Label { text: Qt.formatDate(Events.now, "d"); font.family: Theme.big; font.pixelSize: Theme.bigPx(40); font.weight: Font.Medium; Layout.minimumWidth: 48 }
                }
                ColumnLayout {
                    Layout.alignment: Qt.AlignTop; Layout.fillWidth: true
                    spacing: 8
                    Label { visible: Events.shown.length === 0; text: Events.empty; color: look.dim; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
                    Repeater {
                        model: Events.shown.slice(0, 4)
                        RowLayout {
                            id: ev
                            required property var modelData
                            required property int index
                            spacing: 8
                            Rectangle { implicitWidth: 3; Layout.fillHeight: true; radius: 2; color: Events.tone(ev.index) }
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                Label { text: ev.modelData.title; font.pixelSize: 12; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Small { text: Events.when(ev.modelData); font.weight: Font.Medium; Layout.fillWidth: true }
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: todo
        Pad {
            spacing: 8
            least: 126
            RowLayout {
                spacing: 6
                Icon { name: "checklist"; size: 15; color: look.dim }
                Small { text: "To-do"; Layout.fillWidth: true }
                Small { visible: Todo.rows.length > 0; text: Todo.done + "/" + Todo.rows.length }
            }
            Repeater {
                model: Todo.rows.slice(0, 7)
                RowLayout {
                    id: row
                    required property var modelData
                    required property int index
                    spacing: 9
                    Rectangle { implicitWidth: 15; implicitHeight: 15; radius: 5; border.width: 1.5; border.color: look.dim; color: row.modelData.done ? look.dim : "transparent"; TodoTap { row: row.modelData } }
                    Label { text: row.modelData.text; font.weight: Font.DemiBold; font.strikeout: row.modelData.done; opacity: row.modelData.done ? 0.6 : 1; Layout.fillWidth: true; TodoTap { row: row.modelData; title: true } }
                    Small { visible: text !== ""; text: row.modelData.when; color: row.modelData.late ? Theme.red : look.dim }
                }
            }
            Small { visible: Todo.rows.length > 7; text: "and " + (Todo.rows.length - 7) + " more" }
            Item { Layout.fillHeight: true }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: look.track }
            AddBox { plain: true; Layout.fillWidth: true; onAdd: t => Todo.add(t); onTyping: on => look.typing(on) }
        }
    }
    Component {
        id: music
        Pad {
            spacing: 10
            RowLayout {
                spacing: 12
                ClippingRectangle {
                    implicitWidth: 52; implicitHeight: 52; radius: 10; color: look.track
                    Icon { anchors.centerIn: parent; name: "music_note"; size: 24; color: look.dim }
                    Image { anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(104, 104) }
                }
                ColumnLayout {
                    spacing: 2
                    Layout.fillWidth: true
                    Label { text: Play.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Small { visible: text !== ""; text: Play.artist; font.weight: Font.Medium; Layout.fillWidth: true }
                }
            }
            RowLayout {
                visible: Play.has
                spacing: 6
                Rectangle {
                    implicitWidth: 74; implicitHeight: 28; radius: 14; color: look.track
                    Row { anchors.centerIn: parent; spacing: 4
                          Icon { name: Play.playing ? "pause" : "play_arrow"; size: 18; filled: true }
                          Label { text: Play.playing ? "Pause" : "Play"; font.pixelSize: 11; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Play.toggle() }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: Play.timed ? look.track : "transparent"
                            Rectangle { width: parent.width * Play.part; height: 4; radius: 2; color: Theme.text } }
                IconButton { icon: "skip_previous"; filled: true; implicitWidth: 28; implicitHeight: 28; onClicked: Play.previous() }
                IconButton { icon: "skip_next"; filled: true; implicitWidth: 28; implicitHeight: 28; onClicked: Play.next() }
            }
        }
    }
    Component {
        id: stats
        Pad {
            spacing: 11
            Repeater {
                model: [
                    { icon: "memory", label: "Processor", value: Stats.cpu, text: Stats.cpuText },
                    { icon: "memory_alt", label: "Memory", value: Stats.mem, text: Stats.memUsed.toFixed(1) + " / " + Math.round(Stats.memTotal) + " GB" },
                    { icon: "hard_drive", label: "Disk", value: Stats.disk, text: Math.round(Stats.diskUsed) + " / " + Math.round(Stats.diskTotal) + " GB" },
                    { icon: "device_thermostat", label: "Heat", value: Stats.temp / 100, text: Stats.tempText }
                ]
                ColumnLayout {
                    id: r
                    required property var modelData
                    spacing: 5
                    RowLayout {
                        spacing: 7
                        Icon { name: r.modelData.icon; size: 15; color: look.dim }
                        Label { text: r.modelData.label; font.pixelSize: 12; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Label { text: r.modelData.text; font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: look.track
                                Rectangle { width: parent.width * Math.min(1, r.modelData.value); height: 4; radius: 2; color: r.modelData.value > 0.9 ? Theme.red : Theme.accent } }
                }
            }
        }
    }
    Component {
        id: weather
        Pad {
            spacing: 8
            RowLayout {
                visible: Weather.ready
                ColumnLayout {
                    spacing: -2
                    Label { text: Weather.place; font.weight: Font.DemiBold; Layout.maximumWidth: 120 }
                    Label { text: Weather.temp; font.family: Theme.big; font.pixelSize: Theme.bigPx(42); font.weight: Font.Light }
                }
                Item { Layout.fillWidth: true }
                ColumnLayout {
                    spacing: 2
                    Icon { Layout.alignment: Qt.AlignRight; name: Weather.icon(Weather.now?.sky ?? "", Weather.night); size: 20; filled: true; color: Weather.tone(Weather.now?.sky ?? "") }
                    Label { Layout.alignment: Qt.AlignRight; text: Weather.sky; font.pixelSize: 11; font.weight: Font.DemiBold }
                    Label { Layout.alignment: Qt.AlignRight; text: "H:" + Weather.deg(Weather.days[0]?.high ?? 0) + " L:" + Weather.deg(Weather.days[0]?.low ?? 0); font.pixelSize: 11; font.weight: Font.DemiBold }
                }
            }
            RowLayout {
                visible: Weather.ready
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: Math.max(0, Weather.days.length - 1)
                    ColumnLayout {
                        id: d
                        required property int index
                        readonly property var day: Weather.days[index + 1]
                        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999
                        spacing: 4
                        Small { text: Weather.dayName(d.index + 1); Layout.alignment: Qt.AlignHCenter }
                        Icon { name: Weather.icon(d.day?.sky ?? ""); size: 19; filled: true; color: Weather.tone(d.day?.sky ?? ""); Layout.alignment: Qt.AlignHCenter }
                        Label { text: Weather.deg(d.day?.high ?? 0); font.pixelSize: 12; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                    }
                }
            }
            Label { visible: !Weather.ready; text: "Weather"; font.weight: Font.DemiBold }
            WeatherNote { Layout.fillWidth: true }
            AddBox { visible: !Weather.town; hint: "Which town?"; Layout.fillWidth: true; onAdd: t => Desktop.setTown(t); onTyping: on => look.typing(on) }
        }
    }
    Component {
        id: month
        Pad {
            w: 200
            spacing: 4
            RowLayout {
                Small { text: grid.title.toUpperCase(); color: Theme.text; Layout.fillWidth: true; Layout.leftMargin: 6 }
                IconButton { icon: "chevron_left"; iconSize: 16; implicitWidth: 20; implicitHeight: 20; onClicked: grid.offset-- }
                IconButton { icon: "chevron_right"; iconSize: 16; implicitWidth: 20; implicitHeight: 20; onClicked: grid.offset++ }
            }
            MonthGrid { id: grid; Layout.alignment: Qt.AlignHCenter; cellW: 24.5; cellH: 22; size: 11; letters: 1; weight: Font.DemiBold; dim: Theme.alpha(Theme.text, 0.6); mark: Theme.text; markInk: Theme.bg }
        }
    }
    Component {
        id: feed
        Pad {
            id: c
            readonly property var f: Feeds.of(look.wid)
            spacing: 9
            RowLayout {
                spacing: 6
                Icon { name: c.f.icon; size: 15; color: look.dim }
                Small { text: c.f.title; Layout.fillWidth: true }
                Small { text: c.f.count }
                TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid) }
            }
            Repeater {
                model: c.f.rows.slice(0, 4)
                ColumnLayout {
                    id: r
                    required property var modelData
                    spacing: 1
                    RowLayout {
                        Label { text: r.modelData.title; font.pixelSize: 12; font.weight: Font.DemiBold; wrapMode: look.wid === "news" ? Text.Wrap : Text.NoWrap; maximumLineCount: 2; Layout.fillWidth: true }
                        Small { visible: look.wid !== "news"; text: r.modelData.when }
                    }
                    Small { visible: text !== ""; font.weight: Font.Medium; Layout.fillWidth: true
                            text: look.wid === "news" ? r.modelData.sub + "  ·  " + r.modelData.when : r.modelData.sub }
                    TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid, r.modelData) }
                    HoverHandler { enabled: look.wid !== "birthdays"; cursorShape: Qt.PointingHandCursor }
                }
            }
            Small { visible: text !== ""; text: c.f.note; font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
            PillButton { visible: c.f.button !== ""; text: c.f.button; icon: "add"; onClicked: Feeds.open(look.wid) }
        }
    }
    Component {
        id: phone
        Pad {
            RowLayout {
                spacing: 12
                Ring { size: 46; line: 4; value: Math.max(0, Phone.level) / 100; color: Phone.tone; Icon { anchors.centerIn: parent; name: Phone.icon; size: 20 } }
                ColumnLayout {
                    spacing: 1
                    Layout.fillWidth: true
                    Label { text: (Phone.known ? Phone.name : "Phone") + (Phone.level >= 0 ? "  " + Phone.levelText : ""); font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Small { text: Phone.seen; font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
                }
                IconButton { visible: Phone.known && Phone.on; enabled: Phone.canRing; opacity: enabled ? 1 : 0.4; icon: "notifications_active"; filled: true; onClicked: Phone.ring() }
            }
        }
    }
    Component { id: photo; Item { implicitWidth: 268; implicitHeight: 200; PhotoView { anchors { fill: parent; margins: 7 } radius: 16 } } }
    Component { id: shortcuts; Item { implicitWidth: g.implicitWidth + 36; implicitHeight: g.implicitHeight + 36; PickGrid { id: g; anchors.centerIn: parent; size: 44; gap: 22 } } }
    Component {
        id: smp
        Pad {
            spacing: 8
            RowLayout {
                spacing: 6
                Icon { name: "dns"; size: 15; color: look.dim }
                Small { text: Smp.title; Layout.fillWidth: true }
                Rectangle { implicitWidth: 7; implicitHeight: 7; radius: 3.5; color: Smp.tone }
                Small { text: Smp.stateText }
            }
            RowLayout {
                visible: Smp.up
                opacity: Smp.old ? 0.6 : 1
                Label { text: Smp.onText; font.pixelSize: 20; font.weight: Font.Bold; Layout.fillWidth: true }
                Small { text: Smp.botText }
            }
            Label { visible: text !== ""; opacity: Smp.old ? 0.6 : 1; text: Smp.names(6); font.pixelSize: 12; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
            RowLayout {
                spacing: 5
                Icon { visible: Smp.up; name: "memory_alt"; size: 14; color: look.dim }
                Small { visible: Smp.up; text: Smp.memory; Layout.rightMargin: 8 }
                Icon { name: "payments"; size: 14; color: look.dim }
                Small { text: Smp.costShort; Layout.fillWidth: true }
                Small { text: Smp.lag }
            }
            Small { visible: text !== ""; text: Smp.note; font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
        }
    }
    Component {
        id: calls
        Pad {
            spacing: 9
            RowLayout {
                spacing: 6
                Icon { name: "call"; size: 15; color: look.dim }
                Small { text: Calls.missedText || "Calls"; Layout.fillWidth: true }
                Rectangle { implicitWidth: 7; implicitHeight: 7; radius: 3.5; color: Calls.tone }
                Small { text: Calls.phoneText }
                TapHandler { onTapped: Calls.open() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            GridLayout {
                visible: Calls.people.length > 0
                columns: 3; columnSpacing: 6; rowSpacing: 8
                Repeater {
                    model: Calls.people
                    ColumnLayout {
                        id: p
                        required property var modelData
                        spacing: 3
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        Rectangle { Layout.alignment: Qt.AlignHCenter; implicitWidth: 38; implicitHeight: 38; radius: 19; color: look.track
                                    Label { anchors.centerIn: parent; text: Calls.initials(p.modelData.name); font.pixelSize: 13; font.weight: Font.DemiBold } }
                        Small { text: p.modelData.name; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                        Small { visible: text !== ""; text: p.modelData.number; font.pixelSize: 9; font.weight: Font.Medium; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                        TapHandler { onTapped: Calls.open() }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
            Repeater {
                model: Calls.missed.slice(0, 3)
                RowLayout {
                    id: r
                    required property var modelData
                    spacing: 7
                    Icon { name: "call_missed"; size: 15; color: Theme.red }
                    ColumnLayout {
                        spacing: 1
                        Layout.fillWidth: true
                        Label { text: r.modelData.title; font.pixelSize: 12; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Small { visible: text !== ""; text: r.modelData.number; font.weight: Font.Medium }
                    }
                    Small { text: [r.modelData.times, r.modelData.when].filter(x => x).join(", ") }
                    TapHandler { onTapped: Calls.open() }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
            }
        }
    }
}
