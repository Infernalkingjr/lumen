import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

// A keyboard to click on or touch. It types where you're writing, and what you type isn't kept anywhere
Scope {
    id: root
    property bool open: false
    property bool shift: false
    property bool lock: false
    property bool signs: false
    property var mods: []            // ctrl, alt, logo: for the next key
    readonly property var rows: signs ? [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], ["@", "#", "$", "%", "&", "*", "-", "+", "(", ")"], ["!", "\"", "'", ":", ";", "/", "?", "_", "="], ["<", ">", "[", "]", "{", "}", "\\", "|", "~"]]
                                      : [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"], ["a", "s", "d", "f", "g", "h", "j", "k", "l"], ["z", "x", "c", "v", "b", "n", "m", ",", "."]]
    Connections { target: Extras; function onAct(id, what) { if (id === "screenkeys") root.open = !root.open } }
    HotKey { extra: "screenkeys"; name: "On-screen keyboard"; onDown: root.open = !root.open }
    // one after another, so letters keep their order. Through its input: a program's arguments can be read by others
    property var queue: []
    function put(text, key) { queue = [...queue, { text: text, key: key, mods: mods }]; mods = []; if (shift && !lock) shift = false; next() }
    function next() {
        if (typer.running || !queue.length) return; const q = queue[0]; queue = queue.slice(1);
        const m = [].concat(...q.mods.map(x => ["-M", x])), u = [].concat(...q.mods.map(x => ["-m", x]));
        typer.give = q.key || q.mods.length ? "" : q.text; typer.command = q.key ? ["wtype", ...m, "-k", q.key, ...u] : q.mods.length ? ["wtype", ...m, "-k", q.text === " " ? "space" : q.text, ...u] : ["wtype", "-"]; typer.running = true;
    }
    Process { id: typer; property string give; stdinEnabled: true; onStarted: { if (give) write(give); stdinEnabled = false } onExited: { give = ""; stdinEnabled = true; Qt.callLater(root.next) } }
    LazyLoader {
        active: root.open
        PanelWindow {
            id: w
            screen: Lumen.focusedScreen()
            anchors { bottom: true }
            margins.bottom: 14
            readonly property real k: Math.min(1, (screen.width - 60) / 900) * ({ small: 0.8, normal: 1, big: 1.25 })[Extras.opt("screenkeys", "size")]
            implicitWidth: 936 * k; implicitHeight: 330 * k; color: "transparent"; exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-keys"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            component Cap: Rectangle {
                id: cap
                property string text
                property string icon
                property real wide: 1
                property bool on: false
                signal hit()
                width: (wide * 82 - 6) * w.k; height: 52 * w.k; radius: Theme.r(14 * w.k); color: ma.pressed ? Theme.accent : on ? Theme.alpha(Theme.accent, 0.4) : Theme.alpha(Theme.text, icon ? 0.14 : 0.08)
                Label { visible: !cap.icon; anchors.centerIn: parent; text: cap.text; font.pixelSize: 19 * w.k; color: ma.pressed ? Theme.accentFg : Theme.text }
                Icon { visible: cap.icon !== ""; anchors.centerIn: parent; name: cap.icon; size: 21 * w.k; color: ma.pressed ? Theme.accentFg : Theme.text }
                MouseArea { id: ma; anchors.fill: parent; onPressed: { cap.hit(); again.start() } onReleased: again.stop(); onCanceled: again.stop() }
                Timer { id: again; interval: 450; repeat: true; onTriggered: { interval = 60; if (cap.icon === "backspace") cap.hit() } onRunningChanged: if (!running) interval = 450 }
            }
            Rectangle {
                anchors.fill: parent; radius: Theme.r(26 * w.k); color: Theme.alpha(Theme.ground, 0.96); border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
                Column {
                    anchors.centerIn: parent; spacing: 7 * w.k
                    Repeater {
                        model: root.rows.length
                        Row {
                            id: line
                            required property int index
                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 6 * w.k
                            Cap { visible: line.index === 3 && !root.signs; icon: root.lock ? "keyboard_capslock" : "shift"; on: root.shift; onHit: { if (root.lock) root.lock = root.shift = false; else if (root.shift) root.lock = true; else root.shift = true } }
                            Repeater { model: root.rows[line.index]; Cap { required property string modelData; text: root.shift && !root.signs ? modelData.toUpperCase() : modelData; onHit: root.put(text, "") } }
                            Cap { visible: line.index === 3; icon: "backspace"; onHit: root.put("", "BackSpace") }
                        }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 6 * w.k
                        Cap { text: root.signs ? "abc" : "#+="; onHit: root.signs = !root.signs }
                        Repeater { model: [["Ctrl", "ctrl"], ["Alt", "alt"]]; Cap { required property var modelData; text: modelData[0]; on: root.mods.includes(modelData[1]); onHit: root.mods = on ? root.mods.filter(m => m !== modelData[1]) : [...root.mods, modelData[1]] } }
                        Cap { icon: "keyboard_tab"; onHit: root.put("", "Tab") }
                        Cap { wide: 3; text: "space"; onHit: root.put(" ", "") }
                        Cap { icon: "arrow_back"; onHit: root.put("", "Left") }
                        Cap { icon: "arrow_forward"; onHit: root.put("", "Right") }
                        Cap { icon: "keyboard_return"; onHit: root.put("", "Return") }
                        Cap { icon: "keyboard_hide"; onHit: root.open = false }
                    }
                }
            }
        }
    }
}
