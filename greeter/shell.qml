import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import Quickshell.Wayland
import "theme" as Theme

// Lumen's login screen for greetd. The picture is the SDDM theme itself (theme/Main.qml), so both look the same:
// a theme asks for sddm, config, userModel, sessionModel and keyboard by name, and finds the ones with these ids.
// The password goes from the theme's box to greetd's socket and nowhere else.
ShellRoot {
    id: shell
    readonly property string run: Quickshell.env("LUMEN_LOGIN_RUN")
    settings.watchFiles: false
    function rows(file) { return file.text().split("\n").filter(l => l !== "").map(l => l.split("\t")) }

    FileView { id: conf; path: Quickshell.shellPath("theme/theme.conf"); blockLoading: true }
    FileView { id: people; path: shell.run + "/people"; blockLoading: true }
    FileView { id: maps; path: shell.run + "/layouts"; blockLoading: true }
    readonly property var config: {
        const out = {}
        for (const l of conf.text().split("\n")) { const m = l.match(/^(\w+)="?(.*?)"?\s*$/); if (m) out[m[1]] = m[2] }
        return out
    }
    ListModel {
        id: userModel
        property int lastIndex: 0      // Omarchy's own comes first
        Component.onCompleted: { for (const p of shell.rows(people)) append({ name: p[0], realName: p[1], needsPassword: p[2] !== "0" }) }
    }
    ListModel { id: sessionModel; property int lastIndex: 0; ListElement { name: "Omarchy" } }
    QtObject {
        id: keyboard
        readonly property bool capsLock: false
        readonly property var layouts: shell.rows(maps).map(m => ({ shortName: m[0], longName: m[1] }))
        property int currentLayout: 0
        onCurrentLayoutChanged: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(currentLayout)])
    }

    QtObject {
        id: sddm
        signal loginFailed()
        signal informationMessage(string message)
        signal asked()
        property bool canSuspend: false
        property bool canReboot: false
        property bool canPowerOff: false
        function suspend() { Quickshell.execDetached(["systemctl", "suspend"]) }
        function reboot() { Quickshell.execDetached(["systemctl", "reboot"]) }
        function powerOff() { Quickshell.execDetached(["systemctl", "poweroff"]) }

        // One request at a time: this Quickshell mixes up the answers when a try is dropped and another starts right behind it
        property string who
        property var given: null       // typed, and not asked for yet
        property var next: null        // typed while greetd was still busy with the one before
        property bool asking: false    // greetd wants something else as well
        function login(name, password, session) {
            const on = Greetd.state !== GreetdState.Inactive
            if (on && name === who && asking) { asking = false; Greetd.respond(password); return }
            if (on && name === who && given !== null) { given = password; return }
            next = { name: name, password: password }
            if (on && asking) { asking = false; Greetd.cancelSession(); settle.restart() }   // somebody else, instead of an answer
            else if (!on && !settle.running) begin()
        }
        function begin() { if (!next) return; who = next.name; given = next.password; next = null; asking = false; Greetd.createSession(who) }
        function over(why) {
            given = null; asking = false; settle.restart()
            if (next) return           // that one gets its turn now
            if (why) informationMessage(why)
            loginFailed()
        }
    }
    Timer { id: settle; interval: 400; onTriggered: sddm.begin() }   // for greetd to have dropped the last one
    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (!responseRequired) { sddm.informationMessage(message); return }
            if (sddm.given !== null) { const p = sddm.given; sddm.given = null; Greetd.respond(p); return }
            // a second question, like a code or a new password: the same box, with the question under it
            sddm.asking = true
            sddm.informationMessage(message.trim() || "One more question")
            sddm.loginFailed()
            sddm.asked()
        }
        function onAuthFailure(message) { sddm.over("") }
        function onError(error) { sddm.over("The login service says: " + error) }
        function onReadyToLaunch() { sddm.given = null; sddm.next = null; Greetd.launch(["/usr/share/omarchy/default/splash/login-session"], [], false) }
        function onLaunched() { launched.setText("1"); Qt.quit() }
    }

    // for the script that started this: that it's on the screen, and every 2 seconds that nothing is frozen
    FileView { id: ready; path: shell.run + "/ready"; blockWrites: true; atomicWrites: false; printErrors: false }
    FileView { id: launched; path: shell.run + "/launched"; blockWrites: true; atomicWrites: false; printErrors: false }
    FileView { id: beat; path: shell.run + "/beat"; atomicWrites: false; printErrors: false }
    property bool shown: false
    function show() { if (shown) return; shown = true; ready.setText("1") }
    Timer {
        property int n: 0
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        // Hyprland can freeze too, so it's asked something each time. Until it has answered once this counts without it
        onTriggered: { if (!hypr.answers || hypr.said) beat.setText(String(++n)); hypr.said = false; hypr.connected = false; hypr.connected = true }
    }
    Socket {
        id: hypr
        property bool answers: false
        property bool said: false
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket.sock"
        onConnectionStateChanged: if (connected) { write("version"); flush() }
        parser: SplitParser { splitMarker: ""; onRead: { hypr.answers = true; hypr.said = true } }
    }

    // what logind lets the login screen do
    component Can: Process {
        required property string what
        property bool yes: false
        running: true
        command: ["busctl", "--system", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "Can" + what]
        stdout: StdioCollector { onStreamFinished: yes = text.includes('"yes"') }
    }
    Can { what: "Suspend"; onYesChanged: sddm.canSuspend = yes }
    Can { what: "Reboot"; onYesChanged: sddm.canReboot = yes }
    Can { what: "PowerOff"; onYesChanged: sddm.canPowerOff = yes }

    Component.onCompleted: if (!Greetd.available || people.text() === "" || !config.bg) { console.error("lumen-login: something is missing"); Qt.callLater(Qt.quit) }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "lumen-login"
            color: shell.config.bg ?? "black"
            Theme.Main { id: theme; anchors.fill: parent }
            Connections { target: sddm; function onAsked() { theme.bad = false } }
            // drawn, and with the theme in it
            Connections { target: theme.Window.window; function onFrameSwapped() { shell.show() } }
        }
    }
}
