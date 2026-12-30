import QtQuick
import QtQuick.Layouts

// One app's notifications in the control centre: a stack (newest on top, older
// ones peeking out) that opens into a list when tapped.
ColumnLayout {
    id: g
    property string app: ""
    property var items: []          // newest first
    property bool expanded: false
    signal toggled()
    spacing: 6
    // extra: the pile lies a bit crooked, and falls when everything is cleared
    readonly property bool cards: Extras.on("cardfall")
    readonly property bool falling: cards && Notifs.falling
    transform: [Translate { id: down }, Rotation { id: tilt; origin.x: g.width / 2; origin.y: 40 }]
    ParallelAnimation {
        running: g.falling
        NumberAnimation { target: down; property: "y"; from: 0; to: 420; duration: 600; easing.type: Easing.InQuad }
        NumberAnimation { target: tilt; property: "angle"; from: 0; to: (g.app.length % 2 ? 1 : -1) * (9 + g.app.length % 7 * 3); duration: 600; easing.type: Easing.InQuad }
    }

    readonly property bool stacked: items.length > 1 && !expanded
    readonly property int peeks: Math.max(0, Math.min(items.length - 1, 2))
    readonly property color cardColor: Qt.tint(Theme.bg, Theme.alpha(Theme.text, 0.07))

    // header when open: app name, collapse, clear this app
    RowLayout {
        visible: g.expanded && g.items.length > 1
        Layout.fillWidth: true
        Label { text: g.app; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; color: Theme.subtext; Layout.fillWidth: true }
        Label {
            text: "Show less"; font.pixelSize: Theme.px(11); color: Theme.accent
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: g.toggled() }
        }
        Item { implicitWidth: 6 }
        Label {
            text: "Clear"; font.pixelSize: Theme.px(11); color: Theme.subtext
            MouseArea {
                anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                onClicked: { for (const n of g.items.slice()) n.dismiss() }
            }
        }
    }

    // stacked: the newest card with the rest peeking out below
    Item {
        visible: g.stacked
        Layout.fillWidth: true
        implicitHeight: top.implicitHeight + g.peeks * 8 + (g.peeks > 0 ? 4 : 0)
        Rectangle {
            visible: g.peeks >= 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: top.height - 12 + 16
            rotation: g.cards ? 1.6 : 0; width: top.width - 56; height: 14; radius: Theme.r(7)
            color: Qt.tint(Theme.bg, Theme.alpha(Theme.text, 0.04))
        }
        Rectangle {
            visible: g.peeks >= 1
            anchors.horizontalCenter: parent.horizontalCenter
            y: top.height - 12 + 8
            rotation: g.cards ? -1.1 : 0; width: top.width - 28; height: 14; radius: Theme.r(7)
            color: Qt.tint(Theme.bg, Theme.alpha(Theme.text, 0.06))
        }
        NotifCard {
            id: top
            width: parent.width
            n: g.items[0] ?? null
            color: g.cardColor
        }
        Rectangle {
            anchors { right: top.right; bottom: top.bottom; rightMargin: 10; bottomMargin: 8 }
            width: more.implicitWidth + 12; height: 18; radius: Theme.r(9)
            color: Theme.alpha(Theme.accent, 0.18)
            Label { id: more; anchors.centerIn: parent; text: "+" + (g.items.length - 1); font.pixelSize: Theme.px(10); font.weight: Font.DemiBold; color: Theme.accent }
        }
        // tapping the stack (not its close button or actions) opens it
        TapHandler { onTapped: g.toggled() }
    }

    // open (or a single notification): every card
    Repeater {
        model: g.stacked ? [] : g.items
        NotifCard {
            required property var modelData
            Layout.fillWidth: true
            n: modelData
            color: g.cardColor
        }
    }
}
