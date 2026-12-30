import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules

// One of your flash cards every so often. Only one that's ready to be asked
Scope {
    id: root
    property var at: null            // [deck, card]
    property var last: null
    property bool turned: false
    readonly property var card: at ? School.decks[at[0]]?.cards[at[1]] ?? null : null
    function ask() { turned = false; at = Rules.pick(School.decks, -1, School.today, last); if (at) gone.restart() }
    function answer(knew) { School.answer(at, knew); last = at; at = null }
    UseTimer { every: Extras.opt("cardpop", "every"); rests: false; open: root.at !== null; can: School.ready > 0; onDue: root.ask() }
    Connections { target: Extras; function onAct(id) { if (id !== "cardpop") return; root.ask(); if (!root.at) School.tell({ key: "cards", app: "Flash cards", icon: "style", title: School.decks.some(d => d.cards.length) ? "No card is ready now" : "There are no cards yet", text: School.decks.some(d => d.cards.length) ? "They come back another day" : "Write some first", button: Extras.on("cards") ? "Flash cards" : "", run: () => Extras.open("cards") }) } }
    Timer { id: gone; interval: 90000; onTriggered: root.at = null }        // nobody is looking
    LazyLoader {
        active: root.card !== null && !Sys.locked
        Nudge {
            name: "cardpop"; wide: 440
            ColumnLayout {
                width: parent.width; spacing: 12
                CardFace { Layout.fillWidth: true; Layout.preferredHeight: 150; size: 20; front: root.card?.front ?? ""; back: root.card?.back ?? ""; turned: root.turned; onClicked: root.turned = !root.turned }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Label { text: root.at ? School.decks[root.at[0]]?.name ?? "" : ""; color: Theme.muted; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                    PillButton { visible: !root.turned; text: "Not now"; onClicked: { root.last = root.at; root.at = null } }
                    PillButton { visible: !root.turned; text: "Turn it over"; primary: true; onClicked: root.turned = true }
                    PillButton { visible: root.turned; text: "Didn't know"; onClicked: root.answer(false) }
                    PillButton { visible: root.turned; text: "Knew it"; primary: true; onClicked: root.answer(true) }
                }
            }
        }
    }
}
