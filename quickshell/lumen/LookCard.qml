import QtQuick
import QtQuick.Layouts

// The card look of the newer widgets: news, mail, birthdays, phone, photo, shortcuts, the server and calls.
Item {
    id: look
    property string wid
    implicitWidth: 288; implicitHeight: loader.item?.implicitHeight ?? 0
    Loader {
        id: loader
        width: parent.width
        sourceComponent: ({ news: feed, mail: feed, birthdays: feed, phone: phone, photo: photo, shortcuts: shortcuts, smp: smp, calls: calls })[look.wid] ?? null
    }
    Component {
        id: feed
        ColumnLayout {
            id: c
            readonly property var f: Feeds.of(look.wid)
            spacing: 9
            RowLayout {
                WidgetTitle { icon: c.f.icon; text: c.f.title; Layout.fillWidth: true }
                Label { text: c.f.count; color: Theme.subtext; font.pixelSize: 11 }
                TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid) }
            }
            Repeater {
                model: c.f.rows.slice(0, look.wid === "birthdays" ? 4 : 5)
                RowLayout {
                    id: r
                    required property var modelData
                    spacing: 8
                    ColumnLayout {
                        spacing: 1
                        Layout.fillWidth: true
                        Label { text: r.modelData.title; font.weight: Font.Medium; Layout.fillWidth: true }
                        Label { visible: text !== ""; text: r.modelData.sub; color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
                    }
                    Label { text: r.modelData.when; color: Theme.subtext; font.pixelSize: 11; Layout.alignment: Qt.AlignTop; Layout.topMargin: 2 }
                    TapHandler { enabled: look.wid !== "birthdays"; onTapped: Feeds.open(look.wid, r.modelData) }
                    HoverHandler { enabled: look.wid !== "birthdays"; cursorShape: Qt.PointingHandCursor }
                }
            }
            Label { visible: text !== ""; text: c.f.note; color: Theme.subtext; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
            PillButton { visible: c.f.button !== ""; text: c.f.button; icon: "add"; onClicked: Feeds.open(look.wid) }
        }
    }
    Component {
        id: phone
        RowLayout {
            spacing: 14
            Ring { size: 56; line: 5; value: Math.max(0, Phone.level) / 100; color: Phone.tone; Icon { anchors.centerIn: parent; name: Phone.icon; size: 24 } }
            ColumnLayout {
                spacing: 1
                Layout.fillWidth: true
                Label { text: Phone.known ? Phone.name : "Phone"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { visible: Phone.level >= 0; text: Phone.levelText; font.pixelSize: 18; font.weight: Font.Bold }
                Label { text: Phone.seen; color: Theme.subtext; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
            }
            PillButton { visible: Phone.known && Phone.on; enabled: Phone.canRing; text: "Ring"; icon: "notifications_active"; onClicked: Phone.ring() }
        }
    }
    Component { id: photo; PhotoView { implicitHeight: 190; radius: 14 } }
    Component {
        id: shortcuts
        ColumnLayout {
            spacing: 12
            WidgetTitle { icon: "apps"; text: "Shortcuts" }
            PickGrid { Layout.alignment: Qt.AlignHCenter; size: 40; gap: 36; rows: 14; names: true }
        }
    }
    Component {
        id: smp
        ColumnLayout {
            spacing: 9
            RowLayout {
                WidgetTitle { icon: "dns"; text: Smp.title; Layout.fillWidth: true }
                Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: Smp.tone }
                Label { text: Smp.stateText; color: Theme.subtext; font.pixelSize: 11 }
            }
            RowLayout {
                visible: Smp.up
                opacity: Smp.old ? 0.6 : 1
                Label { text: Smp.onText; font.pixelSize: 18; font.weight: Font.Bold; Layout.fillWidth: true }
                Label { text: Smp.botText; color: Theme.subtext; font.pixelSize: 11 }
            }
            Label { visible: text !== ""; opacity: Smp.old ? 0.6 : 1; text: Smp.names(8); wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
            GridLayout {
                columns: 2; columnSpacing: 12; rowSpacing: 3
                Label { text: "Memory"; color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
                Label { text: Smp.memory; font.pixelSize: 11; font.weight: Font.Medium; Layout.alignment: Qt.AlignRight }
                Label { text: "Cost this month"; color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
                Label { text: Smp.costText; font.pixelSize: 11; font.weight: Font.Medium; Layout.alignment: Qt.AlignRight }
            }
            Label { visible: text !== ""; text: Smp.lag; color: Theme.yellow; font.pixelSize: 11 }
            Label { visible: text !== ""; text: Smp.note; color: Theme.subtext; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
        }
    }
    Component {
        id: calls
        ColumnLayout {
            spacing: 9
            RowLayout {
                WidgetTitle { icon: "call"; text: "Calls"; Layout.fillWidth: true }
                Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: Calls.tone }
                Label { text: Calls.phoneText; color: Theme.subtext; font.pixelSize: 11 }
                TapHandler { onTapped: Calls.open() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            GridLayout {
                visible: Calls.people.length > 0
                columns: 3; columnSpacing: 6; rowSpacing: 10
                Repeater {
                    model: Calls.people
                    ColumnLayout {
                        id: p
                        required property var modelData
                        spacing: 3
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        Rectangle { Layout.alignment: Qt.AlignHCenter; implicitWidth: 40; implicitHeight: 40; radius: 20; color: Theme.alpha(Theme.accent, 0.22)
                                    Label { anchors.centerIn: parent; text: Calls.initials(p.modelData.name); font.weight: Font.Bold; color: Theme.accent } }
                        Label { text: p.modelData.name; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                        Label { visible: text !== ""; text: p.modelData.number; color: Theme.subtext; font.pixelSize: 9; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                        TapHandler { onTapped: Calls.open() }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
            Label { visible: text !== ""; text: Calls.missedText; color: Theme.subtext; font.pixelSize: 11 }
            Repeater {
                model: Calls.missed.slice(0, 4)
                RowLayout {
                    id: r
                    required property var modelData
                    spacing: 8
                    Icon { name: "call_missed"; size: 17; color: Theme.red }
                    ColumnLayout {
                        spacing: 1
                        Layout.fillWidth: true
                        Label { text: r.modelData.title; font.weight: Font.Medium; Layout.fillWidth: true }
                        Label { visible: text !== ""; text: r.modelData.number; color: Theme.subtext; font.pixelSize: 11 }
                    }
                    Label { text: [r.modelData.times, r.modelData.when].filter(x => x).join(", "); color: Theme.subtext; font.pixelSize: 11 }
                    TapHandler { onTapped: Calls.open() }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
            }
        }
    }
}
