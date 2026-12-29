//@ pragma UseQApplication
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

// Lumen's own lock screen. It runs apart from the shell (bin/lumen-lock starts it), so nothing that goes wrong there opens it.
// The compositor holds the lock: if this dies, the screen stays locked and lumen-lock starts hyprlock on top.
// The password is checked by PAM, like hyprlock does it. It's only ever in `typed` and `secret`, and never leaves this file.
// Leaving with 0 means unlocked, with 3 "let hyprlock do it".
ShellRoot {
    id: root
    readonly property string dir: Quickshell.env("LUMEN_LOCK_DIR") ?? ""
    readonly property string service: Quickshell.env("LUMEN_LOCK_PAM") === "login" ? "login" : "hyprlock"

    property string typed: ""
    property string secret: ""
    readonly property int count: typed.length
    property string phase: "locked"          // locked, checking, open
    property int fails: 0
    property string note: ""
    property bool caps: false
    property string layout: ""
    property bool quiet: false               // nobody has touched anything for a while
    signal wrong()
    signal opening()

    Component.onCompleted: { Quickshell.watchFiles = false; keys.running = true }

    function awake() { quiet = false; rest.restart() }
    Timer { id: rest; interval: 9000; running: true; onTriggered: if (root.count || root.phase !== "locked") restart(); else root.quiet = true }

    function key(e) {
        awake();
        if (phase !== "locked") return;
        const ctrl = e.modifiers & Qt.ControlModifier;
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) check();
        else if (e.key === Qt.Key_Escape || ctrl && (e.key === Qt.Key_U || e.key === Qt.Key_Backspace)) { typed = ""; note = "" }
        else if (e.key === Qt.Key_Backspace) typed = Array.from(typed).slice(0, -1).join("");
        else if (e.key === Qt.Key_CapsLock) look.restart();
        else if (!ctrl && !(e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) && e.text && e.text.charCodeAt(0) >= 32 && e.text.charCodeAt(0) !== 127 && typed.length < 512) {
            if (!typed) { note = ""; look.restart() }
            typed += e.text;
        }
    }
    function check() {
        if (!typed || phase !== "locked") return;
        phase = "checking"; note = ""; secret = typed;
        if (!pam.start()) broken();
    }
    function no() {
        secret = ""; odd = 0; fails++; phase = "locked"; note = fails >= 10 ? "Too many tries. Wait two minutes" : "Wrong password";
        wrong(); typed = ""; look.restart();
    }
    // the check itself didn't work. Once can happen; twice in a row and hyprlock takes over, with the screen still locked
    property int odd: 0
    function broken() {
        if (phase !== "checking") return;        // PAM can say it twice
        secret = ""; typed = ""; phase = "locked"; odd++;
        if (odd > 1) other(); else { note = "Couldn't check it. Try again"; wrong() }
    }
    function other() { Qt.exit(3) }
    function open() {
        if (phase === "open") return;
        secret = ""; typed = ""; note = ""; phase = "open"; awake(); opening(); leave.start();
    }
    PamContext {
        id: pam
        config: root.service
        onPamMessage: if (responseRequired) { const s = root.secret; root.secret = ""; if (s) respond(s); else abort() }
        onCompleted: result => { if (root.phase !== "checking") return; if (result === PamResult.Success) root.open(); else if (result === PamResult.Error) root.broken(); else root.no() }
        onError: root.broken()
    }

    WlSessionLock {
        id: lock
        locked: true
        onSecureChanged: if (secure) Quickshell.execDetached(["touch", root.dir + "/secure"])
        WlSessionLockSurface {
            id: surface
            color: "black"
            Face { anchors.fill: parent; lock: root; screen: surface.screen?.name ?? "" }
        }
    }
    Timer { id: leave; interval: Look.ms(560) + 20; onTriggered: { Quickshell.execDetached(["touch", root.dir + "/open"]); lock.locked = false; gone.start() } }
    Timer { id: gone; interval: 250; onTriggered: Qt.exit(0) }      // the compositor has to hear it first

    // Caps Lock, and the layout if there's more than one: a right password can be typed wrong
    Timer { id: look; interval: 60; onTriggered: keys.running = true }
    Process {
        id: keys
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { onStreamFinished: {
            try {
                const k = JSON.parse(text).keyboards, m = k.find(x => x.main) ?? k[0];
                root.caps = k.some(x => x.capsLock); root.layout = m.layout.includes(",") ? m.active_keymap : "";
            } catch (e) { root.caps = false; root.layout = "" }
        } }
    }
    function nextLayout() { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]); look.restart(); awake() }

    IpcHandler { target: "lock"; function open(): void { root.open() } }      // `lumen-lock unlock`, from a session of the same user
}
