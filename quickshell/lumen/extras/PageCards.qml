import QtQuick
import QtQuick.Layouts
import ".."
import "StudyRules.js" as Rules

// Flash cards you write yourself. One you know comes back later each time: after 1, 2, 4, 8, 16 and 32 days
FocusScope {
    id: p
    property int deck: 0
    property string mode: ""         // "" the list · quiz · notes
    property var now: null           // [deck, card] that's asked
    property bool turned: false
    property int knew: 0
    property int asked: 0
    readonly property var d: School.decks[deck] ?? null
    readonly property var card: now ? School.decks[now[0]]?.cards[now[1]] ?? null : null
    readonly property int due: d ? d.cards.filter(c => Rules.ready(c, School.today)).length : 0
    function start() { p.knew = asked = 0; now = null; mode = "quiz"; next(); p.forceActiveFocus() }
    function next() { turned = false; now = Rules.pick(School.decks, deck, School.today, now) }
    function answer(ok) { if (!turned || !now) return; asked++; if (ok) p.knew++; School.answer(now, ok); next() }
    function put(cards) { School.putDecks(School.decks.map((x, i) => i === deck ? { name: x.name, cards: cards } : x)) }
    function add(name) { School.putDecks([...School.decks, { name: name, cards: [] }]); deck = School.decks.length - 1; mode = "" }
    Keys.onPressed: e => {
        if (mode !== "quiz" || !now) return;
        if (e.key === Qt.Key_Space || e.key === Qt.Key_Return) { turned = !turned; e.accepted = true } else if (turned && (e.key === Qt.Key_1 || e.key === Qt.Key_Left)) { answer(false); e.accepted = true } else if (turned && (e.key === Qt.Key_2 || e.key === Qt.Key_Right)) { answer(true); e.accepted = true }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Flash cards"; about: p.d ? p.d.cards.length + (p.d.cards.length === 1 ? " card, " : " cards, ") + (p.due ? p.due + " to go through now" : "none to go through today") : "One pile for each thing you learn"
            PillButton { visible: p.mode !== ""; implicitHeight: 30; icon: "arrow_back"; text: "The cards"; onClicked: p.mode = "" }
            PillButton { visible: p.mode === "" && p.d !== null; implicitHeight: 30; icon: "notes"; text: "From notes"; onClicked: p.mode = "notes" }
            PillButton { visible: p.mode === "" && p.due > 0; implicitHeight: 30; icon: "play_arrow"; text: "Quiz me"; primary: true; onClicked: p.start() }
        }
        Flow {
            visible: p.mode === ""; Layout.fillWidth: true; spacing: 6
            Repeater { model: School.decks.length; PillButton { required property int index; implicitHeight: 30; text: School.decks[index]?.name ?? ""; primary: p.deck === index; onClicked: p.deck = index } }
            Entry { width: 170; implicitHeight: 30; size: 12; hint: "New pile, then Enter"; most: 40; onEnter: t => { if (t.trim()) { p.add(t.trim()); text = "" } } }
        }
        // ---------- the cards ----------
        RowLayout {
            visible: p.mode === "" && p.d !== null; spacing: 8
            Entry { id: f; Layout.fillWidth: true; hint: "Front"; most: 300; onEnter: b.input.forceActiveFocus() }
            Entry { id: b; Layout.fillWidth: true; hint: "Back, then Enter"; most: 300; onEnter: { if (f.text.trim() && b.text.trim()) { p.put([...p.d.cards, { front: f.text, back: b.text, box: 0, day: "" }]); f.text = b.text = ""; f.input.forceActiveFocus() } } }
        }
        ListView {
            visible: p.mode === "" && p.d !== null; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: p.d?.cards.length ?? 0
            Label { anchors.centerIn: parent; visible: !p.d?.cards.length; text: "Write the first card, or paste notes with \"word - meaning\" on each line"; color: Theme.muted }
            delegate: Rectangle {
                id: row
                required property int index
                readonly property var c: p.d?.cards[index] ?? { front: "", back: "", box: 0 }
                width: ListView.view.width; height: 40; radius: Theme.r(13); color: Theme.alpha(Theme.text, over.hovered ? 0.08 : 0.045)
                HoverHandler { id: over }
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 8 } spacing: 12
                    Label { text: row.c.front; Layout.fillWidth: true; Layout.preferredWidth: 1; font.weight: Font.DemiBold }
                    Label { text: row.c.back; Layout.fillWidth: true; Layout.preferredWidth: 1; color: Theme.subtext }
                    Row { spacing: 3; Repeater { model: 6; Rectangle { required property int index; width: 6; height: 6; radius: 3; color: index < row.c.box ? Theme.green : Theme.alpha(Theme.text, 0.13) } } }
                    IconButton { implicitWidth: 26; implicitHeight: 26; iconSize: 15; icon: "close"; opacity: over.hovered ? 1 : 0; onClicked: p.put(p.d.cards.filter((c, i) => i !== row.index)) }
                }
            }
        }
        PillButton { property bool sure: false; visible: p.mode === "" && p.d !== null; implicitHeight: 28; text: sure ? "Really remove " + (p.d?.name ?? "") + "?" : "Remove this pile"; danger: sure; onClicked: { if (sure) { const i = p.deck; p.deck = Math.max(0, i - 1); School.putDecks(School.decks.filter((d, k) => k !== i)) } sure = !sure } }
        Item { visible: p.mode === "" && !p.d; Layout.fillHeight: true; Layout.fillWidth: true; Label { anchors.centerIn: parent; text: "Name your first pile up there"; color: Theme.muted } }
        // ---------- from notes ----------
        Area { id: notes; visible: p.mode === "notes"; Layout.fillWidth: true; Layout.fillHeight: true; hint: "Paste your notes, one card on each line:\n\nmitosis - a cell splits in two\n1789: the French Revolution begins\nla chat = the cat" }
        RowLayout {
            visible: p.mode === "notes"
            readonly property var read: Rules.readCards(notes.text)
            id: from
            Label { Layout.fillWidth: true; color: from.read.bad ? Theme.yellow : Theme.subtext; font.pixelSize: Theme.px(12); text: from.read.cards.length + (from.read.cards.length === 1 ? " card" : " cards") + (from.read.bad ? ".  " + from.read.bad + (from.read.bad === 1 ? " line isn't one, it needs" : " lines aren't, they need") + " a - or : in the middle" : "") }
            PillButton { text: "Add them"; primary: true; enabled: from.read.cards.length > 0; opacity: enabled ? 1 : 0.4; onClicked: { p.put([...p.d.cards, ...from.read.cards]); notes.text = ""; p.mode = "" } }
        }
        // ---------- the quiz ----------
        CardFace { visible: p.mode === "quiz" && p.card !== null; Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 6; size: 28; front: p.card?.front ?? ""; back: p.card?.back ?? ""; turned: p.turned; onClicked: p.turned = !p.turned }
        RowLayout {
            visible: p.mode === "quiz" && p.card !== null; Layout.alignment: Qt.AlignHCenter; spacing: 10
            PillButton { visible: !p.turned; implicitHeight: 40; text: "Turn it over"; primary: true; onClicked: p.turned = true }
            PillButton { visible: p.turned; implicitHeight: 40; icon: "close"; text: "Didn't know"; onClicked: p.answer(false) }
            PillButton { visible: p.turned; implicitHeight: 40; icon: "check"; text: "Knew it"; primary: true; onClicked: p.answer(true) }
        }
        Label { visible: p.mode === "quiz" && p.card !== null; Layout.alignment: Qt.AlignHCenter; text: p.asked ? p.knew + " of " + p.asked + " so far" : "Space turns it, then 1 or 2"; color: Theme.muted; font.pixelSize: Theme.px(12) }
        Item {
            visible: p.mode === "quiz" && p.card === null; Layout.fillWidth: true; Layout.fillHeight: true
            ColumnLayout { anchors.centerIn: parent; spacing: 6; Label { Layout.alignment: Qt.AlignHCenter; text: "Done for today"; font.family: Theme.big; font.pixelSize: Theme.px(28); font.weight: Font.Bold } Label { Layout.alignment: Qt.AlignHCenter; text: p.asked ? "You knew " + p.knew + " of " + p.asked + ". The rest comes back another day" : ""; color: Theme.subtext } }
        }
    }
}
