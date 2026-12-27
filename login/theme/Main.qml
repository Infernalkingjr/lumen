import QtQuick
import QtQml.Models

// Lumen's login screen. The look is Pixie SDDM's by xCaptaiN09 (MIT, LICENSE.pixie): a wallpaper with
// a big stacked clock, and a card with the password that comes up at any key.
// SDDM makes one of these per monitor. From SDDM: sddm, config, userModel, sessionModel, keyboard.
Rectangle {
    id: root

    // from theme.conf, written by install-login.sh out of Lumen's theme
    readonly property color bg: config.bg || "#1a1c18"
    readonly property color surface: config.surface || "#2a2d27"
    readonly property color ink: config.text || "#e3e3dc"
    readonly property color subtext: config.subtext || "#b5b8ad"
    readonly property color accent: config.accent || "#a9c78f"
    readonly property color accentFg: config.accentFg || "#1a1c18"
    readonly property color red: config.red || "#fa746f"
    readonly property color yellow: config.yellow || "#dea822"
    readonly property bool clock12: String(config.clock12) === "true"
    // the accent, made to read on a darkened wallpaper: strong for the hours, pale for the minutes
    readonly property bool grey: accent.hsvSaturation < 0.12
    readonly property color strong: grey ? "#f0f0f0" : Qt.hsva(accent.hsvHue, Math.min(0.75, Math.max(0.4, accent.hsvSaturation * 1.3)), 0.95, 1)
    readonly property color pale: grey ? "#b4b4b4" : Qt.hsva(accent.hsvHue, Math.min(0.4, Math.max(0.15, accent.hsvSaturation * 0.6)), 0.94, 1)
    readonly property string fontName: regular.name
    readonly property real s: Math.max(0.9, Math.min(width / 1920, height / 1080))
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    FontLoader { id: regular; source: "fonts/FlexRounded-R.ttf" }
    FontLoader { source: "fonts/FlexRounded-M.ttf" }
    FontLoader { source: "fonts/FlexRounded-B.ttf" }

    property int user: 0
    property int session: 0
    property bool up: false            // the card is showing
    property bool busy: false
    property bool capsLock: false
    property string message
    property bool bad: false
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    width: 1920
    height: 1080
    color: bg

    // the models only hand out their rows to delegates, so keep the rows here
    Instantiator {
        id: users
        model: userModel
        delegate: QtObject {
            required property string name
            required property string realName
            required property bool needsPassword
        }
    }
    Instantiator {
        id: sessions
        model: sessionModel
        delegate: QtObject { required property string name }
    }
    readonly property var who: users.count > 0 ? users.objectAt(Math.min(user, users.count - 1)) : null
    function names(list, key) {
        const out = []
        for (let i = 0; i < list.count; i++) out.push(list.objectAt(i)[key] || list.objectAt(i).name)
        return out
    }
    function clampIndex(i, n) { return i >= 0 && i < n ? i : 0 }

    function login() {
        if (busy || !who || (password.text === "" && who.needsPassword)) return
        message = ""
        bad = false
        busy = true
        sddm.login(who.name, password.text, session)
    }
    function show() { up = true; focusPassword() }
    function hide() { if (busy) return; up = false; password.clear(); message = ""; bad = false; front.forceActiveFocus() }
    function focusPassword() { if (up) password.forceActiveFocus() }
    function failed(why) {
        busy = false
        bad = true
        password.clear()
        if (message === "") message = why
        shake.restart()
        focusPassword()
    }
    // SDDM can't read Caps Lock on Wayland. It is off when the greeter starts, so follow
    // the key, and let every typed letter correct it.
    function watchCaps(e) {
        if (e.key === Qt.Key_CapsLock) {
            if (!e.isAutoRepeat) capsLock = !capsLock
        } else if (e.text.length === 1 && e.text.toLowerCase() !== e.text.toUpperCase()) {
            capsLock = (e.text === e.text.toUpperCase()) !== !!(e.modifiers & Qt.ShiftModifier)
        }
    }

    Connections {
        target: sddm
        function onLoginFailed() { if (root.busy) root.failed("Wrong password, try again") }
        function onInformationMessage(message) {
            // PAM's own words: useful for a locked account or an expired password,
            // but a plain "Authentication failure" already has a better message
            if ((root.busy || root.bad) && !/authentication (failure|error)/i.test(message)) root.message = message.trim()
        }
    }
    Timer {
        // never leave the box stuck if SDDM doesn't answer
        interval: 30000
        running: root.busy
        onTriggered: root.failed("No answer from the login service, try again")
    }

    Component.onCompleted: {
        user = clampIndex(userModel.lastIndex, users.count)
        session = clampIndex(sessionModel.lastIndex, sessions.count)
        capsLock = keyboard.capsLock
        front.forceActiveFocus()
        console.info("lumen-login is ready")   // the installer listens for this
    }

    // ---------- wallpaper: sharp behind the clock, blurred behind the card ----------
    Image {
        anchors.fill: parent
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
    }
    Image {
        anchors.fill: parent
        source: "blurred.jpg"          // blurred by the installer, so there's nothing to work out here
        fillMode: Image.PreserveAspectCrop
        opacity: root.up ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutQuad } }
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: root.up ? 0.5 : 0.35
        Behavior on opacity { NumberAnimation { duration: 400 } }
    }

    // ---------- the clock ----------
    Item {
        id: front
        anchors.fill: parent
        opacity: root.up ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        Keys.onPressed: e => {
            root.watchCaps(e)
            e.accepted = true
            // a key held for a shortcut isn't someone who wants to log in
            if (![Qt.Key_Escape, Qt.Key_CapsLock, Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R].includes(e.key)) root.show()
        }
        Digits { look: root; now: root.now; anchors.centerIn: parent; scale: root.up ? 0.94 : 1; Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } }
        Text {
            anchors { bottom: parent.bottom; bottomMargin: 100 * root.s; horizontalCenter: parent.horizontalCenter }
            text: "Press any key to unlock"
            color: "white"; opacity: 0.65
            font { family: root.fontName; pixelSize: 16 * root.s }
        }
    }
    MouseArea { anchors.fill: parent; onClicked: root.up ? root.focusPassword() : root.show() }

    Text {
        anchors { top: parent.top; left: parent.left; topMargin: 50 * root.s; leftMargin: 60 * root.s }
        text: root.now.toLocaleDateString(Qt.locale("en_US"), "dddd, MMMM d")
        color: root.pale
        font { family: root.fontName; pixelSize: 22 * root.s }
    }

    // ---------- the card ----------
    Rectangle {
        id: card
        readonly property real middle: (root.width - width) / 2
        width: 380 * root.s
        height: inside.height + 80 * root.s
        x: middle
        y: (root.height - height) / 2 + (root.up ? 0 : 30 * root.s)
        radius: 32 * root.s
        color: root.alpha(root.bad ? Qt.tint(root.bg, root.alpha(root.red, 0.25)) : root.bg, 0.72)
        opacity: root.up ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        Behavior on y { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.InOutQuad } }
        Behavior on color { ColorAnimation { duration: 200 } }
        SequentialAnimation {
            id: shake
            loops: 2
            NumberAnimation { target: card; property: "x"; to: card.middle - 10; duration: 50 }
            NumberAnimation { target: card; property: "x"; to: card.middle + 10; duration: 50 }
            NumberAnimation { target: card; property: "x"; to: card.middle; duration: 50 }
            onStopped: card.x = Qt.binding(() => card.middle)
        }

        Column {
            id: inside
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 40 * root.s }
            width: 300 * root.s
            spacing: 14 * root.s

            // picture, or the first letter of the name
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 120 * root.s; height: width; radius: width / 2
                color: root.surface
                Text {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: (root.who?.realName || root.who?.name || "?").charAt(0).toUpperCase()
                    color: root.accent
                    font { family: root.fontName; pixelSize: 52 * root.s; weight: Font.Bold }
                }
                Image {
                    // cut to a circle by the installer
                    id: face
                    anchors.fill: parent
                    source: root.who ? Qt.resolvedUrl("faces/" + encodeURIComponent(root.who.name) + ".png") : ""
                    mipmap: true
                }
            }

            Pick {
                look: root
                anchors.horizontalCenter: parent.horizontalCenter
                z: open ? 3 : 2
                text: root.who ? root.who.realName || root.who.name : "No users found"
                fontSize: 24
                weight: Font.Bold
                activeFocusOnTab: choices.length > 0
                enabled: choices.length > 0 && !root.busy
                choices: users.count > 1 ? root.names(users, "realName") : []
                current: root.user
                onPicked: i => {
                    if (i !== root.user) { password.clear(); root.message = ""; root.bad = false }
                    root.user = i
                }
                onDone: root.focusPassword()
            }
            Pick {
                look: root
                anchors.horizontalCenter: parent.horizontalCenter
                visible: sessions.count > 0
                z: open ? 3 : 1
                filled: true
                icon: "window"
                text: sessions.count > 0 ? sessions.objectAt(root.session).name : ""
                activeFocusOnTab: choices.length > 0
                enabled: choices.length > 0 && !root.busy
                choices: sessions.count > 1 ? root.names(sessions, "name") : []
                current: root.session
                onPicked: i => root.session = i
                onDone: root.focusPassword()
            }

            Item { width: 1; height: 4 * root.s }

            Rectangle {
                width: parent.width; height: 48 * root.s; radius: 18 * root.s
                color: root.alpha(root.surface, 0.9)
                border.width: 2
                border.color: root.bad ? root.red : password.activeFocus ? root.accent : root.alpha(root.ink, 0.15)
                Behavior on border.color { ColorAnimation { duration: 150 } }
                Text {
                    anchors.centerIn: parent
                    visible: password.text === ""
                    text: "Enter password"
                    color: root.subtext; opacity: 0.8
                    font { family: root.fontName; pixelSize: 16 * root.s }
                }
                TextInput {
                    id: password
                    anchors { fill: parent; leftMargin: 20 * root.s; rightMargin: 20 * root.s }
                    activeFocusOnTab: true
                    readOnly: root.busy
                    opacity: root.busy ? 0.5 : 1
                    clip: true
                    echoMode: TextInput.Password
                    passwordCharacter: "\u2022"
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.ink
                    selectionColor: root.accent
                    selectedTextColor: root.accentFg
                    font { family: root.fontName; pixelSize: 22 * root.s; letterSpacing: 3 * root.s }
                    cursorDelegate: Rectangle { // no caret through the words
                        width: 2; radius: 1
                        color: root.accent
                        visible: password.activeFocus && password.text !== "" && !root.busy
                    }
                    onAccepted: root.login()
                    onTextEdited: { root.message = ""; root.bad = false }
                    Keys.onEscapePressed: text === "" ? root.hide() : clear()
                    Keys.onPressed: e => { root.watchCaps(e); e.accepted = false }
                }
            }

            Text {
                id: note
                visible: text !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.busy ? "Signing in" : root.message !== "" ? root.message : root.capsLock ? "Caps Lock is on" : ""
                color: root.busy ? root.subtext : root.message !== "" ? root.red : root.yellow
                font { family: root.fontName; pixelSize: 14 * root.s; weight: Font.Medium }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64 * root.s; height: width; radius: width / 2
                color: go.pressed ? Qt.darker(root.accent, 1.1) : root.accent
                opacity: root.busy ? 0.5 : 1
                scale: go.pressed ? 0.95 : 1
                Behavior on scale { NumberAnimation { duration: 100 } }
                Icon { anchors.centerIn: parent; name: "arrow"; size: 28 * root.s; color: root.accentFg }
                MouseArea { id: go; anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor; onClicked: { root.login(); root.focusPassword() } }
            }
        }
    }

    // ---------- keyboard layout and power, in the corner: the middle of the top edge can be behind a camera ----------
    Row {
        anchors { right: parent.right; top: parent.top; topMargin: 40 * root.s; rightMargin: 48 * root.s }
        spacing: 2 * root.s
        Pick {
            // SDDM only knows the layouts under X11
            readonly property var layouts: keyboard.layouts || []
            look: root; tint: root.pale
            visible: layouts.length > 1
            icon: "keyboard"
            text: visible ? layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
            onClicked: { keyboard.currentLayout = (keyboard.currentLayout + 1) % layouts.length; root.focusPassword() }
        }
        Pick { look: root; tint: root.pale; visible: sddm.canSuspend; icon: "moon"; tip: "Sleep"; onClicked: { sddm.suspend(); root.focusPassword() } }
        Pick { look: root; tint: root.pale; visible: sddm.canReboot; icon: "restart"; tip: "Restart"; onClicked: sddm.reboot() }
        Pick { look: root; tint: root.pale; visible: sddm.canPowerOff; icon: "power"; tip: "Shut down"; onClicked: sddm.powerOff() }
    }
}
