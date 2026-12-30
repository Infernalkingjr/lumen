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
    Behavior on typing { NumberAnimation { duration: Look.ms(420); easing.type: Easing.OutQuint } }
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
        // arranged by somebody (an extra): never past the edge of the screen, and nothing is ever drawn over the password
        readonly property var plan: Look.plan.clock ?? null
        readonly property real size: plan?.s ?? 1
        z: plan ? 1 : 0; scale: face.mix(1, size, Math.max(0, Math.min(1, g)))
        readonly property real endX: plan?.x === undefined ? (face.width - width) / 2 : Look.edge(plan.x * face.width, width * size, face.width, 12) + width * (size - 1) / 2
        readonly property real endY: plan?.y === undefined ? face.height * face.mid - face.cardH / 2 : Look.edge(plan.y * face.height, face.cardH * size, face.height, 12) + face.cardH * (size - 1) / 2
        readonly property real under: y + height * (1 + size) / 2         // where it ends
        x: face.mix(Look.side === "left" ? 12 : Look.side === "right" ? face.width - pillW - 12 : (face.width - pillW) / 2, endX, g) + off
        y: face.mix(Look.bottom ? face.height - pillH - pillY : pillY, endY, g)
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
            // They're all made once and only shown when it's their turn, so a key changes nothing about the ones before it: those glide aside together
            Item {
                id: shapes
                readonly property real step: 23 * face.u
                readonly property int most: Math.min(row.count, Math.floor((Math.max(520 * face.u, digits.width + 110 * face.u) - 60 * face.u) / step))
                readonly property int n: Math.min(face.lock.count, most)
                property real wide: n                    // the row's length, on its way
                Behavior on wide { SmoothedAnimation { velocity: -1; duration: Look.ms(240) } }
                anchors.centerIn: parent; width: 1; height: 14 * face.u
                opacity: face.lock.note ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Look.ms(160) } }
                Repeater {
                    id: row
                    model: 48
                    Rectangle {
                        id: shape
                        required property int index
                        readonly property bool on: index < shapes.n
                        property int kind: 0
                        property int tone: 0
                        property real jump: 0
                        onOnChanged: if (on && scale < 0.05) { kind = Math.floor(Math.random() * 4); tone = Math.floor(Math.random() * 3) }
                        width: 14 * face.u; height: width
                        x: (index - (shapes.wide - 1) / 2) * shapes.step - width / 2; y: -jump * 9 * face.u
                        scale: on ? 1 : 0; opacity: Math.min(1, scale * 1.6); visible: scale > 0
                        Behavior on scale { NumberAnimation { duration: Look.ms(shape.on ? 280 : 170); easing.type: shape.on ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.5 } }
                        color: [Look.accent, Look.accent2, Look.text][tone]
                        radius: kind === 0 ? width / 2 : kind === 1 ? 3 * face.u : kind === 2 ? 4 * face.u : width / 2
                        rotation: kind === 2 ? 45 : 0
                        bottomRightRadius: kind === 3 ? 2 : radius
                        // a wave through the row while it's checked: every round is as long for all of them, so it stays one
                        SequentialAnimation {
                            id: wave
                            running: shape.on && face.lock.phase === "checking" && !Look.calm; loops: Animation.Infinite; onRunningChanged: if (running) land.stop(); else land.restart()
                            PauseAnimation { duration: shape.index * 45 }
                            NumberAnimation { target: shape; property: "jump"; to: 1; duration: 220; easing.type: Easing.OutSine }
                            NumberAnimation { target: shape; property: "jump"; to: 0; duration: 260; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: 260 + Math.max(0, shapes.most - shape.index) * 45 }
                        }
                        NumberAnimation { id: land; target: shape; property: "jump"; to: 0; duration: Look.ms(160); easing.type: Easing.OutCubic }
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
    component Fades: Item {
        id: fades
        property string part             // what it's called in Plan.js
        readonly property var plan: Look.plan[part] ?? null
        readonly property real size: plan?.s ?? 1
        transform: [Scale { xScale: fades.size; yScale: fades.size },
                    Translate { x: fades.plan?.x === undefined ? fades.width * (1 - fades.size) / 2 : Look.edge(fades.plan.x * face.width, fades.width * fades.size, face.width, 8) - fades.x
                                y: fades.plan?.y === undefined ? fades.height * (1 - fades.size) / 2 : Look.edge(fades.plan.y * face.height, fades.height * fades.size, face.height, 8) - fades.y }]
        opacity: face.seen ? face.up : 0; visible: opacity > 0 && !fades.plan?.off; Behavior on opacity { enabled: !come.running; NumberAnimation { duration: Look.ms(500) } }
    }

    Fades {
        z: isle.z; width: warn.width; height: warn.height
        x: isle.plan ? Math.max(8, Math.min(face.width - width - 8, isle.x + (isle.width - width) / 2)) : (face.width - width) / 2
        y: !isle.plan ? isle.y + isle.height + 16 * face.u : isle.under + 16 * face.u + height > face.height ? isle.y + isle.height * (1 - isle.size) / 2 - height - 16 * face.u : isle.under + 16 * face.u
        Row { id: warn; spacing: 8 * face.u
            Chip { visible: face.lock.caps; icon: "keyboard_capslock"; text: "Caps Lock is on" }
            Chip { visible: face.lock.layout !== "" && face.typing > 0; icon: "keyboard"; text: face.lock.layout; button: true; onClicked: face.lock.nextLayout() } }
    }
    Words {
        id: words
        u: face.u; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(parent.width * 0.72, 1250 * face.u); height: 300 * face.u; y: face.height * 0.5
        readonly property var plan: Look.plan.words ?? null
        scale: plan?.s ?? 1; transform: Translate { x: words.plan?.x === undefined ? 0 : Look.edge(words.plan.x * face.width, words.width * words.scale, face.width, 8) + words.width * (words.scale - 1) / 2 - words.x
                                                    y: words.plan?.y === undefined ? 0 : Look.edge(words.plan.y * face.height, words.height * words.scale, face.height, 8) + words.height * (words.scale - 1) / 2 - words.y }
        opacity: Song.words && !face.opening && !plan?.off ? face.up : 0; visible: opacity > 0; Behavior on opacity { enabled: !come.running; NumberAnimation { duration: Look.ms(600) } }
    }

    // ---------- the corners and the song ----------
    Fades {
        part: "corner"; anchors { top: parent.top; right: parent.right; margins: 30 * face.u } width: corner.width; height: corner.height
        Row { id: corner; spacing: 8 * face.u
            Chip {
                id: count
                // the focus timer. It isn't here at all once it's over
                readonly property var t: Look.timer
                readonly property bool set: typeof t.total === "number" && t.total > 0 && (t.paused === true || t.end > Date.now())
                property int rest: 0
                function tick() { rest = t.paused ? Math.round(t.left) : Math.max(0, Math.round((t.end - Date.now()) / 1000)) }
                onSetChanged: tick()
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: count.set && face.seen; onTriggered: count.tick() }
                visible: set && rest > 0; icon: t.paused ? "pause" : "timer"
                text: (rest >= 3600 ? Math.floor(rest / 3600) + ":" + String(Math.floor(rest % 3600 / 60)).padStart(2, "0") : Math.floor(rest / 60)) + ":" + String(rest % 60).padStart(2, "0")
            }
            Chip { visible: Look.info !== ""; text: Look.info }
            Chip {
                readonly property var bat: UPower.displayDevice
                visible: bat?.isLaptopBattery ?? false; text: Math.round((bat?.percentage ?? 0) * 100) + "%"
                icon: UPower.onBattery ? "battery_5_bar" : "battery_charging_full"
            } }
    }
    Fades {
        part: "song"; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 44 * face.u } width: low.width; height: low.height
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
    // weather, what's next and what's left to do (extras). The shell decides what may be read here
    Fades {
        part: "cards"; anchors { top: parent.top; left: parent.left; margins: 30 * face.u } width: 250 * face.u; height: cards.height
        Column {
            id: cards
            spacing: 8 * face.u
            Repeater {
                model: Look.cards
                Rectangle {
                    id: cardBox
                    required property var modelData
                    width: 250 * face.u; height: 62 * face.u; radius: Look.r(22 * face.u); color: Qt.rgba(Look.ground.r, Look.ground.g, Look.ground.b, 0.72)
                    Glyph { id: cg; x: 16 * face.u; anchors.verticalCenter: parent.verticalCenter; name: cardBox.modelData.icon; size: 24 * face.u; color: Look.accent }
                    Column {
                        anchors { left: cg.right; leftMargin: 12 * face.u; right: parent.right; rightMargin: 14 * face.u; verticalCenter: parent.verticalCenter }
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: cardBox.modelData.title; color: Look.text; font.family: Look.font; font.pixelSize: 15 * face.u * Look.fontScale; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: cardBox.modelData.text; color: Look.subtext; font.family: Look.font; font.pixelSize: 12 * face.u * Look.fontScale }
                    }
                }
            }
        }
    }
    // a note for later. It looks nothing like the password: you read what you type
    Fades {
        part: "note"; anchors { left: parent.left; bottom: parent.bottom; margins: 30 * face.u } width: leave.width; height: leave.height
        Chip { id: leave; visible: face.lock.notes && !face.lock.writing && face.lock.left > 0; icon: face.lock.noted ? "check" : "edit_note"; text: face.lock.noted || "Leave a note"; button: true; onClicked: face.lock.startNote() }
    }
    Rectangle {
        visible: face.lock.writing; z: 2
        anchors { left: parent.left; bottom: parent.bottom; margins: 30 * face.u } width: 430 * face.u; height: sheet.height + 34 * face.u; radius: Look.r(24 * face.u); color: Look.text
        Column {
            id: sheet
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 20 * face.u } spacing: 8 * face.u
            Text { text: "A note, not the password"; color: Look.ground; font.family: Look.font; font.pixelSize: 15 * face.u * Look.fontScale; font.weight: Font.Bold }
            Text { width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: face.lock.draft + "|"; color: Look.ground; font.family: Look.font; font.pixelSize: 17 * face.u * Look.fontScale }
            Text { width: parent.width; wrapMode: Text.Wrap; text: "Enter keeps it for the owner, Escape drops it"; color: Look.ground; opacity: 0.65; font.family: Look.font; font.pixelSize: 12 * face.u * Look.fontScale }
        }
    }
    // a way out if this one won't take the right password. It stays locked
    Fades {
        z: isle.z; width: old.width; height: old.height; x: face.width - width - 30 * face.u
        // in the other corner when the password is in this one
        y: isle.plan && isle.under > face.height - height - 40 * face.u && isle.x + isle.width * (1 + isle.size) / 2 > x - 10 * face.u ? 30 * face.u : face.height - height - 30 * face.u
        Chip { id: old; visible: face.lock.fails >= 3; icon: "lock"; text: "Use the plain lock screen"; button: true; onClicked: face.lock.other() } }
}
