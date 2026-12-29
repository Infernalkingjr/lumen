import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Parts of the screen that stay on top. They're files in the runtime folder, gone with the pin.
Scope {
    id: root
    property var pins: []            // { id, file, screen, x, y, w, h }
    property int count: 0
    Connections { target: Extras; function onAct(id, what) { if (id !== "pinshot") return; if (what === "clear") root.clear(); else if (!grab.running) grab.running = true } }
    Component.onDestruction: clear()
    function clear() { for (const p of pins) drop(p) }
    function drop(p) { pins = pins.filter(q => q.id !== p.id); Quickshell.execDetached(["rm", "-f", "--", p.file]) }
    Process {
        id: grab
        command: [Sys.helper, "pin-area"]
        stdout: StdioCollector { id: said }
        onExited: code => {
            const m = /^(-?\d+),(-?\d+) (\d+)x(\d+) (\/.*)$/.exec(said.text.trim()); if (code !== 0 || !m) return;
            const s = Quickshell.screens.find(s => +m[1] >= s.x && +m[1] < s.x + s.width && +m[2] >= s.y && +m[2] < s.y + s.height) ?? Lumen.focusedScreen();
            root.pins = [...root.pins, { id: ++root.count, file: m[5], screen: s.name, x: +m[1] - s.x, y: +m[2] - s.y, w: +m[3], h: +m[4] }].slice(-12);
        }
    }
    Variants {
        model: Quickshell.screens.filter(s => root.pins.some(p => p.screen === s.name))
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-pins"
            // only the pins can be touched, the rest is as if this wasn't here
            property var there: []           // the pins on this screen
            property bool dragging: false
            mask: dragging ? null : some
            Region { id: some; regions: spots.instances }
            Variants { id: spots; model: win.there; Region { required property var modelData; item: modelData } }
            Repeater {
                id: all
                function touch() { const l = []; for (let i = 0; i < count; i++) if (itemAt(i)) l.push(itemAt(i)); win.there = l }
                onItemAdded: touch()
                onItemRemoved: Qt.callLater(touch)
                model: ScriptModel { values: root.pins.filter(p => p.screen === win.modelData.name).map(p => p.id) }
                Item {
                    id: pin
                    required property int modelData
                    readonly property var p: root.pins.find(p => p.id === modelData) ?? null
                    property real zoom: 1
                    property var was: null
                    Component.onCompleted: { was = p; x = p.x; y = p.y }
                    width: Math.round((was?.w ?? 1) * zoom); height: Math.round((was?.h ?? 1) * zoom)
                    Rectangle { anchors { fill: parent; margins: -2 } color: "transparent"; radius: Theme.r(6); border.width: 2; border.color: hov.hovered ? Theme.accent : Theme.alpha(Theme.text, 0.35) }
                    Image { anchors.fill: parent; source: pin.was ? "file://" + pin.was.file : ""; smooth: true; mipmap: true }
                    HoverHandler { id: hov }
                    MouseArea {
                        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onPressedChanged: win.dragging = pressed; Component.onDestruction: if (pressed) win.dragging = false; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag { target: pin; minimumX: 40 - pin.width; maximumX: win.width - 40; minimumY: 40 - pin.height; maximumY: win.height - 40; threshold: 2 }
                        onClicked: e => { if (e.button === Qt.RightButton && pin.p) root.drop(pin.p) }
                        onDoubleClicked: { Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1"', "sh", pin.was.file]); Action.show("content_copy", "Copied") }
                        // it grows from where the pointer is
                        onWheel: e => {
                            const to = Math.max(Math.min(1, 60 / Math.min(pin.was.w, pin.was.h)), Math.min(4, pin.zoom * (e.angleDelta.y > 0 ? 1.1 : 1 / 1.1))), k = to / pin.zoom;
                            pin.x += e.x * (1 - k); pin.y += e.y * (1 - k); pin.zoom = to;
                        }
                    }
                    Rectangle {
                        visible: hov.hovered; anchors { right: parent.right; top: parent.top; margins: 6 } width: 24; height: 24; radius: Theme.r(12); color: Theme.ground
                        Icon { anchors.centerIn: parent; name: "close"; size: 15 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (pin.p) root.drop(pin.p) }
                    }
                }
            }
        }
    }
}
