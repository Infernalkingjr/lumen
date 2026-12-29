import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../ActionRules.js" as Rules

// Eight things in a circle around the mouse. Hold the key, move and let go, or tap it and click.
Scope {
    id: root
    property bool open: false
    property point at: Qt.point(0, 0)
    property double since: 0
    property int on: -1              // the slice the mouse is in
    readonly property var slots: [1, 2, 3, 4, 5, 6, 7, 8].map(n => Extras.opt("wheel", "s" + n))
    function show() { if (open) { open = false; return } on = -1; since = Date.now(); pos.running = true }
    CursorAt { id: pos; onRead: (x, y) => { const m = Hyprland.focusedMonitor; root.at = Qt.point(x - (m?.x ?? 0), y - (m?.y ?? 0)); root.open = true } }
    function pick(i) { open = false; if (i >= 0 && slots[i]) later.what = slots[i], later.restart() }
    Timer { id: later; property string what; interval: 120; onTriggered: Action.act(what) }     // the keyboard is back with the window by then
    function info(v) {
        const p = Rules.part(v), a = Rules.LIST.find(x => x.id === p.id);
        return { icon: a?.icon ?? "", name: p.id === "app" ? Action.app(p.arg)?.name ?? "No app" : p.id === "scene" || p.id === "run" ? p.arg || a.name : a?.name ?? "", image: p.id === "app" && Action.app(p.arg) ? Picks.icon(Action.app(p.arg)) : "" };
    }
    HotKey { extra: "wheel"; name: "Round menu"; onDown: root.show(); onUp: if (root.open && Date.now() - root.since > 300) root.pick(root.on) }
    Connections { target: Action; function onAsked(what) { if (what === "wheel") root.show() } }
    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-wheel"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            readonly property real r: 118
            // whole on the screen, also near an edge
            readonly property point mid: Qt.point(Math.max(180, Math.min(width - 180, root.at.x)), Math.max(180, Math.min(height - 180, root.at.y)))
            MouseArea {
                anchors.fill: parent; hoverEnabled: true; focus: true
                Keys.onEscapePressed: root.open = false
                onPositionChanged: e => { const x = e.x - win.mid.x, y = e.y - win.mid.y; root.on = Math.hypot(x, y) < 42 ? -1 : (Math.round((Math.atan2(y, x) + Math.PI / 2) / (Math.PI / 4)) + 8) % 8 }
                onClicked: root.pick(root.on)
            }
            Item {
                x: win.mid.x; y: win.mid.y
                scale: 0.8; opacity: 0
                Component.onCompleted: { scale = 1; opacity = 1 }
                Behavior on scale { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutBack } }
                Behavior on opacity { NumberAnimation { duration: Theme.ms(110) } }
                Rectangle { anchors.centerIn: parent; width: 2 * win.r + 84; height: width; radius: width / 2; color: Theme.alpha(Theme.ground, 0.9); border.width: 1; border.color: Theme.alpha(Theme.text, 0.12) }
                Rectangle {
                    anchors.centerIn: parent; width: 112; height: 112; radius: 56; color: Theme.alpha(Theme.text, 0.05)
                    Label { anchors.centerIn: parent; width: 98; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; text: root.on >= 0 ? root.info(root.slots[root.on]).name || "Empty" : ""; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold }
                }
                Repeater {
                    model: 8
                    Rectangle {
                        id: slot
                        required property int index
                        readonly property bool lit: root.on === index
                        readonly property var what: root.info(root.slots[index])
                        readonly property real a: index * Math.PI / 4 - Math.PI / 2
                        width: 58; height: 58; radius: 29; x: Math.cos(a) * win.r - 29; y: Math.sin(a) * win.r - 29
                        color: lit ? Theme.accent : Theme.alpha(Theme.text, what.icon ? 0.1 : 0.04); scale: lit ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.ms(110) } }
                        Icon { visible: slot.what.image === ""; anchors.centerIn: parent; name: slot.what.icon; size: 24; color: slot.lit ? Theme.accentFg : Theme.text }
                        Image { visible: slot.what.image !== ""; anchors.centerIn: parent; width: 32; height: 32; sourceSize: Qt.size(64, 64); source: slot.what.image }
                    }
                }
            }
        }
    }
}
