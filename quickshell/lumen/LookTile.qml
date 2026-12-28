import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets

// Tile: small squares in one colour.
Item {
    id: look
    property string wid
    signal typing(bool on)
    readonly property color ink: Theme.accent
    readonly property color dim: Theme.alpha(ink, 0.55)
    implicitWidth: 172; implicitHeight: 172
    component T: Label { color: look.ink; font.weight: Font.DemiBold }

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: ({ clock: clock, calendar: calendar, todo: todo, music: music, stats: stats, weather: weather, month: month,
                             news: feed, mail: feed, birthdays: feed, phone: phone, photo: photo, shortcuts: shortcuts, smp: smp, calls: calls })[look.wid] ?? null
    }

    Component { id: clock; Item { AnalogClock { anchors.centerIn: parent; size: 156 } } }
    Component {
        id: calendar
        Item {
            readonly property var next: Events.shown[0] ?? null
            Row {
                id: top
                anchors.horizontalCenter: parent.horizontalCenter; y: 12; spacing: 6
                T { text: Qt.formatDate(Events.now, "ddd"); font.pixelSize: 25; font.weight: Font.Bold }
                T { text: Qt.formatDate(Events.now, "MMM"); font.pixelSize: 25; font.weight: Font.Bold; color: look.dim }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 30; text: Qt.formatDate(Events.now, "d"); font.family: Theme.big; font.pixelSize: Theme.bigPx(82); font.weight: Font.Bold; font.letterSpacing: -2 }
            T { x: 14; width: parent.width - 28; y: 126; horizontalAlignment: Text.AlignHCenter; text: next ? next.title : Events.failed ? "No calendar" : Events.ready ? "Nothing on" : ""; font.pixelSize: 12 }
            T { x: 14; width: parent.width - 28; y: 143; horizontalAlignment: Text.AlignHCenter; visible: next !== null; text: next ? Events.when(next) : ""; font.pixelSize: 11; font.weight: Font.Medium; color: look.dim }
        }
    }
    Component {
        id: todo
        Item {
            readonly property var open: Todo.rows.filter(t => !t.done)
            T { x: 14; y: 11; text: "To-do"; font.pixelSize: 15; font.weight: Font.Bold }
            T { anchors.right: parent.right; anchors.rightMargin: 14; y: 9; text: open.length; font.pixelSize: 19; font.weight: Font.Bold }
            Column {
                x: 14; y: 36; width: parent.width - 28
                Repeater {
                    model: open.slice(0, 3)
                    Item {
                        id: row
                        required property var modelData
                        width: parent.width; height: 32
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; radius: 8; color: "transparent"; border.width: 1.5; border.color: look.ink; TodoTap { row: row.modelData } }
                        T { x: 25; width: parent.width - 25; y: due.visible ? 2 : 8; text: row.modelData.text; font.weight: Font.Medium; TodoTap { row: row.modelData; title: true } }
                        T { id: due; visible: text !== ""; x: 25; y: 17; text: row.modelData.when; font.pixelSize: 10; color: row.modelData.late ? Theme.red : look.dim }
                        Rectangle { x: 25; width: parent.width - 25; height: 1; anchors.bottom: parent.bottom; color: Theme.alpha(look.ink, 0.18) }
                    }
                }
            }
            Rectangle { x: 14; y: 142; width: 15; height: 15; radius: 8; color: "transparent"; border.width: 1.5; border.color: Theme.alpha(look.ink, 0.35) }
            AddBox { x: 39; y: 138; width: parent.width - 53; plain: true; ink: look.ink; size: 13; hint: "Add"; onAdd: t => Todo.add(t); onTyping: on => look.typing(on) }
        }
    }
    Component {
        id: music
        ClippingRectangle {
            radius: 28; color: "transparent"
            Icon { visible: art.status !== Image.Ready; anchors.horizontalCenter: parent.horizontalCenter; y: 34; name: "music_note"; size: 46; color: look.dim }
            Image { id: art; anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(344, 344) }
            Rectangle { visible: art.status === Image.Ready; anchors.fill: parent
                        gradient: Gradient { GradientStop { position: 0.3; color: "transparent" } GradientStop { position: 1; color: "#e0000000" } } }
            readonly property color ink: art.status === Image.Ready ? "#ffffff" : look.ink
            T { x: 14; y: 122; width: Play.has ? 104 : parent.width - 28; text: Play.title; color: ink; horizontalAlignment: Play.has ? Text.AlignLeft : Text.AlignHCenter }
            T { x: 14; y: 140; width: 104; text: Play.artist; color: Theme.alpha(ink, 0.75); font.pixelSize: 11; font.weight: Font.Medium }
            Rectangle {
                visible: Play.has; x: 124; y: 122; width: 36; height: 36; radius: 18; color: look.ink
                Icon { anchors.centerIn: parent; name: Play.playing ? "pause" : "play_arrow"; filled: true; size: 22; color: Theme.accentFg }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Play.toggle() }
            }
        }
    }
    Component {
        id: stats
        Item {
            Ring { x: 12; y: 12; size: 70; line: 7; value: Stats.cpu; color: look.ink; Icon { anchors.centerIn: parent; name: "memory"; size: 30; color: look.ink } }
            Column {
                anchors.right: parent.right; anchors.rightMargin: 16; y: 20; spacing: 10
                T { anchors.right: parent.right; text: Stats.memText; font.pixelSize: 17 }
                T { anchors.right: parent.right; text: Stats.tempText; font.pixelSize: 17; color: Stats.temp >= 85 ? Theme.red : look.dim }
            }
            T { x: 13; y: 92; text: Stats.cpuText; font.family: Theme.big; font.pixelSize: Theme.bigPx(54); font.weight: Font.Medium; font.letterSpacing: -1; font.features: { "tnum": 1 } }
        }
    }
    Component {
        id: weather
        Item {
            T { x: 14; y: 12; width: parent.width - 28; text: Weather.place || "Weather"; font.pixelSize: 16; font.weight: Font.Bold }
            WeatherNote { x: 14; y: 42; width: parent.width - 28; color: look.ink }
            AddBox { visible: !Weather.town; x: 14; y: 126; width: parent.width - 28; ink: look.ink; hint: "Which town?"; onAdd: t => Desktop.setTown(t); onTyping: on => look.typing(on) }
            Icon { visible: !Weather.town; x: 14; y: 48; name: "partly_cloudy_day"; size: 52; color: look.dim }
            T { visible: Weather.ready; x: 13; y: 32; text: Weather.temp; font.family: Theme.big; font.pixelSize: Theme.bigPx(50); font.weight: Font.Medium }
            Icon { visible: Weather.ready; x: 13; y: 98; name: Weather.icon(Weather.now?.sky ?? "", Weather.night); size: 22; filled: true; color: look.ink }
            T { visible: Weather.ready; x: 14; y: 124; width: parent.width - 28; text: Weather.sky; color: look.dim }
            T { visible: Weather.ready; x: 14; y: 142; text: Weather.deg(Weather.days[0]?.high ?? 0) + "  " + Weather.deg(Weather.days[0]?.low ?? 0); color: look.dim }
        }
    }
    Component {
        id: month
        Item {
            T { x: 17; y: 11; text: grid.title.toUpperCase(); font.pixelSize: 12; font.weight: Font.Bold
                TapHandler { onTapped: grid.offset = 0 } }
            MonthGrid { id: grid; anchors.horizontalCenter: parent.horizontalCenter; y: 28; cellW: 21; cellH: lead + count > 35 ? 18.5 : 21; size: 11.5; letters: 1; weight: Font.DemiBold; ink: look.ink; dim: look.dim }
            WheelHandler { onWheel: e => grid.offset += e.angleDelta.y > 0 ? -1 : 1 }
        }
    }
    Component {
        id: feed
        Item {
            id: c
            readonly property var f: Feeds.of(look.wid)
            readonly property var first: f.rows[0] ?? null
            readonly property bool news: look.wid === "news"
            Icon { x: 13; y: 12; name: c.f.icon; filled: true; size: 24; color: look.ink }
            T { anchors.right: parent.right; anchors.rightMargin: 14; y: 14; color: look.dim; font.pixelSize: 12
                text: c.news ? (c.first?.when ?? "") : c.f.title }
            // news: the newest headline. The others: a number, and who's next
            T { visible: c.news; x: 14; y: 44; width: parent.width - 28; height: 92; verticalAlignment: Text.AlignTop; wrapMode: Text.Wrap; maximumLineCount: 5; font.pixelSize: 15
                text: c.first?.title ?? c.f.note }
            T { visible: c.news; x: 14; y: 143; width: parent.width - 28; color: look.dim; font.pixelSize: 11; text: c.first?.sub ?? c.f.button }
            Row {
                visible: !c.news; x: 13; y: 44; spacing: 6
                T { id: n; text: c.f.big; font.family: Theme.big; font.pixelSize: Theme.bigPx(c.f.big.length > 3 ? 44 : 60); font.weight: Font.Medium; font.letterSpacing: -1; elide: Text.ElideNone }
                T { anchors.baseline: n.baseline; text: c.f.label; color: look.dim }
            }
            T { visible: !c.news; x: 14; y: 124; width: parent.width - 28; text: c.first?.title ?? (look.wid === "mail" && Feeds.hidden ? Feeds.hidden + " hidden" : c.f.note); font.pixelSize: 12 }
            T { visible: !c.news; x: 14; y: 141; width: parent.width - 28; text: c.first?.sub ?? ""; color: look.dim; font.pixelSize: 11; font.weight: Font.Medium }
            MouseArea { anchors.fill: parent; enabled: look.wid !== "birthdays"; cursorShape: Qt.PointingHandCursor; onClicked: c.news && c.first ? Feeds.open("news", c.first) : Feeds.open(look.wid) }
        }
    }
    Component {
        id: phone
        Item {
            Ring { x: 12; y: 12; size: 70; line: 7; value: Math.max(0, Phone.level) / 100; color: Phone.tone === Theme.red ? Theme.red : look.ink; Icon { anchors.centerIn: parent; name: Phone.icon; size: 30; color: look.ink } }
            Rectangle {
                visible: Phone.known && Phone.on; enabled: Phone.canRing; opacity: enabled ? 1 : 0.4
                anchors.right: parent.right; anchors.rightMargin: 14; y: 14; width: 38; height: 38; radius: 19; color: look.ink
                Icon { anchors.centerIn: parent; name: "notifications_active"; filled: true; size: 21; color: Theme.accentFg }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Phone.ring() }
            }
            T { x: 13; y: 86; text: Phone.levelText; font.family: Theme.big; font.pixelSize: Theme.bigPx(44); font.weight: Font.Medium; font.letterSpacing: -1 }
            T { x: 14; y: 141; width: parent.width - 28; text: Phone.seen; color: look.dim; font.pixelSize: 11 }
        }
    }
    Component { id: photo; PhotoView { radius: 28; ink: look.ink } }
    Component { id: shortcuts; Item { PickGrid { anchors.centerIn: parent; size: count > 4 ? 36 : 52; gap: count > 4 ? 14 : 18; columns: count > 4 ? 3 : 2; ink: look.ink } } }
    Component {
        id: smp
        Item {
            Icon { x: 13; y: 12; name: "dns"; filled: true; size: 24; color: look.ink }
            T { anchors.right: parent.right; anchors.rightMargin: 14; y: 14; text: Smp.stateText; color: look.dim; font.pixelSize: 12 }
            Row {
                x: 13; y: 44; spacing: 6; opacity: Smp.old ? 0.6 : 1
                T { id: n; text: Smp.count; font.family: Theme.big; font.pixelSize: Theme.bigPx(60); font.weight: Font.Medium; font.letterSpacing: -1; elide: Text.ElideNone }
                T { anchors.baseline: n.baseline; text: Smp.up ? "on" : ""; color: look.dim }
            }
            T { x: 14; y: 124; width: parent.width - 28; text: Smp.names(3) || Smp.title; font.pixelSize: 12 }
            T { x: 14; y: 141; width: parent.width - 28; color: look.dim; font.pixelSize: 11; font.weight: Font.Medium
                text: Smp.old ? (Smp.last.problem ? "Panel away, " : "") + Smp.at : Smp.last?.problem || Smp.lag || Smp.memory + ", " + Smp.costShort }
        }
    }
    Component {
        id: calls
        Item {
            Icon { x: 13; y: 12; name: "call"; filled: true; size: 24; color: look.ink }
            Icon { anchors.right: parent.right; anchors.rightMargin: 13; y: 13; name: Calls.connected ? "smartphone" : "mobile_off"; size: 20; color: Calls.connected ? look.ink : look.dim }
            Row {
                x: 13; y: 44; spacing: 6
                T { id: n; text: Calls.countText; font.family: Theme.big; font.pixelSize: Theme.bigPx(60); font.weight: Font.Medium; font.letterSpacing: -1; elide: Text.ElideNone }
                T { anchors.baseline: n.baseline; text: "missed"; color: look.dim }
            }
            T { x: 14; y: 124; width: parent.width - 28; font.pixelSize: 12
                text: Calls.missed[0]?.title ?? (Calls.people.map(p => p.name).join(", ") || "Calls") }
            T { x: 14; y: 141; width: parent.width - 28; color: look.dim; font.pixelSize: 11; font.weight: Font.Medium
                text: Calls.connected && Calls.missed[0]?.when ? Calls.missed[0].when.replace(/([mhd])$/, "$1 ago") : Calls.phoneText }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Calls.open() }
        }
    }
}
