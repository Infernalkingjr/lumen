import QtQuick
import QtQml.Models

// SDDM makes one of these per monitor. Every one has the full form, because
// the compositor decides which monitor gets the keyboard.
// From SDDM: sddm, config, userModel, sessionModel, keyboard.
Rectangle {
    id: root

    // colours, from theme.conf (written by update-look.sh)
    readonly property color bg: config.bg || "#0d0e12"
    readonly property color surface: config.surface || "#181920"
    readonly property color ink: config.text || "#e4e5f0"
    readonly property color subtext: config.subtext || "#a9aab5"
    readonly property color accent: config.accent || "#b9c6ee"
    readonly property color accentFg: config.accentFg || "#333f61"
    readonly property color red: config.red || "#fa746f"
    readonly property color yellow: config.yellow || "#dea822"
    readonly property string fontName: "Inter"
    readonly property string bigFont: "Inter Display"
    readonly property real s: Math.max(0.8, Math.min(width / 1920, height / 1080))
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    property int user: 0
    property int session: 0
    property bool busy: false
    property bool capsLock: false
    property string message
    property bool bad: false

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
    function focusPassword() { password.forceActiveFocus() }

    Connections {
        target: sddm
        function onLoginFailed() {
            if (!root.busy) return
            root.busy = false
            root.bad = true
            password.clear()
            if (root.message === "") root.message = "Wrong password, try again"
            root.focusPassword()
        }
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
        onTriggered: {
            root.busy = false
            root.bad = true
            password.clear()
            root.message = "No answer from the login service, try again"
        }
    }

    Component.onCompleted: {
        user = clampIndex(userModel.lastIndex, users.count)
        session = clampIndex(sessionModel.lastIndex, sessions.count)
        capsLock = keyboard.capsLock
        focusPassword()
    }

    Image {
        anchors.fill: parent
        source: config.background ? Qt.resolvedUrl(config.background) : ""
        fillMode: Image.PreserveAspectCrop
    }
    // light themes have dark text, which needs a stronger wash
    Rectangle { anchors.fill: parent; color: root.alpha(root.bg, root.bg.hslLightness > 0.5 ? 0.72 : 0.4) }
    MouseArea { anchors.fill: parent; onClicked: root.focusPassword() }

    // clock
    Text {
        id: clock
        property date now: new Date()
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height / 2 - 290 * root.s
        text: Qt.formatTime(now, "HH:mm")
        color: root.ink
        font { family: root.bigFont; pixelSize: 148 * root.s; weight: Font.Bold; letterSpacing: -4 * root.s; features: ({ "tnum": 1 }) }
        Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.now = new Date() }
    }
    Text {
        anchors { top: clock.bottom; topMargin: -8 * root.s; horizontalCenter: parent.horizontalCenter }
        text: clock.now.toLocaleDateString(Qt.locale("en_US"), "dddd, MMMM d")
        color: root.subtext
        font { family: root.bigFont; pixelSize: 26 * root.s; weight: Font.Medium }
    }

    // who + password
    Column {
        id: form
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height / 2 + 10 * root.s
        spacing: 12 * root.s
        z: 1

        Pick {
            id: userPick
            look: root
            anchors.horizontalCenter: parent.horizontalCenter
            z: 2
            text: root.who ? root.who.realName || root.who.name : "No users found"
            fontSize: 20
            weight: Font.DemiBold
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

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340 * root.s; height: 56 * root.s; radius: height / 2
            color: root.alpha(root.bg, 0.75)
            border.width: 2
            border.color: root.bad ? root.red : password.activeFocus ? root.accent : root.alpha(root.ink, 0.15)
            Behavior on border.color { ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                visible: password.text === ""
                text: "Password"
                color: root.subtext
                opacity: 0.8
                font { family: root.fontName; pixelSize: 16 * root.s }
            }
            TextInput {
                id: password
                anchors { fill: parent; leftMargin: 56 * root.s; rightMargin: 56 * root.s }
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
                cursorDelegate: Rectangle { // no caret through the word "Password"
                    width: 2; radius: 1
                    color: root.accent
                    visible: password.activeFocus && password.text !== "" && !root.busy
                }
                onAccepted: root.login()
                onTextEdited: { root.message = ""; root.bad = false }
                Keys.onEscapePressed: clear()
                Keys.onPressed: e => {
                    // SDDM can't read Caps Lock on Wayland. It is off when the greeter
                    // starts, so follow the key, and let every typed letter correct it.
                    if (e.key === Qt.Key_CapsLock) {
                        if (!e.isAutoRepeat) root.capsLock = !root.capsLock
                    } else if (e.text.length === 1 && e.text.toLowerCase() !== e.text.toUpperCase()) {
                        root.capsLock = (e.text === e.text.toUpperCase()) !== !!(e.modifiers & Qt.ShiftModifier)
                    }
                    e.accepted = false
                }
            }
            Icon {
                anchors { left: parent.left; leftMargin: 20 * root.s; verticalCenter: parent.verticalCenter }
                visible: root.capsLock
                name: "caps"; size: 20 * root.s; color: root.yellow
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: 8 * root.s; verticalCenter: parent.verticalCenter }
                width: 40 * root.s; height: width; radius: width / 2
                visible: password.text !== "" && !root.busy
                color: root.accent
                opacity: go.pressed ? 0.8 : 1
                Icon { anchors.centerIn: parent; name: "arrow"; size: 20 * root.s; color: root.accentFg }
                MouseArea { id: go; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
            }
        }

        Rectangle {
            // its own backing, so it reads on any wallpaper
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: note.text === "" ? 0 : 1
            width: note.width + 28 * root.s; height: note.height + 14 * root.s
            radius: Math.min(height / 2, 18 * root.s)
            color: root.alpha(root.bg, 0.75)
            Text {
                id: note
                anchors.centerIn: parent
                width: Math.min(implicitWidth, root.width - 80, 560 * root.s)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.busy ? "Signing in" : root.message !== "" ? root.message : root.capsLock ? "Caps Lock is on" : ""
                color: root.busy ? root.subtext : root.message !== "" ? root.red : root.yellow
                font { family: root.fontName; pixelSize: 15 * root.s; weight: Font.Medium }
            }
        }
    }

    // session and keyboard layout
    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 24 * root.s }
        spacing: 4 * root.s
        z: 1
        Pick {
            look: root
            visible: sessions.count > 0
            icon: "window"
            text: sessions.count > 0 ? sessions.objectAt(root.session).name : ""
            choices: sessions.count > 1 ? root.names(sessions, "name") : []
            current: root.session
            menuUp: true
            onPicked: i => root.session = i
            onDone: root.focusPassword()
        }
        Pick {
            // SDDM only knows the layouts under X11
            readonly property var layouts: keyboard.layouts || []
            look: root
            visible: layouts.length > 1
            icon: "keyboard"
            text: visible ? layouts[keyboard.currentLayout].longName : ""
            choices: visible ? Array.from(layouts, l => l.longName) : []
            current: keyboard.currentLayout
            menuUp: true
            onPicked: i => keyboard.currentLayout = i
            onDone: root.focusPassword()
        }
    }

    // power
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 24 * root.s }
        spacing: 4 * root.s
        Pick { look: root; visible: sddm.canSuspend; icon: "moon"; tip: "Sleep"; onClicked: { sddm.suspend(); root.focusPassword() } }
        Pick { look: root; visible: sddm.canReboot; icon: "restart"; tip: "Restart"; onClicked: sddm.reboot() }
        Pick { look: root; visible: sddm.canPowerOff; icon: "power"; tip: "Shut down"; onClicked: sddm.powerOff() }
    }
}
