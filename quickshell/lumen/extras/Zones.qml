import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

// Your own snap zones: drawn here, over the whole screen, and used in Drags.qml. In ~/.config/lumen/zones.json
Scope {
    id: root
    Component.onCompleted: Drags.use("zones", true)
    Component.onDestruction: Drags.use("zones", false)
    Connections { target: Extras; function onAct(id, what) { if (id === "zones" && what === "draw") Extras.open("zones") } }
    LazyLoader {
        active: Extras.windows.includes("zones")
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: Theme.alpha(Theme.bg, 0.72)
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-zones"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            property var list: Drags.zones
            readonly property var res: Hyprland.monitorFor(screen)?.lastIpcObject?.reserved ?? [0, 0, 0, 0]
            property var held: null      // the one that's being drawn, in steps
            readonly property int steps: 24
            function done() { Drags.setZones(list); Extras.shut("zones") }
            Component.onCompleted: Hyprland.refreshMonitors()
            Item {
                id: area
                focus: true
                x: win.res[0] + 12; y: win.res[1] + 12; width: win.width - win.res[0] - win.res[2] - 24; height: win.height - win.res[1] - win.res[3] - 24
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: Extras.shut("zones")
                Keys.onReturnPressed: win.done()
                readonly property real sx: width / win.steps
                readonly property real sy: height / win.steps
                // the grid it holds on to
                Repeater { model: win.steps + 1; Rectangle { required property int index; x: index * area.sx; width: 1; height: area.height; color: Theme.alpha(Theme.text, index % 6 ? 0.035 : 0.11) } }
                Repeater { model: win.steps + 1; Rectangle { required property int index; y: index * area.sy; height: 1; width: area.width; color: Theme.alpha(Theme.text, index % 6 ? 0.035 : 0.11) } }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.CrossCursor
                    property point from
                    function at(e) { return Qt.point(Math.max(0, Math.min(win.steps, Math.round(e.x / area.sx))), Math.max(0, Math.min(win.steps, Math.round(e.y / area.sy)))) }
                    onPressed: e => { from = at(e); win.held = [from.x, from.y, 0, 0] }
                    onPositionChanged: e => { const p = at(e); win.held = [Math.min(p.x, from.x), Math.min(p.y, from.y), Math.abs(p.x - from.x), Math.abs(p.y - from.y)] }
                    onReleased: { const h = win.held; win.held = null; if (h && h[2] >= 3 && h[3] >= 3 && win.list.length < 16) win.list = [...win.list, h.map(n => n / win.steps)] }
                }
                component Zone: Rectangle {
                    property var part: [0, 0, 0, 0]
                    x: part[0] * area.width + 4; y: part[1] * area.height + 4; width: part[2] * area.width - 8; height: part[3] * area.height - 8
                    radius: Theme.r(18); color: Theme.alpha(Theme.accent, 0.2); border.width: 2; border.color: Theme.accent
                }
                Repeater {
                    model: win.list
                    Zone {
                        required property var modelData
                        required property int index
                        part: modelData
                        IconButton { anchors { top: parent.top; right: parent.right; margins: 8 } icon: "close"; onClicked: win.list = win.list.filter((z, i) => i !== parent.index) }
                    }
                }
                Zone { visible: width > 0 && height > 0; part: (win.held ?? [0, 0, 0, 0]).map(n => n / win.steps) }
            }
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
                width: row.implicitWidth + 36; height: 60; radius: Theme.r(22); color: Theme.ground
                MouseArea { anchors.fill: parent }
                Row {
                    id: row
                    anchors.centerIn: parent; spacing: 10
                    Label { anchors.verticalCenter: parent.verticalCenter; text: "Drag to draw a zone"; rightPadding: 10 }
                    PillButton { text: "Clear"; visible: win.list.length > 0; onClicked: win.list = [] }
                    PillButton { text: "Cancel"; onClicked: Extras.shut("zones") }
                    PillButton { text: "Save"; primary: true; onClicked: win.done() }
                }
            }
        }
    }
}
