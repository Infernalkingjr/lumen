import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

// Chats and threads: the list on the left, the open one on the right.
Item {
    id: root
    property bool inWindow: false
    property bool stating: false         // picking a status, where the open chat is
    property var picked: []              // for a new chat
    implicitHeight: door.implicitHeight
    Component.onCompleted: { Forum.views++; if (Forum.on && !Forum.at && Forum.chats.length) { const c = Forum.chats.find(c => c.kind !== "all" && c.fresh > 0) ?? Forum.chats[0]; Forum.show("chat", c.id) } box.forceActiveFocus() }
    Component.onDestruction: { keepDraft(); Forum.views-- }
    readonly property var now: Forum.open
    readonly property string place: Forum.at ? Forum.at.what + Forum.at.id : ""
    property string drafted: ""
    function keepDraft() { if (drafted) Forum.drafts[drafted] = box.text }
    onPlaceChanged: { adding = false; stating = false; keepDraft(); drafted = place; box.text = Forum.drafts[place] ?? ""; box.forceActiveFocus() }

    MouseArea { anchors.fill: parent }   // or a click on one of the signs also reaches what's behind the island, and that closes it

    // ---------- not connected yet ----------
    ColumnLayout {
        id: door
        visible: !Forum.on
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
        spacing: 8
        Label { text: "Lumen Forum"; font.pixelSize: Theme.px(20); font.weight: Font.Bold }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: Forum.connecting ? "Your browser opened the forum. Press Connect there." : "Chat with others who use Lumen, right here. The forum also gets the colours of your desktop, only for you. You need an invite to join." }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; text: Forum.problem; color: Theme.red }
        RowLayout {
            spacing: 8; Layout.topMargin: 6
            PillButton { text: "Connect"; primary: true; busy: Forum.connecting; enabled: !Forum.connecting; onClicked: Forum.connect() }
            PillButton { visible: Forum.connecting; text: "Cancel"; onClicked: Forum.cancel() }
        }
    }

    // ---------- the extras: reactions and cards, and searching ----------
    readonly property bool rich: Extras.on("forumcards") && Forum.knows("cards")
    readonly property bool finds: Extras.on("forumsearch") && Forum.knows("search")
    property bool adding: false          // filling in a card
    property var found: null             // what a search gave: rows of { title, about, run }
    property string looked: ""
    onFindsChanged: if (!finds) { found = null; Forum.tab = "chats" }
    function look(text) {
        looked = text = text.trim();
        if (!text) { found = null; return }
        Forum.send({ do: "search", q: text }, a => {
            if (!root || root.looked !== text) return;
            if (a.error) { Forum.error = a.error; return }
            root.found = a.messages.map(m => ({ title: m.text.replace(/\s+/g, " "), about: m.by + " in " + m.in, icon: "chat", run: () => Forum.show("chat", m.chat) }))
                .concat(a.threads.map(t => ({ title: t.title, about: t.section + " · " + t.by + (t.solved ? " · Solved" : ""), icon: t.solved ? "check_circle" : "article", run: () => Forum.show("thread", t.id) })))
                .concat(a.items.map(i => ({ title: i.name, about: (i.kind === "scene" ? "Scene" : "Theme") + " by " + i.by, icon: "palette", run: () => Forum.browse("/i/" + i.id) })))
                .concat(a.people.map(p => ({ title: p.name, about: "", icon: "person", run: () => Forum.browse("/u/" + p.name) })));
        });
    }
    Timer { id: typed; interval: 350; onTriggered: root.look(seek.text) }

    component Row_: Rectangle {
        id: r
        property bool sel: false
        property string title
        property string about
        property bool fresh: false
        default property alias lead: slot.data
        signal clicked()
        width: ListView.view ? ListView.view.width : 0; height: 52; radius: Theme.r(14)
        color: sel ? Theme.alpha(Theme.accent, 0.18) : hov.hovered ? Theme.alpha(Theme.text, 0.07) : "transparent"
        RowLayout {
            anchors { fill: parent; leftMargin: 9; rightMargin: 12 }
            spacing: 10
            RowLayout { id: slot; Layout.fillWidth: false }
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { text: r.title; font.weight: r.fresh ? Font.Bold : Font.DemiBold; Layout.fillWidth: true }
                Label { visible: text !== ""; text: r.about; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            }
            Rectangle { visible: r.fresh; implicitWidth: 8; implicitHeight: 8; radius: 4; color: Theme.accent }
        }
        HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: r.clicked() }
    }

    RowLayout {
        visible: Forum.on
        anchors.fill: parent
        spacing: 14
        // ---------- the list ----------
        ColumnLayout {
            Layout.preferredWidth: 236; Layout.maximumWidth: 236; Layout.fillHeight: true; spacing: 8
            RowLayout {
                spacing: 6; Layout.fillWidth: true
                PillButton { text: "Chats"; primary: Forum.tab !== "threads"; onClicked: { root.picked = []; Forum.tab = "chats" } }
                PillButton { text: "Threads"; primary: Forum.tab === "threads"; onClicked: Forum.tab = "threads" }
                Item { Layout.fillWidth: true }
                PillButton { icon: Forum.tab === "new" ? "close" : "add"; onClicked: { if (Forum.tab === "threads") Forum.browse("/write"); else if (Forum.tab === "new") Forum.tab = "chats"; else { root.picked = []; Forum.findPeople(); Forum.tab = "new" } } }
            }
            Rectangle {
                visible: root.finds && Forum.tab !== "new"
                Layout.fillWidth: true; implicitHeight: 34; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07)
                Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.subtext }
                TextInput {
                    id: seek
                    anchors { fill: parent; leftMargin: 34; rightMargin: 12 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 80; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    onTextEdited: typed.restart()
                    Keys.onReturnPressed: if (root.found?.length) root.found[0].run()
                    Keys.onEscapePressed: { if (text) { text = ""; root.look("") } else if (root.inWindow) Forum.windowOpen = false; else Lumen.close() }
                    Label { anchors.fill: parent; visible: !seek.text; text: "Search"; color: Theme.muted }
                }
            }
            ListView {
                visible: root.found !== null && Forum.tab !== "new"
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                model: root.found ?? []
                delegate: Row_ {
                    id: fr
                    required property var modelData
                    title: modelData.title; about: modelData.about
                    onClicked: modelData.run()
                    Icon { name: fr.modelData.icon; size: 20; color: Theme.accent }
                }
                Label { anchors { top: parent.top; topMargin: 12; horizontalCenter: parent.horizontalCenter } visible: parent.count === 0; text: "Nothing found"; color: Theme.muted }
            }
            Label { visible: Forum.down; text: "The forum isn't answering"; color: Theme.red; font.pixelSize: Theme.px(11); Layout.leftMargin: 8 }
            SmoothList {
                visible: Forum.tab === "chats" && !root.found
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                rows: Forum.chats
                delegate: Row_ {
                    id: cr
                    required property var modelData
                    title: modelData.name + (modelData.kind === "dm" && Forum.doing[modelData.name] ? " · " + Forum.doing[modelData.name] : ""); fresh: modelData.fresh > 0; sel: Forum.at?.what === "chat" && Forum.at.id === modelData.id
                    about: modelData.message ? (modelData.message.own ? "You: " : modelData.kind === "dm" ? "" : modelData.message.by + ": ") + modelData.message.text.replace(/\s+/g, " ") : "Nothing yet"
                    onClicked: Forum.show("chat", modelData.id)
                    ForumFace { name: cr.modelData.name; symbol: cr.modelData.kind === "dm" ? "" : "group" }
                }
            }
            SmoothList {
                visible: Forum.tab === "threads" && !root.found
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                rows: Forum.threads
                delegate: Row_ {
                    required property var modelData
                    title: modelData.title; fresh: modelData.fresh; sel: Forum.at?.what === "thread" && Forum.at.id === modelData.id
                    about: (root.rich && modelData.solved ? "Solved · " : "") + modelData.section + " · " + modelData.by + " · " + modelData.replies + (modelData.replies === 1 ? " reply" : " replies")
                    onClicked: Forum.show("thread", modelData.id)
                }
            }
            ListView {
                visible: Forum.tab === "new"
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                model: Forum.people
                delegate: Row_ {
                    id: pr
                    required property var modelData
                    title: modelData.name; sel: root.picked.includes(modelData.id)
                    onClicked: root.picked = sel ? root.picked.filter(i => i !== modelData.id) : [...root.picked, modelData.id]
                    ForumFace { name: pr.modelData.name }
                }
            }
            Rectangle {
                visible: Forum.tab === "new" && root.picked.length > 1
                Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07)
                TextInput {
                    id: groupName
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 40; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    Label { anchors.fill: parent; visible: !groupName.text; text: "Group name"; color: Theme.muted }
                }
            }
            PillButton { visible: Forum.tab === "new"; enabled: root.picked.length > 0; primary: true; text: root.picked.length > 1 ? "Start group" : "Message"; onClicked: { Forum.start(root.picked, root.picked.length > 1 ? groupName.text : ""); groupName.text = "" } }
            // what you're doing, for the others
            PillButton { visible: Forum.knows("status") && Forum.tab !== "new"; Layout.maximumWidth: 236; icon: root.stating ? "close" : "mood"; text: root.stating ? "Close" : Forum.mine.status || "Set a status"; onClicked: root.stating = !root.stating }
        }

        // ---------- the open one ----------
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.04); clip: true
            Loader {
                active: root.stating; visible: active
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                sourceComponent: ColumnLayout {
                    spacing: 10
                    Label { text: "Your status"; font.pixelSize: Theme.px(16); font.weight: Font.Bold }
                    ForumStatus { Layout.fillWidth: true; onDone: root.stating = false }
                }
            }
            ColumnLayout {
                visible: !root.stating
                anchors { fill: parent; margins: 12 }
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Label { text: root.now?.name ?? root.now?.title ?? ""; font.pixelSize: Theme.px(16); font.weight: Font.Bold; Layout.fillWidth: true; Layout.leftMargin: 4 }
                    PillButton { visible: Forum.at !== null; icon: "open_in_browser"; onClicked: { Forum.windowOpen = false; Forum.browse(Forum.at.what === "chat" ? "/chat/" + Forum.at.id : "/t/" + Forum.at.id) } }
                    PillButton { visible: !root.inWindow; icon: "open_in_new"; onClicked: { Lumen.close(); Forum.windowOpen = true } }
                }
                SmoothList {
                    id: flow
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
                    readonly property bool chat: root.now?.messages !== undefined
                    // newest first and drawn from the bottom up, so it opens at the newest one and stays there
                    // a thread is read from the top
                    verticalLayoutDirection: chat ? ListView.BottomToTop : ListView.TopToBottom
                    rows: !root.now ? [] : chat ? root.now.messages.slice().reverse() : [{ id: 0, by: root.now.by, text: root.now.text, made: root.now.made, pics: root.now.pics, reactions: root.now.reactions, card: root.now.card }, ...root.now.posts]
                    C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }
                    footer: Item {
                        width: flow.width; height: root.now?.more ? 44 : 0; visible: height > 0
                        PillButton { anchors.centerIn: parent; text: flow.chat ? "Older" : "Older ones are in the browser"; onClicked: if (flow.chat) Forum.older(); else Forum.browse("/t/" + Forum.at.id) }
                    }
                    delegate: Item {
                        id: m
                        required property var modelData
                        required property int index
                        readonly property bool own: flow.chat && modelData.own === true
                        readonly property var cards: Forum.boards(modelData.text)
                        readonly property var thing: root.rich ? modelData.card ?? null : null
                        readonly property bool answer: root.rich && !flow.chat && modelData.id > 0 && modelData.id === root.now?.answer
                        readonly property var got: root.rich ? modelData.reactions ?? [] : []
                        readonly property string what: flow.chat ? "message" : modelData.id ? "post" : "thread"
                        function react(kind) { Forum.act({ do: "react", what: what, id: modelData.id || Forum.at.id, kind: kind }) }
                        readonly property bool again: flow.chat && flow.rows[index + 1]?.by === modelData.by
                        width: flow.width; implicitHeight: bub.height + (again ? 0 : 6)
                        property string names: ""     // who, for the one the mouse is on
                        HoverHandler { id: over }
                        ForumFace { visible: !m.own && !m.again; name: m.modelData.by; size: 28; y: 6 }
                        Rectangle {
                            id: bub
                            y: m.again ? 0 : 6
                            x: m.own ? m.width - width - 8 : 38
                            width: flow.chat ? Math.min(Math.max(words.visible ? words.implicitWidth : 0, m.cards.length ? 230 : 0, m.thing ? (m.thing.kind === "sticker" ? 110 : 300) : 0, m.got.length * 48, who.visible ? who.implicitWidth : 0) + 24, root.rich ? m.width - 210 : m.width * 0.76) : m.width - 48
                            height: col.implicitHeight + 14; radius: Theme.r(14)
                            color: m.own && !m.thing ? Theme.accent : Theme.alpha(Theme.text, 0.08)
                            border.width: m.answer ? 2 : 0; border.color: Theme.green
                            Column {
                                id: col
                                x: 12; y: 7; width: parent.width - 24; spacing: 1
                                Label { id: who; visible: !m.own && !m.again; text: m.modelData.by + (flow.chat ? "" : "  " + Forum.when(m.modelData.made)) + (m.answer ? "  The answer" : ""); color: Theme.subtext; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold; width: Math.min(implicitWidth, parent.width) }
                                TextEdit {
                                    id: words
                                    width: parent.width; readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; text: Forum.wordsOf(m.modelData.text); visible: text !== "" && !(m.thing && flow.chat)
                                    color: m.own ? Theme.accentFg : Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: m.own ? Theme.bg : Theme.accent; selectedTextColor: m.own ? Theme.text : Theme.accentFg
                                }
                                Loader { active: m.thing !== null; visible: active; width: parent.width; sourceComponent: ForumCard { card: m.thing } }
                                Repeater {
                                    model: m.cards
                                    Rectangle {
                                        id: card
                                        required property string modelData
                                        readonly property bool live: modelData.includes("#room=")
                                        width: Math.min(230, col.width); height: 50; radius: Theme.r(12)
                                        color: Theme.alpha(m.own ? Theme.accentFg : Theme.accent, cardHov.hovered ? 0.26 : 0.16)
                                        readonly property color ink: m.own ? Theme.accentFg : Theme.text
                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                            spacing: 10
                                            Icon { name: "draw"; size: 22; color: m.own ? Theme.accentFg : Theme.accent }
                                            ColumnLayout {
                                                spacing: 0; Layout.fillWidth: true
                                                Label { text: card.live ? "Drawing board" : "Drawing"; color: card.ink; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                                Label { text: "Open in the browser"; color: card.ink; opacity: 0.75; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                                            }
                                        }
                                        HoverHandler { id: cardHov; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: Forum.openBoard(card.modelData) }
                                    }
                                }
                                Label { visible: (m.modelData.pics ?? 0) > 0; text: (m.modelData.pics === 1 ? "A picture" : m.modelData.pics + " pictures") + ". Open it in the browser"; color: Theme.accent; font.pixelSize: Theme.px(11); TapHandler { onTapped: Forum.browse("/t/" + Forum.at.id) } }
                                Row {
                                    visible: m.got.length > 0; spacing: 5; topPadding: 5
                                    Repeater {
                                        model: m.got
                                        Rectangle {
                                            id: chip
                                            required property var modelData
                                            readonly property color ink: m.own && !m.thing ? Theme.accentFg : Theme.text
                                            width: chipRow.implicitWidth + 14; height: 23; radius: Theme.r(12); color: Theme.alpha(ink, modelData.mine ? 0.24 : 0.1); border.width: modelData.mine ? 1 : 0; border.color: Theme.alpha(ink, 0.5)
                                            Row { id: chipRow; anchors.centerIn: parent; spacing: 4; Icon { name: Forum.signs[chip.modelData.kind] ?? "add_reaction"; size: 14; color: chip.ink } Label { text: chip.modelData.n; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold; color: chip.ink } }
                                            TapHandler { onTapped: m.react(chip.modelData.kind) }
                                            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: m.names = hovered ? chip.modelData.who.join(", ") : "" }
                                        }
                                    }
                                    Label { text: m.names; visible: text !== ""; height: 23; width: Math.min(implicitWidth, 150); color: m.own && !m.thing ? Theme.accentFg : Theme.subtext; font.pixelSize: Theme.px(11) }
                                }
                            }
                        }
                        RowLayout {
                            visible: over.hovered && (flow.chat || root.rich)
                            anchors.verticalCenter: bub.verticalCenter
                            x: !flow.chat ? bub.x + bub.width - width - 10 : m.own ? bub.x - width - 8 : bub.x + bub.width + 8
                            spacing: 6
                            Label { visible: flow.chat; text: Forum.when(m.modelData.made); color: Theme.subtext; font.pixelSize: Theme.px(11) }
                            Repeater {
                                model: root.rich && !root.now?.locked && !root.now?.shut ? Object.keys(Forum.signs) : []
                                Icon { required property string modelData; name: Forum.signs[modelData]; size: 16; color: signHov.hovered ? Theme.accent : Theme.subtext; TapHandler { onTapped: m.react(modelData) } HoverHandler { id: signHov; cursorShape: Qt.PointingHandCursor } }
                            }
                            Icon { visible: m.own; name: "delete"; size: 15; color: Theme.subtext; TapHandler { onTapped: Forum.remove(m.modelData.id) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                        }
                    }
                    Label { anchors.centerIn: parent; visible: flow.count === 0; text: root.now ? "Nothing here yet" : Forum.at ? "" : "Pick a chat"; color: Theme.muted }
                }
                Label { visible: text !== ""; Layout.fillWidth: true; Layout.leftMargin: 4; wrapMode: Text.Wrap; text: Forum.error; color: Theme.red; font.pixelSize: Theme.px(12) }
                Label { visible: root.now?.shut === true || root.now?.locked === true; Layout.fillWidth: true; Layout.leftMargin: 4; color: Theme.subtext; text: root.now?.locked ? "This one is locked" : "You can't message each other" }
                Loader { active: root.adding && root.rich && root.now !== null; visible: active; Layout.fillWidth: true; sourceComponent: ForumAdd { onDone: { root.adding = false; box.forceActiveFocus() } } }
                Rectangle {
                    visible: root.now !== null && !root.now.shut && !root.now.locked && !root.adding
                    Layout.fillWidth: true; implicitHeight: Math.min(box.contentHeight + 22, 130); radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.07)
                    border.width: box.activeFocus ? 1 : 0; border.color: Theme.alpha(Theme.accent, 0.6)
                    Flickable {
                        id: scroll
                        anchors { fill: parent; leftMargin: 14; rightMargin: root.rich && Forum.at?.what === "chat" ? 106 : 76; topMargin: 11; bottomMargin: 11 }
                        contentHeight: box.contentHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                        TextEdit {
                            id: box
                            width: scroll.width; focus: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText
                            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg; selectByMouse: true
                            onCursorRectangleChanged: { if (cursorRectangle.y < scroll.contentY) scroll.contentY = cursorRectangle.y; else if (cursorRectangle.y + cursorRectangle.height > scroll.contentY + scroll.height) scroll.contentY = cursorRectangle.y + cursorRectangle.height - scroll.height }
                            onTextChanged: if (Forum.error) Forum.error = ""
                            function go(board) { const p = root.place; Forum.say(text, () => { Forum.drafts[p] = ""; if (root && root.place === p) box.text = "" }, board === true) }
                            Keys.onReturnPressed: e => { if (e.modifiers & Qt.ShiftModifier) e.accepted = false; else go() }
                            Keys.onEnterPressed: go()
                            Keys.onEscapePressed: { if (root.inWindow) Forum.windowOpen = false; else Lumen.close() }
                            Label { visible: !box.text; text: Forum.at?.what === "thread" ? "Reply" : "Message " + (root.now?.name ?? ""); color: Theme.muted; font.pixelSize: box.font.pixelSize; width: box.width }
                        }
                    }
                    Icon { visible: root.rich && Forum.at?.what === "chat"; anchors { right: parent.right; bottom: parent.bottom; rightMargin: 74; bottomMargin: 11 } name: "add_circle"; size: 19; color: addHov.hovered ? Theme.accent : Theme.subtext; TapHandler { onTapped: root.adding = true } HoverHandler { id: addHov; cursorShape: Qt.PointingHandCursor } }
                    Icon { anchors { right: parent.right; bottom: parent.bottom; rightMargin: 43; bottomMargin: 11 } name: "draw"; size: 19; color: drawHov.hovered ? Theme.accent : Theme.subtext; TapHandler { onTapped: box.go(true) } HoverHandler { id: drawHov; cursorShape: Qt.PointingHandCursor } }
                    Icon { anchors { right: parent.right; bottom: parent.bottom; margins: 11 } name: "send"; size: 19; filled: true; color: box.text.trim() && !Forum.sending ? Theme.accent : Theme.muted; TapHandler { onTapped: box.go() } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                }
            }
        }
    }
}
