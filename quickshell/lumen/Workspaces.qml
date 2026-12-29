import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Widgets

// Pills: the focused workspace is a long accent pill, busy ones are bright dots.
Item {
    id: root
    readonly property var all: Hyprland.workspaces.values
    readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? 1
    readonly property int count: Math.max(5, ...all.filter(w => w.id > 0).map(w => w.id))

    implicitWidth: Spaces.pac ? pac.implicitWidth : row.implicitWidth
    implicitHeight: 28

    Loader { id: pac; active: Spaces.pac; anchors.centerIn: parent; sourceComponent: PacSpaces { all: root.all; now: root.focusedId; count: root.count } }

    Row {
        id: row
        visible: !Spaces.pac
        anchors.centerIn: parent
        spacing: 6
        Repeater {
            model: root.count
            Rectangle {
                id: pill
                required property int index
                readonly property int wsId: index + 1
                readonly property var ws: root.all.find(w => w.id === wsId)
                readonly property bool isFocused: wsId === root.focusedId
                readonly property bool busy: ws !== undefined && (ws.toplevels?.values?.length ?? 1) > 0
                readonly property bool urgent: ws?.urgent ?? false
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool numbers: Prefs.spaces === "numbers"
                readonly property string app: Spaces.icons && busy ? Spaces.app(ws) : ""
                readonly property string name: isFocused || Spaces.names.length && Extras.opt("spacenames", "all") ? Spaces.name(wsId) : ""
                width: name ? word.implicitWidth + 18 + (app ? 20 : 0) : app ? 24 : numbers ? 20 : isFocused ? 26 : 10
                height: name || app ? 20 : numbers ? 20 : 10
                radius: Theme.r(height / 2)
                color: urgent ? Theme.red : app && !isFocused ? "transparent" : app ? Theme.alpha(Theme.accent, 0.45) : isFocused ? Theme.accent : numbers || name ? Theme.alpha(Theme.text, busy ? 0.2 : 0.07) : busy ? Theme.text : Theme.alpha(Theme.text, 0.25)
                IconImage { visible: pill.app !== ""; implicitSize: 16; anchors.verticalCenter: parent.verticalCenter; x: pill.name ? 6 : (pill.width - 16) / 2; source: pill.app ? Hidden.icon(pill.app) : ""; asynchronous: true }
                Label { id: word; visible: pill.name !== ""; anchors.verticalCenter: parent.verticalCenter; x: pill.app ? 26 : 9; text: pill.name; font.family: Theme.bar; font.pixelSize: Theme.barPx(11); font.weight: Font.DemiBold
                        color: pill.isFocused && !pill.app || pill.urgent ? Theme.accentFg : Theme.text }
                Label { visible: pill.numbers && !pill.name && !pill.app; anchors.centerIn: parent; text: pill.wsId; font.family: Theme.bar; font.pixelSize: Theme.barPx(11); font.weight: Font.DemiBold
                        color: pill.isFocused || pill.urgent ? Theme.accentFg : pill.busy ? Theme.text : Theme.subtext }
                Behavior on width { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                Behavior on color { ColorAnimation { duration: Theme.ms(200) } }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + pill.wsId + " })")
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent; z: -1
        onWheel: e => Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + (e.angleDelta.y < 0 ? "e+1" : "e-1") + "\" })")
    }
}
