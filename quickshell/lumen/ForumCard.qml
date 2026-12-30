import QtQuick
import QtQuick.Layouts

// A card in a chat or a thread: a poll, a list, a day, an event or a drawing.
Column {
    id: c
    required property var card
    readonly property string kind: card.kind
    function act(o) { Forum.act(Object.assign({ do: "thing", id: card.id }, o)) }
    spacing: 6
    topPadding: 2
    readonly property date at: Forum.dayOf(card.at ?? 0, kind === "date")

    Row {
        visible: c.kind !== "sticker" && !(c.kind === "photo" && !c.card.title); spacing: 7
        Icon { name: ({ poll: "ballot", list: "checklist", date: "hourglass_top", event: "event", doodle: "draw", free: "calendar_month", board: "view_kanban", timer: "timer", photo: "image", voice: "mic", sticker: "sell" })[c.kind] ?? "article"; size: 17; color: Theme.accent }
        Label { text: c.kind === "voice" ? "Voice note" : c.card.title; font.weight: Font.Bold; width: Math.min(implicitWidth, c.width - 26); elide: Text.ElideRight }
    }

    Repeater {
        model: c.kind === "poll" ? c.card.bits : []
        Rectangle {
            id: p
            required property var modelData
            width: c.width; height: 32; radius: Theme.r(11); color: Theme.alpha(Theme.text, pollHov.hovered ? 0.12 : 0.07); border.width: modelData.mine ? 1.5 : 0; border.color: Theme.accent
            clip: true
            Rectangle { height: parent.height; width: c.card.n ? parent.width * p.modelData.n / c.card.n : 0; radius: parent.radius; color: Theme.alpha(Theme.accent, 0.22); Behavior on width { NumberAnimation { duration: Theme.ms(260); easing.type: Easing.OutCubic } } }
            Label { anchors { left: parent.left; right: n.left; leftMargin: 11; rightMargin: 8; verticalCenter: parent.verticalCenter } text: p.modelData.text }
            Label { id: n; anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter } text: p.modelData.n; font.weight: Font.Bold }
            HoverHandler { id: pollHov; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: c.act({ vote: p.modelData.id }) }
        }
    }
    Repeater {
        model: c.kind === "list" ? c.card.bits : []
        Item {
            id: l
            required property var modelData
            width: c.width; height: 27
            HoverHandler { id: lineHov }
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Icon { name: l.modelData.done ? "check_box" : "check_box_outline_blank"; size: 19; filled: l.modelData.done; color: l.modelData.done ? Theme.accent : Theme.subtext }
                Label { text: l.modelData.text; width: Math.min(implicitWidth, l.width - 60); color: l.modelData.done ? Theme.subtext : Theme.text; font.strikeout: l.modelData.done }
            }
            MouseArea { anchors { fill: parent; rightMargin: 26 } cursorShape: Qt.PointingHandCursor; onClicked: c.act({ tick: l.modelData.id }) }
            Icon { visible: l.modelData.mine && lineHov.hovered; anchors { right: parent.right; verticalCenter: parent.verticalCenter } name: "close"; size: 16; color: Theme.subtext; TapHandler { onTapped: c.act({ drop: l.modelData.id }) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
        }
    }
    Rectangle {
        visible: c.kind === "list" || c.kind === "board"
        width: c.width; height: 30; radius: Theme.r(11); color: Theme.alpha(Theme.text, 0.07)
        TextInput {
            id: more
            anchors { fill: parent; leftMargin: 11; rightMargin: 11 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 120; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(12); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            Keys.onReturnPressed: if (text.trim()) { c.act({ add: text.trim() }); text = "" }
            Label { anchors.fill: parent; visible: !more.text; text: "Add something"; color: Theme.muted; font.pixelSize: Theme.px(12) }
        }
    }
    Label { visible: c.kind === "poll"; text: c.card.n === 1 ? "1 vote" : (c.card.n ?? 0) + " votes"; color: Theme.subtext; font.pixelSize: Theme.px(11) }

    Row {
        visible: c.kind === "date" || c.kind === "event"; spacing: 8
        Label { id: big; text: Forum.left(c.card.at ?? 0, c.kind === "date"); font.pixelSize: Theme.px(19); font.weight: Font.Bold; color: Theme.accent }
        Label { anchors.baseline: big.baseline; text: Qt.formatDate(c.at, "ddd d MMM") + (c.kind === "event" ? ", " + Theme.time(c.at) : ""); color: Theme.subtext; font.pixelSize: Theme.px(12) }
    }
    Label { visible: text !== ""; width: c.width; wrapMode: Text.Wrap; text: c.kind === "date" || c.kind === "event" ? c.card.about ?? "" : ""; font.pixelSize: Theme.px(12) }
    Row {
        visible: c.kind === "event"; spacing: 8
        PillButton { implicitHeight: 29; primary: !c.card.mine; icon: c.card.mine ? "check" : ""; text: c.card.mine ? "You're coming" : "I'm coming"; onClicked: c.act({ come: 1 }) }
        Label { height: 29; width: Math.min(implicitWidth, c.width - 140); text: (c.card.who ?? []).join(", "); color: Theme.subtext; font.pixelSize: Theme.px(11) }
    }
    ForumDrawing { visible: c.kind === "doodle"; width: Math.min(c.width, 280); height: width * 0.75; strokes: c.card.strokes ?? [] }
    // ---------- when everybody can: a day is a row, with morning, afternoon and evening ----------
    Column {
        visible: c.kind === "free"; spacing: 4
        Row { leftPadding: 74; spacing: 4; Repeater { model: ["Morning", "Afternoon", "Evening"]; Label { required property string modelData; width: (c.width - 82) / 3; text: modelData; horizontalAlignment: Text.AlignHCenter; color: Theme.subtext; font.pixelSize: Theme.px(10) } } }
        Repeater {
            model: c.kind === "free" ? c.card.days : 0
            Row {
                id: day
                required property int index
                spacing: 4
                Label { width: 70; height: 26; verticalAlignment: Text.AlignVCenter; text: Qt.formatDate(Forum.dayOf(c.card.at + day.index * 86400, true), "ddd d MMM"); font.pixelSize: Theme.px(11) }
                Repeater {
                    model: 3
                    Rectangle {
                        id: slot
                        required property int index
                        readonly property int k: day.index * 3 + index
                        readonly property var it: c.card.slots[k] ?? { n: 0, mine: false }
                        width: (c.width - 82) / 3; height: 26; radius: Theme.r(8); color: it.mine ? Theme.accent : Theme.alpha(Theme.text, slotHov.hovered ? 0.14 : 0.07)
                        border.width: c.card.best.includes(k) ? 2 : 0; border.color: Theme.text
                        Label { anchors.centerIn: parent; text: slot.it.n || ""; color: slot.it.mine ? Theme.accentFg : Theme.text; font.weight: Font.Bold; font.pixelSize: Theme.px(11) }
                        HoverHandler { id: slotHov; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: c.act({ slot: slot.k }) }
                    }
                }
            }
        }
    }
    // ---------- a board ----------
    Repeater {
        model: c.kind === "board" ? 3 : 0
        Column {
            id: part
            required property int index
            readonly property var bits: c.card.bits.filter(b => b.done === index)
            width: c.width; spacing: 3
            Label { text: ["To do", "Doing", "Done"][part.index] + (part.bits.length ? " " + part.bits.length : ""); color: Theme.subtext; font.pixelSize: Theme.px(11); font.weight: Font.Bold }
            Repeater {
                model: part.bits
                Rectangle {
                    id: b
                    required property var modelData
                    width: part.width; height: 29; radius: Theme.r(9); color: Theme.alpha(Theme.text, 0.07)
                    HoverHandler { id: bitHov }
                    Label { anchors { left: parent.left; leftMargin: 10; right: moves.left; rightMargin: 6; verticalCenter: parent.verticalCenter } text: b.modelData.text }
                    Row {
                        id: moves
                        anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } spacing: 5
                        Icon { visible: bitHov.hovered && b.modelData.mine; name: "close"; size: 16; color: Theme.subtext; TapHandler { onTapped: c.act({ drop: b.modelData.id }) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                        Icon { visible: part.index > 0; name: "arrow_upward"; size: 16; color: Theme.subtext; TapHandler { onTapped: c.act({ prev: b.modelData.id }) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                        Icon { visible: part.index < 2; name: "arrow_downward"; size: 16; color: Theme.accent; TapHandler { onTapped: c.act({ next: b.modelData.id }) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                    }
                }
            }
        }
    }
    // ---------- a round of studying ----------
    property real now: Date.now() / 1000
    readonly property int rest: kind === "timer" ? Math.max(0, Math.ceil(card.at - now)) : 0
    Timer { interval: 1000; repeat: true; running: c.kind === "timer" && c.rest > 0 && c.visible; onTriggered: c.now = Date.now() / 1000 }
    Row {
        visible: c.kind === "timer"; spacing: 9
        Label { text: c.rest ? Math.floor(c.rest / 60) + ":" + String(c.rest % 60).padStart(2, "0") : "Done"; font.pixelSize: Theme.px(22); font.weight: Font.Bold; color: Theme.accent }
        PillButton { implicitHeight: 29; text: !c.rest ? "Another round" : c.card.mine ? "Leave" : "Join"; primary: !c.rest || !c.card.mine; onClicked: c.act(!c.rest ? { again: 1 } : { come: c.card.mine ? 0 : 1 }) }
    }
    Label { visible: c.kind === "timer"; width: c.width; text: (c.card.who ?? []).join(", "); color: Theme.subtext; font.pixelSize: Theme.px(11) }
    // ---------- a picture, a sticker or a voice note ----------
    property string file: ""
    property string gone: ""
    readonly property bool pic: kind === "photo" || kind === "sticker"
    Component.onCompleted: if (pic && !card.gone) Forum.send(kind === "sticker" ? { do: "media", sticker: card.s } : { do: "media", id: card.id }, a => { if (c) { c.file = a.path ?? ""; c.gone = a.error ?? "" } })
    Image { visible: c.file !== ""; source: c.file ? "file://" + c.file : ""; width: c.kind === "sticker" ? 110 : c.width; height: c.kind === "sticker" ? 110 : c.card.w && c.card.h ? Math.min(320, width * c.card.h / c.card.w) : 180; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize.width: 700; horizontalAlignment: Image.AlignLeft }
    Label { visible: text !== ""; text: ["photo", "voice", "sticker"].includes(c.kind) && c.card.gone ? "It isn't there any more" : c.gone; color: Theme.subtext; font.pixelSize: Theme.px(11) }
    Loader { active: c.kind === "voice" && !c.card.gone; visible: active; source: active ? "extras/VoiceNote.qml" : ""; onLoaded: item.card = c.card }
}
