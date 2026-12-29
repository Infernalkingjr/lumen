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
        spacing: 7
        Icon { name: ({ poll: "ballot", list: "checklist", date: "hourglass_top", event: "event", doodle: "draw" })[c.kind] ?? "article"; size: 17; color: Theme.accent }
        Label { text: c.card.title; font.weight: Font.Bold; width: Math.min(implicitWidth, c.width - 26); elide: Text.ElideRight }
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
        visible: c.kind === "list"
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
}
