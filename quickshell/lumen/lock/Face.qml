import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower

// One screen of it. `up` is how locked it looks: 0 is the desktop with the island where it always is, 1 the lock screen.
FocusScope {
    id: face
    required property var lock
    required property string screen
    readonly property real u: Math.max(0.6, Math.min(width / 1920, height / 1080) || 1)
    readonly property bool opening: lock.phase === "open"
    readonly property bool seen: !lock.quiet && !opening         // the small things
    property real up: 0              // colours, blur
    property real geo: 0             // the island's way
    function mix(a, b, t) { return a + (b - a) * t }

    focus: true
    Keys.onPressed: e => { lock.key(e); e.accepted = true }
    Component.onCompleted: { forceActiveFocus(); come.start() }
    ParallelAnimation {
        id: come
        NumberAnimation { target: face; property: "up"; to: 1; duration: Look.ms(900); easing.type: Easing.OutCubic }
        NumberAnimation { target: face; property: "geo"; to: 1; duration: Look.ms(880); easing.type: Easing.OutBack; easing.overshoot: 0.9 }
    }
    ParallelAnimation {
        id: go
        NumberAnimation { target: face; property: "up"; to: 0; duration: Look.ms(540); easing.type: Easing.InOutCubic }
        NumberAnimation { target: face; property: "geo"; to: 0; duration: Look.ms(500); easing.type: Easing.InOutCubic }
    }
    Connections { target: face.lock; function onOpening() { come.stop(); go.start() } function onWrong() { shake.restart(); flash.restart() } }
    HoverHandler { property point last; onPointChanged: { const p = point.position; if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) > 3) { last = Qt.point(p.x, p.y); face.lock.awake() } } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: face.lock.quiet ? Qt.BlankCursor : Qt.ArrowCursor }

    // ---------- behind ----------
    Item {
        anchors.fill: parent; scale: 1 + 0.07 * face.up
        Item {
            anchors.fill: parent
            layer.enabled: !Look.moving && face.up > 0
            layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blur: 0.75 * face.up; blurMax: 64; saturation: 0.15 * face.up }
            Wall { anchors.fill: parent; playing: cover.opacity < 1 }
        }
        Cover { id: cover; anchors.fill: parent; url: Song.art; visible: opacity > 0; opacity: Song.art && ready ? face.up : 0; turning: Song.playing; Behavior on opacity { enabled: !come.running && !go.running; NumberAnimation { duration: Look.ms(900) } } }
        Rectangle { anchors.fill: parent; color: "black"; opacity: (Look.moving && !cover.visible ? 0.22 : 0.34) * face.up }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * 0.4; opacity: 0.5 * face.up; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "black" } } }
        // the desktop as it was, for a moment. Only when you lock it yourself, or after the right password
        Image {
            id: shot
            readonly property real born: Date.now()
            anchors.fill: parent; cache: false; asynchronous: false
            source: face.screen && !Look.calm ? "file://" + face.lock.dir + "/shot-" + encodeURIComponent(face.screen) + ".ppm" : ""
            readonly property bool may: face.opening || Quickshell.env("LUMEN_LOCK_SHOW") === "1" && come.running && Date.now() - born < 1500
            opacity: may ? Math.max(0, 1 - face.up * 2.2) : 0; visible: opacity > 0
        }
    }

    // ---------- the island ----------
    readonly property real cardH: (286 + (dots.height + 22) * typing) * u
    property real typing: lock.count || lock.phase === "checking" || lock.note ? 1 : 0
    Behavior on typing { NumberAnimation { duration: Look.ms(380); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
    property real mid: Song.words ? 0.28 : 0.43
    Behavior on mid { NumberAnimation { duration: Look.ms(700); easing.type: Easing.InOutCubic } }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string time: Qt.formatDateTime(clock.date, Look.clock12 ? "h:mm AP" : "HH:mm").split(" ")[0]

    Item {
        id: isle
        readonly property real g: face.geo
        readonly property real pillW: 210
        readonly property real pillY: Look.attach ? -Look.bar * 0.4 : 8
        readonly property real pillH: Look.bar + (Look.attach ? Look.bar * 0.4 : 0)
        width: face.mix(pillW, Math.max(520 * face.u, digits.width + 110 * face.u), g); height: Math.max(20, face.mix(pillH, face.cardH, g))
        x: face.mix(Look.side === "left" ? 12 : Look.side === "right" ? face.width - pillW - 12 : (face.width - pillW) / 2, (face.width - width) / 2, g) + off
        y: face.mix(Look.bottom ? face.height - pillH - pillY : pillY, face.height * face.mid - face.cardH / 2, g)
        property real off: 0
        SequentialAnimation {
            id: shake
            NumberAnimation { target: isle; property: "off"; to: -22 * face.u; duration: Look.ms(55) }
            NumberAnimation { target: isle; property: "off"; to: 19 * face.u; duration: Look.ms(75) }
            NumberAnimation { target: isle; property: "off"; to: -13 * face.u; duration: Look.ms(75) }
            NumberAnimation { target: isle; property: "off"; to: 8 * face.u; duration: Look.ms(75) }
            NumberAnimation { target: isle; property: "off"; to: 0; duration: Look.ms(90); easing.type: Easing.OutQuad }
        }
        property real hot: 0
        SequentialAnimation { id: flash; NumberAnimation { target: isle; property: "hot"; to: 1; duration: Look.ms(90) } NumberAnimation { target: isle; property: "hot"; to: 0; duration: Look.ms(900) } }

        Rectangle {
            anchors.fill: parent; radius: Look.r(Math.min(height / 2, face.mix(20, 54 * face.u, Math.min(1, isle.g))))
            color: Qt.tint(Look.ground, Qt.rgba(Look.red.r, Look.red.g, Look.red.b, 0.4 * isle.hot))
            opacity: face.mix(1, face.lock.quiet ? 0 : 0.72, Math.max(0, Math.min(1, face.up)))
            Behavior on opacity { enabled: !come.running && !go.running; NumberAnimation { duration: Look.ms(700) } }
        }
        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter; y: 18 * face.u; size: 20 * face.u; color: Look.subtext
            name: face.opening ? "lock_open" : "lock"; opacity: face.lock.quiet ? 0 : Math.max(0, face.geo * 3 - 2)
            Behavior on opacity { enabled: !come.running && !go.running; NumberAnimation { duration: Look.ms(500) } }
        }
        Digits {
            id: digits
            text: face.time; size: 184 * face.u * Look.bigScale
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real small: 15 / size
            scale: face.mix(small, 1, isle.g); transformOrigin: Item.Center
            y: face.mix((isle.pillH + (Look.attach ? Look.bar * 0.4 : 0)) / 2 - height / 2, 36 * face.u, isle.g)
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter; y: 36 * face.u + digits.height - 14 * face.u; opacity: Math.max(0, face.geo * 6 - 5)
            text: Qt.formatDateTime(clock.date, "dddd, MMMM d"); color: Look.accent; font.family: Look.font; font.pixelSize: 22 * face.u * Look.fontScale; font.weight: Font.DemiBold
        }
        // ---------- the password: a shape for every key. Which shape has nothing to do with the key
        Item {
            id: dots
            width: parent.width; height: 40 * face.u; y: face.cardH - (height + 16 * face.u) * Math.min(1, face.typing); opacity: Math.max(0, face.typing) * Math.max(0, isle.g * 2 - 1)
            Row {
                id: shapes
                anchors.centerIn: parent; spacing: 9 * face.u; visible: !face.lock.note
                add: Transition { NumberAnimation { property: "scale"; from: 0; to: 1; duration: Look.ms(300); easing.type: Easing.OutBack; easing.overshoot: 2.6 } }
                move: Transition { NumberAnimation { property: "x"; duration: Look.ms(200); easing.type: Easing.OutCubic } }
                Repeater {
                    model: Math.max(0, Math.min(face.lock.count, Math.floor((isle.width - 60 * face.u) / (23 * face.u))))
                    Rectangle {
                        id: shape
                        required property int index
                        readonly property int kind: Math.floor(Math.random() * 4)
                        property real jump: 0
                        implicitWidth: 14 * face.u; implicitHeight: 14 * face.u
                        color: [Look.accent, Look.accent2, Look.text][Math.floor(Math.random() * 3)]
                        radius: kind === 0 ? width / 2 : kind === 1 ? 3 * face.u : kind === 2 ? 4 * face.u : width / 2
                        rotation: kind === 2 ? 45 : 0
                        bottomRightRadius: kind === 3 ? 2 : radius
                        transform: Translate { y: -shape.jump * 9 * face.u }
                        SequentialAnimation {
                            running: face.lock.phase === "checking" && !Look.calm; loops: Animation.Infinite; onRunningChanged: if (!running) shape.jump = 0
                            PauseAnimation { duration: shape.index * 60 }
                            NumberAnimation { target: shape; property: "jump"; to: 1; duration: 190; easing.type: Easing.OutQuad }
                            NumberAnimation { target: shape; property: "jump"; to: 0; duration: 190; easing.type: Easing.InQuad }
                            PauseAnimation { duration: 420 }
                        }
                    }
                }
            }
            Text { anchors.centerIn: parent; visible: face.lock.note !== ""; text: face.lock.note; color: Look.red; font.family: Look.font; font.pixelSize: 17 * face.u * Look.fontScale; font.weight: Font.DemiBold }
        }
    }
    component Chip: Rectangle {
        id: chip
        property string icon
        property string text
        signal clicked()
        property bool button: false
        height: 34 * face.u; width: chipRow.width + 26 * face.u; radius: Look.r(height / 2); color: Qt.rgba(Look.ground.r, Look.ground.g, Look.ground.b, 0.72)
        Row { id: chipRow; anchors.centerIn: parent; spacing: 7 * face.u
            Glyph { visible: chip.icon !== ""; name: chip.icon; size: 17 * face.u; anchors.verticalCenter: parent.verticalCenter }
            Text { text: chip.text; textFormat: Text.PlainText; color: Look.text; font.family: Look.font; font.pixelSize: 14 * face.u * Look.fontScale; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
        MouseArea { anchors.fill: parent; enabled: chip.button; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }
    component Fades: Item { opacity: face.seen ? face.up : 0; visible: opacity > 0; Behavior on opacity { enabled: !come.running; NumberAnimation { duration: Look.ms(500) } } }

    Fades {
        anchors.horizontalCenter: parent.horizontalCenter; width: warn.width; height: warn.height; y: isle.y + isle.height + 16 * face.u
        Row { id: warn; spacing: 8 * face.u
            Chip { visible: face.lock.caps; icon: "keyboard_capslock"; text: "Caps Lock is on" }
            Chip { visible: face.lock.layout !== "" && face.typing > 0; icon: "keyboard"; text: face.lock.layout; button: true; onClicked: face.lock.nextLayout() } }
    }
    Words {
        u: face.u; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(parent.width * 0.72, 1250 * face.u); height: 300 * face.u; y: face.height * 0.5
        opacity: Song.words && !face.opening ? face.up : 0; visible: opacity > 0; Behavior on opacity { enabled: !come.running; NumberAnimation { duration: Look.ms(600) } }
    }

    // ---------- the corners and the song ----------
    Fades {
        anchors { top: parent.top; right: parent.right; margins: 30 * face.u } width: corner.width; height: corner.height
        Row { id: corner; spacing: 8 * face.u
            Chip { visible: Look.info !== ""; text: Look.info }
            Chip {
                readonly property var bat: UPower.displayDevice
                visible: bat?.isLaptopBattery ?? false; text: Math.round((bat?.percentage ?? 0) * 100) + "%"
                icon: UPower.onBattery ? "battery_5_bar" : "battery_charging_full"
            } }
    }
    Fades {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 44 * face.u } width: low.width; height: low.height
        Column {
            id: low; spacing: 16 * face.u
            Rectangle {
                visible: Song.shown; anchors.horizontalCenter: parent.horizontalCenter
                width: 460 * face.u; height: 84 * face.u; radius: Look.r(28 * face.u); color: Qt.rgba(Look.ground.r, Look.ground.g, Look.ground.b, 0.72)
                Item { id: art; x: 12 * face.u; anchors.verticalCenter: parent.verticalCenter; width: 60 * face.u; height: width
                    Glyph { anchors.centerIn: parent; name: "music_note"; size: 28 * face.u; color: Look.subtext }
                    Image { id: pic; anchors.fill: parent; source: Song.art; sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: false }
                    Rectangle { id: hole; anchors.fill: parent; radius: Look.r(18 * face.u); visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: pic; visible: pic.status === Image.Ready; maskEnabled: true; maskSource: hole } }
                Column {
                    anchors { left: art.right; leftMargin: 14 * face.u; right: buttons.left; rightMargin: 10 * face.u; verticalCenter: parent.verticalCenter } spacing: 2
                    component Line: Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; font.family: Look.font }
                    Line { text: Song.title; color: Look.text; font.pixelSize: 16 * face.u * Look.fontScale; font.weight: Font.Bold }
                    Line { text: Song.artist; color: Look.subtext; font.pixelSize: 13 * face.u * Look.fontScale }
                    Item { width: 1; height: 5 * face.u }
                    Rectangle { visible: Song.length > 0; width: parent.width; height: 3 * face.u; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.16); Rectangle { width: parent.width * Song.part; height: parent.height; radius: parent.radius; color: Look.accent } }
                }
                Row {
                    id: buttons
                    anchors { right: parent.right; rightMargin: 12 * face.u; verticalCenter: parent.verticalCenter }
                    component Press: Glyph { id: press; signal hit(); width: 38 * face.u; height: 44 * face.u; size: 27 * face.u; scale: area.pressed ? 0.8 : 1; Behavior on scale { NumberAnimation { duration: Look.ms(140); easing.type: Easing.OutBack } }
                        MouseArea { id: area; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { face.lock.awake(); press.hit() } } }
                    Press { name: "skip_previous"; onHit: Song.player?.previous() }
                    Press { name: Song.playing ? "pause" : "play_arrow"; onHit: Song.player?.togglePlaying() }
                    Press { name: "skip_next"; onHit: Song.player?.next() }
                }
            }
            Text { visible: text !== ""; anchors.horizontalCenter: parent.horizontalCenter; text: Look.message; textFormat: Text.PlainText; color: Look.text; opacity: 0.85; font.family: Look.font; font.pixelSize: 15 * face.u * Look.fontScale }
        }
    }
    // a way out if this one won't take the right password. It stays locked
    Fades { anchors { right: parent.right; bottom: parent.bottom; margins: 30 * face.u } width: old.width; height: old.height
        Chip { id: old; visible: face.lock.fails >= 3; icon: "lock"; text: "Use the plain lock screen"; button: true; onClicked: face.lock.other() } }
}
