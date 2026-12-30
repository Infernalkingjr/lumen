import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "pets.js" as Pets

// A pet that lives behind your windows. Now and then its head comes up over the edge of one, looks around and goes again. It's gone when the mouse comes near.
// Its own little window is under the others and only as big as the head, and there is none while it's away.
Scope {
    id: root
    readonly property bool often: Extras.opt("peeker", "often")
    readonly property bool can: !LowPower.on && !Sys.locked && !idle.isIdle
    readonly property int u: 3
    readonly property int rows: 9
    property var spot: null          // { screen, x, y }
    property bool up: false
    property bool turned: false
    IdleMonitor { id: idle; timeout: 120 }
    Timer { id: next; running: root.can && !root.spot; interval: root.often ? 15000 : 90000; onTriggered: root.come() }
    Timer { id: stay; onTriggered: root.duck() }
    onCanChanged: if (!can) duck()
    function duck() { if (up) { up = false; stay.stop(); gone.restart() } }
    Timer { id: gone; interval: 260; onTriggered: { root.spot = null; next.interval = Math.round((root.often ? 15000 : 90000) * (0.5 + Math.random())) } }
    // where the windows are now isn't known by itself: ask, and look a moment later
    function come() { if (spot) return; Hyprland.refreshToplevels(); look.restart() }
    Timer { id: look; interval: 250; onTriggered: { root.find(); if (!root.spot) next.restart() } }
    function find() {
        const s = Lumen.focusedScreen(), mon = Hyprland.monitorFor(s), ws = mon?.activeWorkspace; if (!s || !ws || ws.hasFullscreen) return;
        const wins = Hyprland.toplevels.values.filter(t => t.workspace === ws && t.lastIpcObject?.at).map(t => ({ x: t.lastIpcObject.at[0] - mon.x, y: t.lastIpcObject.at[1] - mon.y, w: t.lastIpcObject.size[0], h: t.lastIpcObject.size[1] })), wide = 22 * u, high = rows * u, mid = s.width / 2;
        const free = [];
        for (const w of wins) for (let i = 0; i < 6; i++) {
            const x = Math.round(w.x + 30 + Math.random() * (w.w - 60 - wide)), y = w.y - high;
            if (w.w < 220 || y < 4 || x < 4 || x + wide > s.width - 4 || y < 60 && Math.abs(x + wide / 2 - mid) < 330) continue;      // not behind the island
            if (!wins.some(o => o !== w && x < o.x + o.w && x + wide > o.x && y < o.y + o.h && y + high > o.y)) free.push({ screen: s, x: x, y: y });
        }
        if (!free.length) return;
        turned = Math.random() < 0.5; spot = free[Math.floor(Math.random() * free.length)]; show.restart();
    }
    Timer { id: show; interval: 60; onTriggered: { root.up = true; stay.interval = 4000 + Math.random() * 5000; stay.restart() } }
    // the window it's behind may be about to move
    Connections { target: Hyprland; enabled: root.spot !== null; function onRawEvent(e) { if (["workspace", "workspacev2", "openwindow", "closewindow", "movewindow", "fullscreen", "changefloatingmode", "focusedmon", "activespecial"].includes(e.name)) root.duck() } }
    Connections { target: Extras; function onAct(id, what) { if (id === "peeker") root.come() } }
    LazyLoader {
        active: root.spot !== null
        PanelWindow {
            screen: root.spot?.screen ?? null
            anchors { top: true; left: true }
            margins { top: root.spot?.y ?? 0; left: root.spot?.x ?? 0 }
            implicitWidth: 22 * root.u; implicitHeight: root.rows * root.u
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "lumen-peeker"
            MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.duck() }
            Item {
                anchors.fill: parent; clip: true
                Canvas {
                    id: cv
                    width: parent.width; height: parent.height
                    y: root.up ? 0 : height
                    Behavior on y { NumberAnimation { duration: Theme.ms(root.up ? 420 : 160); easing.type: root.up ? Easing.OutBack : Easing.InQuad } }
                    transform: Scale { origin.x: cv.width / 2; xScale: root.turned ? -1 : 1 }
                    property bool blink: false
                    onBlinkChanged: requestPaint()
                    readonly property var pet: Pets.PETS[Extras.opt("peeker", "who")]
                    onPaint: {
                        const c = getContext("2d"), u = root.u, ink = pet.ink; c.reset();
                        pet.sit.slice(0, root.rows).forEach((r, y) => { for (let x = 0; x < r.length; x++) { const k = r[x]; if (ink[k]) { c.fillStyle = blink && k === "e" ? ink.k : ink[k]; c.fillRect(x * u, y * u + (blink && k === "e" ? u / 2 : 0), u, blink && k === "e" ? u / 2 : u) } } });
                    }
                }
            }
            Timer { running: root.up; repeat: true; interval: cv.blink ? 140 : 1700; onTriggered: { cv.blink = !cv.blink; if (!cv.blink && Math.random() < 0.3) root.turned = !root.turned } }
        }
    }
}
