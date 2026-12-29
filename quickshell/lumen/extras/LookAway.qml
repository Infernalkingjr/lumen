import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

// Every twenty minutes in front of the screen: look at something far away for twenty seconds. Not over a game, a film or a call.
Scope {
    id: root
    readonly property int every: Extras.opt("lookaway", "every") * 60
    property int used: 0             // seconds since the last look away
    property int left: 0             // of this one
    IdleMonitor { id: away; timeout: 120; respectInhibitors: false }
    readonly property bool busy: Game.on || Sys.micUsers.length > 0 || (Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false)
    // two minutes without touching anything is a break already
    Connections { target: away; function onIsIdleChanged() { if (away.isIdle) { root.used = 0; root.left = 0 } } }
    Timer {
        interval: 1000; repeat: true; running: !away.isIdle && !Sys.locked
        onTriggered: {
            if (root.left > 0) { if (--root.left === 0) root.used = 0; return }
            if (++root.used >= root.every && !root.busy) root.left = 20;
        }
    }
    LazyLoader {
        active: root.left > 0 && !Sys.locked
        PanelWindow {
            screen: Lumen.focusedScreen()
            anchors.bottom: Prefs.place !== "bottom"; anchors.top: Prefs.place === "bottom"
            margins { bottom: 48; top: 48 }
            implicitWidth: card.implicitWidth; implicitHeight: 76; color: "transparent"; exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-lookaway"
            Rectangle {
                id: card
                anchors.fill: parent; implicitWidth: row.implicitWidth + 40; radius: Theme.r(38); color: Theme.ground; border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
                opacity: 0; Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
                RowLayout {
                    id: row
                    anchors.centerIn: parent; spacing: 16
                    Item { implicitWidth: 46; implicitHeight: 46; Ring { anchors.fill: parent; size: 46; line: 4; value: root.left / 20 } Label { anchors.centerIn: parent; text: root.left; font.weight: Font.Bold; font.features: { "tnum": 1 } } }
                    ColumnLayout { spacing: 1; Label { text: "Look out of the window"; font.pixelSize: Theme.px(15); font.weight: Font.DemiBold } Label { text: "Something far away, for twenty seconds"; color: Theme.subtext; font.pixelSize: Theme.px(12) } }
                    PillButton { text: "Skip"; onClicked: { root.left = 0; root.used = 0 } }
                }
            }
        }
    }
}
