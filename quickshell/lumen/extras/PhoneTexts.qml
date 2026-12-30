import QtQuick
import QtQuick.Layouts
import ".."

// The phone's texts, asked for when this is opened. They're only in this window: closing it or locking the screen drops them
ExtraWindow {
    id: win
    extra: "phonetexts"; title: "Texts"; implicitWidth: 760; implicitHeight: 560
    property var chats: null
    property var chat: null          // the one that's open: { thread, name, number, answer }
    property var lines: []
    property string problem: ""
    property bool sure: false        // the second press sends it
    Connections { target: Sys; function onLockedChanged() { if (Sys.locked) Extras.shut("phonetexts") } }
    Component.onCompleted: Phone.check()
    function look() { problem = ""; get.ask(["texts", get.to].filter(Boolean)) }
    function show(c) { chat = c; lines = []; words.text = ""; sure = false; problem = ""; read.ask(["texts", read.to, "--with=" + c.thread].filter(Boolean)) }
    function send() {
        if (!chat || !words.text.trim() || put.running) return;
        if (!sure) { sure = true; return }
        sure = false; put.ask(["texts", put.to, "--with=" + chat.thread, "--answer=" + chat.number].filter(Boolean), words.text.trim());
    }
    Timer { interval: 100; repeat: true; running: win.chats === null && win.problem === "" && !get.running; onTriggered: if (Phone.ready) win.look() }
    PhoneDo { id: get; onSaid: j => { if (j.error) win.problem = j.error; else win.chats = j.threads } }
    PhoneDo { id: read; onSaid: j => { if (j.error) win.problem = j.error; else if (win.chat && j.thread === win.chat.thread) { win.lines = Array.from(j.messages).sort((a, b) => a.at - b.at); win.chat = Object.assign({}, win.chat, { number: j.number || win.chat.number }) } } }
    PhoneDo { id: put; onSaid: j => { if (j.error) { win.problem = j.error; return } words.text = ""; win.problem = ""; if (win.chat) read.ask(["texts", read.to, "--with=" + win.chat.thread].filter(Boolean)) } }
    function when(t) { const d = new Date(t), same = d.toDateString() === new Date().toDateString(); return t ? Qt.formatDateTime(d, same ? "HH:mm" : "d MMM") : "" }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Texts"; warn: win.problem !== ""; about: win.problem || (win.chats === null ? "Asking the phone" : win.chats.length ? "On " + Phone.name + ". Nothing is kept here" : "No texts")
            PillButton { icon: "refresh"; busy: get.running; onClicked: win.look() }
        }
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
            ListView {
                Layout.preferredWidth: 270; Layout.fillHeight: true; clip: true; spacing: 5; model: win.chats ?? []; boundsBehavior: Flickable.StopAtBounds
                delegate: PickRow {
                    required property var modelData
                    width: ListView.view.width; implicitHeight: 52; icon: modelData.unread ? "mark_chat_unread" : "chat_bubble"; on: win.chat?.thread === modelData.thread; title: modelData.name; about: (modelData.mine ? "You: " : "") + modelData.text.replace(/\n/g, " ")
                    onClicked: win.show(modelData)
                    Label { text: win.when(modelData.at); color: Theme.muted; font.pixelSize: Theme.px(11) }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                ListView {
                    id: talk
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; model: win.lines; boundsBehavior: Flickable.StopAtBounds
                    onCountChanged: Qt.callLater(positionViewAtEnd)
                    delegate: Item {
                        id: one
                        required property var modelData
                        width: ListView.view.width; implicitHeight: bubble.height
                        Rectangle {
                            id: bubble
                            width: Math.min(one.width * 0.82, said.implicitWidth + 26); height: said.height + 18; radius: Theme.r(16); anchors.right: one.modelData.mine ? parent.right : undefined
                            color: one.modelData.mine ? Theme.alpha(Theme.accent, 0.22) : Theme.alpha(Theme.text, 0.07)
                            Text { id: said; textFormat: Text.PlainText; x: 13; y: 9; width: Math.min(implicitWidth, one.width * 0.82 - 26); wrapMode: Text.Wrap; text: one.modelData.text; color: one.modelData.hidden ? Theme.muted : Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13) }
                        }
                    }
                    Label { anchors.centerIn: parent; visible: !win.lines.length; text: win.chat ? (read.running ? "Asking the phone" : "") : win.chats?.length ? "Pick a chat" : ""; color: Theme.muted }
                }
                RowLayout {
                    visible: win.chat !== null; spacing: 8
                    Entry { id: words; Layout.fillWidth: true; most: 1000; enabled: win.chat?.answer === true && !put.running; hint: win.chat?.answer ? "Write to " + win.chat.name : "This one can't be answered"; onTyped: win.sure = false; onEnter: win.send() }
                    PillButton { visible: win.chat?.answer === true; icon: "send"; text: win.sure ? "Yes, send it" : "Send"; primary: true; enabled: words.text.trim() !== ""; busy: put.running; onClicked: win.send() }
                }
            }
        }
    }
}
