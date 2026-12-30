import QtQuick
import Quickshell
import Quickshell.Hyprland
import "PieceRules.js" as Pieces

// Extra: what's on the island while it stands at the side of the screen, one under the other.
// The same pieces as lying down. What's too wide is turned, the clock is in two lines, and the workspaces go down instead of across.
Item {
    id: s
    property var win
    property date now
    readonly property int bar: win?.bar ?? 36
    readonly property var list: win ? (win.built ? win.pieces : Pieces.now(Prefs.all)) : []
    implicitHeight: col.implicitHeight + 28

    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; onClicked: e => s.win.clicked(e.button); onPressedChanged: s.win.pressed_(pressed && pressedButtons === Qt.LeftButton) }

    // something as wide as the island is thick, turned if it has to be
    component Stand: Item {
        id: st
        default property alias inside: box.data
        readonly property Item it: box.children[0] ?? null
        readonly property real w: it?.implicitWidth ?? 0
        readonly property real h: it?.implicitHeight ?? 0
        readonly property bool lies: w > s.bar - 2
        readonly property bool shows: it !== null && it.visible && w > 0
        width: s.bar; height: !shows ? 0 : lies ? w : h     // without a height the column leaves it out. Hiding it would hide what's in it too, and then it never comes back
        Item { id: box; anchors.centerIn: parent; width: st.w; height: st.h; rotation: !st.lies ? 0 : s.win?.east ? 90 : -90 }
    }
    component Words: Label { font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone }
    component Sign: Icon { size: 16; color: Theme.subtext; anchors.horizontalCenter: parent?.horizontalCenter }

    Column {
        id: col
        anchors.centerIn: parent; width: s.bar; spacing: 11
        Repeater {
            model: s.list
            Loader {
                id: slot
                required property string modelData
                width: s.bar
                sourceComponent: modelData === "clock" ? clock : modelData === "workspaces" ? spaces : modelData === "gap" ? space : piece
                Component { id: piece; Stand { BarPiece { modelData: slot.modelData; now: s.now; live: s.win.seen } } }
            }
        }
        // a timer or an app that's doing something
        Column {
            visible: Focus.on; width: parent.width; spacing: 3
            Ring { anchors.horizontalCenter: parent.horizontalCenter; size: 18; line: 2.5; value: Focus.on ? Focus.left / Focus.total : 0; color: Focus.paused ? Theme.subtext : Theme.accent }
            Words { width: parent.width; text: Math.ceil(Focus.left / 60); font.pixelSize: Theme.barPx(11) }
        }
        Repeater {
            model: Apps.shownActivities.slice(0, 2)
            Item {
                id: a
                required property var modelData
                readonly property bool ringed: modelData.progress >= 0
                width: s.bar; height: 22
                Ring { visible: a.ringed; anchors.centerIn: parent; size: 22; line: 2.5; value: a.modelData.progress; color: Apps.toneColor(a.modelData.tone) }
                Icon { anchors.centerIn: parent; name: a.modelData.icon; size: a.ringed ? 12 : 17; filled: true; color: Apps.toneColor(a.modelData.tone) }
            }
        }
        Column {
            width: parent.width; spacing: 9; visible: implicitHeight > 0
            Rectangle { visible: Sys.recording; anchors.horizontalCenter: parent.horizontalCenter; width: 12; height: 12; radius: 6; color: Theme.red; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Sys.toggleRecording() } }
            Rectangle { visible: (s.win?.camera.length ?? 0) > 0; anchors.horizontalCenter: parent.horizontalCenter; width: 9; height: 9; radius: 4.5; color: Theme.red }
            Rectangle { visible: (s.win?.watched.length ?? 0) > 0; anchors.horizontalCenter: parent.horizontalCenter; width: 9; height: 9; radius: 4.5; color: Theme.magenta }
            Sign { visible: Sys.micApps !== ""; name: Sys.micMuted ? "mic_off" : "mic"; filled: true; color: Sys.micMuted ? Theme.subtext : Theme.yellow }
            Sign { visible: Forum.unread > 0; name: "forum"; filled: true; color: Theme.accent; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Forum.openNew() } }
            Sign { visible: Shelf.files.length > 0; name: "inbox"; filled: true; color: Theme.accent }
            Sign { visible: Notifs.hush !== "" && !Lumen.dnd; name: "notifications_paused" }
            Repeater { model: Object.values(Extras.dots); Sign { id: dot; required property var modelData; name: modelData.icon; filled: true; color: Apps.toneColor(modelData.tone)
                       MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: !!dot.modelData.what; cursorShape: Qt.PointingHandCursor; onClicked: Extras.perform(dot.modelData.id, dot.modelData.what) } } }
            Sign { visible: Zen.on; name: "spa"; filled: true; color: "#5fb98a"; MouseArea { anchors { fill: parent; margins: -4 } cursorShape: Qt.PointingHandCursor; onClicked: Lumen.toggle("zen") } }
            Sign { visible: LowPower.on; name: "energy_savings_leaf"; color: Theme.green }
            Sign { visible: Game.on; name: "sports_esports" }
            Sign { visible: Lumen.dnd; name: "notifications_off" }
            Repeater {
                model: Hidden.wins.slice(-4)
                Image {
                    id: hid
                    required property var modelData
                    anchors.horizontalCenter: parent?.horizontalCenter; width: 18; height: 18; sourceSize: Qt.size(36, 36); source: Hidden.icon(Hidden.app(modelData)); opacity: hm.containsMouse ? 1 : 0.65
                    MouseArea { id: hm; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Hidden.show(hid.modelData.address) }
                }
            }
        }
    }

    Component {
        id: clock
        Column {
            readonly property var t: Theme.time(s.now, false, Prefs.seconds && !LowPower.on).split(/[: ]/)
            spacing: -3
            Repeater { model: parent.t; Words { required property string modelData; required property int index; width: s.bar; text: modelData; font.pixelSize: Theme.barPx(index < 2 ? 15 : 10); font.weight: Font.Bold; color: index < 1 ? Theme.text : index < 2 ? Theme.accent : Theme.subtext } }
        }
    }
    Component { id: space; Item { implicitHeight: 8 } }
    Component {
        id: spaces
        Column {
            id: sp
            readonly property var all: Hyprland.workspaces.values
            readonly property int here: Hyprland.focusedWorkspace?.id ?? 1
            spacing: 6
            Repeater {
                model: Math.max(5, ...sp.all.filter(w => w.id > 0).map(w => w.id))
                Rectangle {
                    id: pill
                    required property int index
                    readonly property int wsId: index + 1
                    readonly property var ws: sp.all.find(w => w.id === wsId)
                    readonly property bool on: wsId === sp.here
                    readonly property bool busy: ws !== undefined && (ws.toplevels?.values?.length ?? 1) > 0
                    readonly property bool numbers: Prefs.spaces === "numbers"
                    readonly property string app: Spaces.icons && busy ? Spaces.app(ws) : ""
                    anchors.horizontalCenter: parent?.horizontalCenter
                    width: app || numbers ? 20 : 10; height: app ? 24 : numbers ? 20 : on ? 26 : 10; radius: Theme.r(width / 2)
                    color: ws?.urgent ? Theme.red : app && !on ? "transparent" : app ? Theme.alpha(Theme.accent, 0.45) : on ? Theme.accent : numbers ? Theme.alpha(Theme.text, busy ? 0.2 : 0.07) : busy ? Theme.text : Theme.alpha(Theme.text, 0.25)
                    Image { visible: pill.app !== ""; anchors.centerIn: parent; width: 16; height: 16; sourceSize: Qt.size(32, 32); source: pill.app ? Hidden.icon(pill.app) : "" }
                    Words { visible: pill.numbers && !pill.app; anchors.centerIn: parent; text: pill.wsId; font.pixelSize: Theme.barPx(11); font.weight: Font.DemiBold; color: pill.on ? Theme.accentFg : pill.busy ? Theme.text : Theme.subtext }
                    Behavior on height { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                    Behavior on color { ColorAnimation { duration: Theme.ms(200) } }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + pill.wsId + " })") }
                }
            }
            WheelHandler { onWheel: e => Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + (e.angleDelta.y < 0 ? "e+1" : "e-1") + "\" })") }
        }
    }
}
