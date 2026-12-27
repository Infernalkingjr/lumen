import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

// Board: solid cards, big shapes, a colour for each thing.
Item {
    id: look
    property string wid
    signal typing(bool on)
    readonly property color track: Theme.surface2
    readonly property var tones: [Theme.red, Theme.green, Theme.yellow, Theme.blue, Theme.magenta, Theme.cyan]
    implicitWidth: loader.item?.implicitWidth ?? 0
    implicitHeight: loader.item?.implicitHeight ?? 0
    component Big: Label { font.family: "Inter Display"; font.weight: Font.Bold; font.features: { "tnum": 1 } }
    component Thick: Rectangle {
        id: th
        property real part
        property color tone
        implicitHeight: 20; radius: height / 2; color: look.track
        Rectangle { height: parent.height; width: th.part > 0 ? Math.max(height, parent.width * Math.min(1, th.part)) : 0; radius: height / 2; color: th.tone }
    }

    Loader {
        id: loader
        sourceComponent: ({ clock: clock, calendar: calendar, todo: todo, music: music, stats: stats, weather: weather, month: month,
                             news: feed, mail: feed, birthdays: feed, phone: phone, photo: photo, shortcuts: shortcuts, smp: smp, calls: calls })[look.wid] ?? null
    }

    Component {
        id: clock
        Item {
            implicitWidth: 340; implicitHeight: 148
            Big { x: 26; y: 14; text: Qt.formatDateTime(c.date, "HH"); font.pixelSize: 68; color: Theme.blue }
            Big { x: 108; y: 50; text: Qt.formatDateTime(c.date, "mm"); font.pixelSize: 68; color: Theme.mix(Theme.surface, Theme.blue, 0.75) }
            Big { anchors.right: parent.right; anchors.rightMargin: 24; y: 24; text: Qt.formatDateTime(c.date, "d MMM"); font.pixelSize: 28; color: Theme.green }
            Label { anchors.right: parent.right; anchors.rightMargin: 24; y: 98; text: Qt.formatDateTime(c.date, "dddd"); font.pixelSize: 18; color: Theme.yellow }
            SystemClock { id: c; precision: SystemClock.Minutes }
        }
    }
    Component {
        id: calendar
        Item {
            implicitWidth: 340; implicitHeight: Math.max(148, col.implicitHeight + 40)
            ColumnLayout {
                id: col
                anchors { left: parent.left; right: parent.right; margins: 22; verticalCenter: parent.verticalCenter }
                spacing: 14
                Icon { visible: Events.shown.length === 0; Layout.alignment: Qt.AlignHCenter; name: "event_available"; size: 44; color: Theme.magenta }
                Label { visible: Events.shown.length === 0; Layout.alignment: Qt.AlignHCenter; text: Events.empty; font.pixelSize: 15 }
                Repeater {
                    model: Events.shown
                    RowLayout {
                        id: ev
                        required property var modelData
                        required property int index
                        spacing: 14
                        Icon { name: "event"; filled: true; size: 26; color: look.tones[ev.index % 6] }
                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true
                            Label { text: ev.modelData.title; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Label { text: Events.when(ev.modelData); font.pixelSize: 12; color: look.tones[ev.index % 6]; Layout.fillWidth: true }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: todo
        Item {
            implicitWidth: 300; implicitHeight: col.implicitHeight + 40
            ColumnLayout {
                id: col
                anchors { fill: parent; margins: 20 }
                spacing: 13
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 64; radius: 10; color: look.track
                    Row { anchors.centerIn: parent; spacing: 14
                          Icon { name: "task_alt"; size: 34; filled: true; color: Theme.blue; anchors.verticalCenter: parent.verticalCenter }
                          Big { text: Todo.left + " to do"; font.pixelSize: 26; anchors.verticalCenter: parent.verticalCenter } }
                }
                Repeater {
                    model: Todo.rows.slice(0, 7)
                    RowLayout {
                        id: row
                        required property var modelData
                        required property int index
                        spacing: 14
                        opacity: modelData.done ? 0.5 : 1
                        Icon { name: row.modelData.done ? "check_circle" : "circle"; filled: true; size: 20; color: look.tones[row.index % 6]; TodoTap { row: row.modelData } }
                        Label { text: row.modelData.text; font.pixelSize: 15; color: look.tones[row.index % 6]; font.strikeout: row.modelData.done; Layout.fillWidth: true; TodoTap { row: row.modelData; title: true } }
                        Label { visible: text !== ""; text: row.modelData.when; font.pixelSize: 12; color: row.modelData.late ? Theme.red : Theme.subtext }
                    }
                }
                Label { visible: Todo.rows.length > 7; text: "and " + (Todo.rows.length - 7) + " more"; color: Theme.subtext }
                AddBox { Layout.fillWidth: true; onAdd: t => Todo.add(t); onTyping: on => look.typing(on) }
            }
        }
    }
    Component {
        id: music
        Item {
            implicitWidth: 420; implicitHeight: 196
            ClippingRectangle {
                x: 16; y: 16; width: 164; height: 164; radius: 10; color: look.track
                Icon { anchors.centerIn: parent; name: "music_note"; size: 60; color: Theme.magenta }
                Image { anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(328, 328) }
            }
            ColumnLayout {
                anchors { fill: parent; leftMargin: 196; rightMargin: 16; topMargin: 20; bottomMargin: 18 }
                spacing: 6
                Label { text: Play.title; font.pixelSize: 17; font.weight: Font.Bold; color: Theme.green; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                Label { text: Play.artist; font.pixelSize: 13; color: Theme.yellow; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 14
                    opacity: Play.has ? 1 : 0.4; enabled: Play.has
                    IconButton { icon: "skip_previous"; filled: true; iconSize: 24; iconColor: Theme.yellow; onClicked: Play.previous() }
                    Rectangle {
                        implicitWidth: 46; implicitHeight: 46; radius: 23; color: Theme.green
                        Icon { anchors.centerIn: parent; name: Play.playing ? "pause" : "play_arrow"; filled: true; size: 26; color: Theme.surface }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Play.toggle() }
                    }
                    IconButton { icon: "skip_next"; filled: true; iconSize: 24; iconColor: Theme.yellow; onClicked: Play.next() }
                }
                Item { Layout.fillHeight: true }
                Thick { Layout.fillWidth: true; implicitHeight: 14; radius: 5; part: Play.part; tone: Theme.magenta }
            }
        }
    }
    Component {
        id: stats
        Item {
            implicitWidth: 340; implicitHeight: 212
            ColumnLayout {
                anchors { fill: parent; margins: 24 }
                spacing: 0
                Repeater {
                    model: [
                        { icon: "memory", value: Stats.cpu, text: Stats.cpuText, tone: Theme.red },
                        { icon: "memory_alt", value: Stats.mem, text: Stats.memText, tone: Theme.green },
                        { icon: "device_thermostat", value: Stats.temp / 100, text: Stats.tempText, tone: Theme.yellow },
                        { icon: "hard_drive", value: Stats.disk, text: Math.round(Stats.disk * 100) + "%", tone: Theme.cyan }
                    ]
                    RowLayout {
                        id: r
                        required property var modelData
                        Layout.fillHeight: true
                        spacing: 16
                        Icon { name: r.modelData.icon; size: 28; color: r.modelData.tone }
                        Thick { Layout.fillWidth: true; part: r.modelData.value; tone: r.modelData.tone }
                        Label { text: r.modelData.text; font.pixelSize: 14; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: 38; font.features: { "tnum": 1 } }
                    }
                }
            }
        }
    }
    Component {
        id: weather
        Item {
            implicitWidth: 420; implicitHeight: Weather.ready ? 236 : 172
            Icon { x: 24; y: 22; name: Weather.ready ? Weather.icon(Weather.now.sky, Weather.night) : "partly_cloudy_day"; size: 92; color: Weather.ready ? Weather.tone(Weather.now.sky) : Theme.magenta }
            Big { anchors.right: parent.right; anchors.rightMargin: 28; y: 28; visible: Weather.ready; text: Weather.temp + "C"; font.pixelSize: 58; color: Theme.cyan }
            Column {
                visible: Weather.ready
                y: 134; width: parent.width; spacing: 8
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.sky; font.pixelSize: 26; font.weight: Font.Bold; color: Theme.red }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.place + ", feels like " + Weather.deg(Weather.now?.feels_like ?? 0); font.pixelSize: 14 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.range(0); font.pixelSize: 13; color: Theme.subtext }
            }
            Label { visible: !Weather.town; x: 140; y: 46; text: "Weather"; font.pixelSize: 22; font.weight: Font.Bold; color: Theme.red }
            AddBox { visible: !Weather.town; x: 140; y: 84; width: 252; hint: "Which town?"; onAdd: t => Desktop.setTown(t); onTyping: on => look.typing(on) }
            WeatherNote { x: 140; y: 58; width: 252; font.pixelSize: 14 }
        }
    }
    Component {
        id: month
        Item {
            implicitWidth: 300; implicitHeight: grid.height + 78
            Label { x: 24; y: 18; text: grid.title; font.pixelSize: 22; font.weight: Font.Bold; color: Theme.red }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 18
                IconButton { icon: "chevron_left"; iconSize: 22; iconColor: Theme.green; implicitWidth: 28; implicitHeight: 28; onClicked: grid.offset-- }
                IconButton { icon: "chevron_right"; iconSize: 22; iconColor: Theme.green; implicitWidth: 28; implicitHeight: 28; onClicked: grid.offset++ }
            }
            MonthGrid { id: grid; anchors.horizontalCenter: parent.horizontalCenter; y: 56; cellW: 37; cellH: 32; size: 14; dim: Theme.yellow; mark: Theme.blue; markInk: Theme.surface }
        }
    }
    Component {
        id: feed
        Item {
            id: c
            readonly property var f: Feeds.of(look.wid)
            readonly property color tone: look.wid === "news" ? Theme.yellow : look.wid === "mail" ? Theme.red : Theme.magenta
            implicitWidth: 340; implicitHeight: col.implicitHeight + 40
            ColumnLayout {
                id: col
                anchors { fill: parent; margins: 20 }
                spacing: 13
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 64; radius: 10; color: look.track
                    Row { anchors.centerIn: parent; spacing: 14
                          Icon { name: c.f.icon; size: 34; filled: true; color: c.tone; anchors.verticalCenter: parent.verticalCenter }
                          Big { text: c.f.count || c.f.title; font.pixelSize: 26; anchors.verticalCenter: parent.verticalCenter } }
                    MouseArea { anchors.fill: parent; enabled: look.wid !== "birthdays"; cursorShape: Qt.PointingHandCursor; onClicked: Feeds.open(look.wid) }
                }
                Repeater {
                    model: c.f.rows.slice(0, 4)
                    RowLayout {
                        id: r
                        required property var modelData
                        required property int index
                        spacing: 14
                        Icon { name: "circle"; filled: true; size: 14; color: look.tones[r.index % 6]; Layout.alignment: Qt.AlignTop; Layout.topMargin: 3 }
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Label { text: r.modelData.title; font.pixelSize: 14; font.weight: Font.DemiBold; wrapMode: look.wid === "news" ? Text.Wrap : Text.NoWrap; maximumLineCount: 2; Layout.fillWidth: true }
                            Label { visible: text !== ""; text: r.modelData.sub; font.pixelSize: 12; color: look.tones[r.index % 6]; Layout.fillWidth: true }
                        }
                        Label { text: r.modelData.when; font.pixelSize: 12; color: Theme.subtext; Layout.alignment: Qt.AlignTop; Layout.topMargin: 2 }
                    TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid, r.modelData) }
                    HoverHandler { enabled: look.wid !== "birthdays"; cursorShape: Qt.PointingHandCursor }
                    }
                }
                Label { visible: text !== ""; text: c.f.note; color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3; horizontalAlignment: c.f.rows.length ? Text.AlignLeft : Text.AlignHCenter; Layout.fillWidth: true }
                PillButton { visible: c.f.button !== ""; Layout.alignment: Qt.AlignHCenter; text: c.f.button; icon: "add"; onClicked: Feeds.open(look.wid) }
            }
        }
    }
    Component {
        id: phone
        Item {
            implicitWidth: 340; implicitHeight: 148
            Icon { x: 20; y: 24; name: Phone.icon; size: 64; color: Theme.magenta }
            Big { x: 96; y: 16; text: Phone.level >= 0 ? Phone.levelText : "Phone"; font.pixelSize: 40; color: Theme.cyan }
            Label { x: 98; y: 68; width: 218; text: Phone.known && !Phone.note ? Phone.name + ", " + Phone.seen.toLowerCase() : Phone.seen; font.pixelSize: 13; color: Theme.yellow }
            Rectangle {
                visible: Phone.known && Phone.on; enabled: Phone.canRing; opacity: enabled ? 1 : 0.4
                anchors.right: parent.right; anchors.rightMargin: 24; y: 20; width: 44; height: 44; radius: 22; color: Theme.green
                Icon { anchors.centerIn: parent; name: "notifications_active"; filled: true; size: 24; color: Theme.surface }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Phone.ring() }
            }
            Thick { x: 24; y: 104; width: parent.width - 48; part: Math.max(0, Phone.level) / 100; tone: Phone.tone }
        }
    }
    Component { id: photo; Item { implicitWidth: 340; implicitHeight: 240; PhotoView { anchors { fill: parent; margins: 14 } radius: 10; ink: Theme.magenta } } }
    Component { id: shortcuts; Item { implicitWidth: g.implicitWidth + 40; implicitHeight: g.implicitHeight + 40; PickGrid { id: g; anchors.centerIn: parent; size: 46; pad: 15; gap: 14; plate: look.track; plateRadius: 12; ink: Theme.green } } }
    Component {
        id: smp
        Item {
            implicitWidth: 340; implicitHeight: sc.implicitHeight + 40
            ColumnLayout {
                id: sc
                anchors { fill: parent; margins: 20 }
                spacing: 13
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 64; radius: 10; color: look.track
                    Row { anchors.centerIn: parent; spacing: 14
                          Icon { name: "dns"; size: 34; filled: true; color: Smp.tone; anchors.verticalCenter: parent.verticalCenter }
                          Big { text: Smp.title; font.pixelSize: 26; anchors.verticalCenter: parent.verticalCenter } }
                }
                RowLayout {
                    opacity: Smp.old ? 0.6 : 1
                    Big { text: Smp.up ? Smp.onText : Smp.stateText; font.pixelSize: 18; Layout.fillWidth: true }
                    Label { text: Smp.botText; color: Theme.subtext; font.pixelSize: 12 }
                }
                Flow {
                    visible: Smp.players.length > 0 && Smp.up
                    opacity: Smp.old ? 0.6 : 1
                    Layout.fillWidth: true
                    spacing: 14
                    Repeater {
                        model: Smp.players.slice(0, 8)
                        Row { id: r; required property string modelData; required property int index; spacing: 6
                              Icon { name: "circle"; filled: true; size: 11; color: look.tones[r.index % 6]; anchors.verticalCenter: parent.verticalCenter }
                              Label { text: r.modelData; font.pixelSize: 14; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
                    }
                    Label { visible: Smp.players.length > 8; text: "and " + (Smp.players.length - 8) + " more"; color: Theme.subtext; font.pixelSize: 12 }
                }
                RowLayout {
                    spacing: 8
                    Icon { visible: Smp.up; name: "memory_alt"; size: 20; color: Theme.green }
                    Label { visible: Smp.up; text: Smp.memory; font.weight: Font.DemiBold; Layout.rightMargin: 10 }
                    Icon { name: "payments"; size: 20; color: Theme.yellow }
                    Label { text: Smp.costShort; font.weight: Font.DemiBold; Layout.fillWidth: true }
                }
                Label { visible: text !== ""; text: Smp.lag; color: Theme.red; font.pixelSize: 12; font.weight: Font.DemiBold }
                Label { visible: text !== ""; text: Smp.note; color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
            }
        }
    }
    Component {
        id: calls
        Item {
            implicitWidth: 340; implicitHeight: cc.implicitHeight + 40
            ColumnLayout {
                id: cc
                anchors { fill: parent; margins: 20 }
                spacing: 13
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 64; radius: 10; color: look.track
                    Row { anchors.centerIn: parent; spacing: 14
                          Icon { name: Calls.count ? "phone_missed" : "call"; size: 34; filled: true; color: Calls.count ? Theme.red : Theme.green; anchors.verticalCenter: parent.verticalCenter }
                          Big { text: Calls.count ? Calls.count + " missed" : "Calls"; font.pixelSize: 26; anchors.verticalCenter: parent.verticalCenter } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Calls.open() }
                }
                Repeater {
                    model: Calls.missed.slice(0, 3)
                    RowLayout {
                        id: r
                        required property var modelData
                        required property int index
                        spacing: 14
                        Icon { name: "circle"; filled: true; size: 14; color: look.tones[r.index % 6] }
                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true
                            Label { text: r.modelData.title; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Label { visible: text !== ""; text: r.modelData.number; font.pixelSize: 12; color: look.tones[r.index % 6] }
                        }
                        Label { text: [r.modelData.times, r.modelData.when].filter(x => x).join(", "); font.pixelSize: 12; color: Theme.subtext }
                        TapHandler { onTapped: Calls.open() }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
                GridLayout {
                    visible: Calls.people.length > 0
                    columns: 3; columnSpacing: 8; rowSpacing: 12
                    Repeater {
                        model: Calls.people
                        ColumnLayout {
                            id: p
                            required property var modelData
                            required property int index
                            spacing: 5
                            Layout.fillWidth: true; Layout.preferredWidth: 1
                            Rectangle { Layout.alignment: Qt.AlignHCenter; implicitWidth: 46; implicitHeight: 46; radius: 23; color: look.tones[(p.index + 3) % 6]
                                        Label { anchors.centerIn: parent; text: Calls.initials(p.modelData.name); font.pixelSize: 16; font.weight: Font.Bold; color: Theme.surface } }
                            Label { text: p.modelData.name; font.pixelSize: 12; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                            Label { visible: text !== ""; text: p.modelData.number; font.pixelSize: 10; color: Theme.subtext; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                            TapHandler { onTapped: Calls.open() }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }
                RowLayout { spacing: 8; Icon { name: Calls.connected ? "smartphone" : "mobile_off"; size: 20; color: Calls.tone }
                            Label { text: Calls.phoneText; font.pixelSize: 12; color: Theme.subtext; Layout.fillWidth: true } }
            }
        }
    }
}
