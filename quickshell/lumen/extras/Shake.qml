import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

// Shake the mouse and a ring shows where it is. Hyprland looks at the pointer itself, 20 times a second, and only says when it was shaken.
Scope {
    id: root
    readonly property string stop: "if _lumen_shake then _lumen_shake:set_enabled(false) _lumen_shake = nil end "
    // back and forth: three turns within 0.7 seconds, each at least 120 wide
    readonly property string start: stop + `local lx, dir, from, turns, quiet = nil, 0, 0, {}, 0
        _lumen_shake = hl.timer(function() local p = hl.get_cursor_pos() if not p then return end quiet = math.max(0, quiet - 1)
            if lx and math.abs(p.x - lx) > 4 then local d = p.x > lx and 1 or -1
                if d ~= dir then if dir ~= 0 and math.abs(lx - from) > 120 then table.insert(turns, 0) end dir = d from = lx end end
            for i = #turns, 1, -1 do turns[i] = turns[i] + 1 if turns[i] > 14 then table.remove(turns, i) end end
            lx = p.x if #turns >= 3 and quiet == 0 then turns = {} quiet = 25 hl.dispatch(hl.dsp.event("lumen:shake")) end end, { timeout = 50, type = "repeat" })`
    Component.onCompleted: Binds.run(start)
    Component.onDestruction: Binds.run(stop)
    Connections { target: Binds; function onReloaded() { Binds.run(root.start) } function onTold(what) { if (what === "shake") ring.active = true } }
    LazyLoader {
        id: ring
        active: false
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"; mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-ring"
            property point at: Qt.point(-999, -999)
            property bool known: false
            property int left: 26
            Timer { interval: 60; running: true; repeat: true; onTriggered: { if (--win.left < 0) ring.active = false; else if (!pos.running) pos.running = true } }
            CursorAt { id: pos; onRead: (x, y) => { const m = Hyprland.focusedMonitor; win.at = Qt.point(x - (m?.x ?? 0), y - (m?.y ?? 0)); win.known = true } }
            Rectangle {
                visible: win.known
                x: win.at.x - width / 2; y: win.at.y - height / 2; width: 130; height: 130; radius: 65
                color: Theme.alpha(Theme.accent, 0.18); border.width: 6; border.color: Theme.accent
                opacity: Math.min(1, win.left / 6)
                Behavior on x { NumberAnimation { duration: Theme.ms(60) } } Behavior on y { NumberAnimation { duration: Theme.ms(60) } }
                NumberAnimation on scale { from: 2.2; to: 1; duration: Theme.ms(260); easing.type: Easing.OutCubic }
            }
        }
    }
}
