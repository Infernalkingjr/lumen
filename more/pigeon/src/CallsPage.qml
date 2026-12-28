import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Phone calls through the phone. Left: the number and the keypad, or the call itself. Right: people and past calls,
// or what's said when Claude does the talking.
Item {
    id: page
    objectName: "callsPage"
    property var people: []
    property var history: []
    property string tab: "people"
    property string problem: ""
    property bool clearing: false
    property bool tones: false
    property var picked: null               // The contact the number came from, until the number is changed.
    readonly property alias number: numberField.text
    readonly property alias search: searchField
    readonly property string dialable: phone.bare(numberField.text)
    readonly property bool ready: phone.state.connected && dialable !== "" && !phone.starting && !phone.live && !phone.state.asking
    readonly property var owners: dialable ? people.filter(p => phone.bare(p.number) === dialable) : []
    readonly property string who: picked ? picked.name : owners.length === 1 ? owners[0].name : ""
    readonly property var shownPeople: { const q = searchField.text.trim().toLowerCase(), d = q.replace(/[^0-9]/g, ""); return !q ? people : people.filter(p => p.name.toLowerCase().indexOf(q) >= 0 || d && p.number.replace(/[^0-9]/g, "").indexOf(d) >= 0) }
    readonly property var talk: phone.talk
    readonly property var spoke: phone.state.last && talk && phone.state.last.id === talk.call ? phone.state.last : null

    onVisibleChanged: if (visible) { load(); if (!phone.state.following) phone.start() }
    Connections { target: phone; function onFinished() { page.tones = false; if (page.visible) page.loadHistory() } }

    function load() {
        win.ask("calls.contacts", {}, (r, e) => { problem = e || ""; if (!e) people = r })
        loadHistory()
    }
    function loadHistory() { win.ask("calls.history", {}, (r, e) => { if (!e) history = r }) }
    // Puts a number in the field. It never dials.
    function fill(text, person) { numberField.text = text; picked = person || null; numberField.cursorPosition = text.length }
    function saveContact(name, number, id, back, done) { win.ask("calls.save_contact", { name: name, number: number, id: id || "", back: back || "" }, (r, e) => { if (!e) people = r; if (done) done(e) }) }
    function remove(person) {
        win.ask("calls.remove_contact", { id: person.id }, (r, e) => {
            if (e) { win.toast(e); return }
            people = r
            if (picked && picked.id === person.id) picked = null
            win.toast(qsTr("Deleted %1").arg(person.name), () => saveContact(person.name, person.number, "", person.id, e => { if (e) win.toast(e) }))
        })
    }
    function dayOf(at) { const d = new Date(at), days = !at ? -1 : Math.round((win.midnight(win.now) - win.midnight(d)) / 86400000); return days < 0 ? "" : days === 0 ? win.time(d) : days === 1 ? qsTr("Yesterday") : win.say(d, "d MMM", translator.language) }

    component Heading: Text { color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
    component Tab: Btn { property string name; quiet: page.tab !== name; onClicked: { page.tab = name; page.clearing = false } }

    RowLayout {
        anchors { fill: parent; margins: 20 }
        spacing: 24

        Flickable {
          Layout.preferredWidth: 270
          Layout.minimumWidth: 230
          Layout.maximumWidth: 270
          Layout.fillHeight: true
          contentHeight: side.implicitHeight
          clip: contentHeight > height
          boundsBehavior: Flickable.StopAtBounds
          ColumnLayout {
            id: side
            width: parent.width
            spacing: 12

            Text { text: qsTr("Calls"); color: win.ink; font.pixelSize: 22; font.weight: Font.DemiBold }
            RowLayout {
                spacing: 8
                Icon { name: phone.state.connected ? "smartphone" : "phonelink_off"; size: 18; color: phone.state.connected ? theme.accent : win.soft }
                Text {
                    objectName: "phoneLine"
                    Layout.fillWidth: true
                    text: !phone.known ? qsTr("Looking for your phone") : !phone.state.available ? qsTr("Phone calls aren't set up on this computer.") : phone.state.problem ? phone.state.problem
                        : phone.state.connected ? qsTr("%1 is connected").arg(phone.state.phone || qsTr("Your phone")) : phone.state.connecting || phone.connecting ? qsTr("Connecting") : qsTr("Your phone isn't connected")
                    textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap
                }
                Btn { objectName: "connect"; visible: phone.state.available && !phone.state.connected; enabled: !phone.connecting && !phone.state.connecting; text: qsTr("Connect"); onClicked: phone.connect() }
            }
            Text { Layout.fillWidth: true; visible: phone.known && phone.state.available && !phone.state.following; text: qsTr("Lost track of the phone. Trying again."); color: win.warn; font.pixelSize: 12; wrapMode: Text.Wrap }

            // Nobody on the line: a number to call.
            ColumnLayout {
                visible: !phone.live
                Layout.fillWidth: true
                spacing: 12
                RowLayout {
                    spacing: 4
                    Field {
                        id: numberField
                        objectName: "number"
                        Layout.fillWidth: true
                        implicitHeight: 46
                        font.pixelSize: 18
                        maximumLength: 40
                        inputMethodHints: Qt.ImhDialableCharactersOnly
                        placeholderText: qsTr("Number")
                        onTextEdited: page.picked = null
                        // Return only leaves the field. Calling takes a click.
                        onAccepted: win.letGo()
                        Keys.onEscapePressed: win.letGo()
                    }
                    IconBtn { visible: numberField.text !== ""; icon: "backspace"; tip: qsTr("Delete a digit"); onClicked: { numberField.text = numberField.text.slice(0, -1).trimEnd(); page.picked = null } }
                }
                Keypad { Layout.alignment: Qt.AlignHCenter; onPressed: key => { numberField.text += key; page.picked = null } }
                Text { objectName: "whoLine"; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; visible: page.dialable !== ""; text: phone.state.asking ? qsTr("Say yes in the window that opened") : (page.who || page.owners.map(p => p.name).join(", ") || qsTr("Not in your contacts")) + " · " + qsTr("you talk"); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                Btn {
                    objectName: "call"
                    Layout.fillWidth: true
                    implicitHeight: 44
                    primary: true
                    icon: "call"
                    enabled: page.ready
                    text: phone.starting ? qsTr("Calling") : page.dialable ? qsTr("Call %1").arg(numberField.text.trim()) : qsTr("Call")
                    onClicked: phone.call(page.dialable, numberField.text.trim())
                }
                Btn { objectName: "claudeCall"; Layout.fillWidth: true; implicitHeight: 40; icon: "smart_toy"; enabled: page.ready; text: qsTr("Let Claude call"); onClicked: claudeCard.start() }
            }

            Rectangle {
                objectName: "waiting"
                visible: !!phone.state.waiting
                Layout.fillWidth: true
                implicitHeight: waitingText.implicitHeight + 24
                radius: 16
                color: win.veil(.06)
                Accessible.role: Accessible.AlertMessage
                Accessible.name: waitingText.text
                Text { id: waitingText; x: 14; y: 12; width: parent.width - 28; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13; wrapMode: Text.Wrap
                    text: { const w = phone.state.waiting; return w ? qsTr("%1 is calling too. Nothing happens unless you hang up or use your phone.").arg(w.name && w.number ? w.name + ", " + w.number : phone.nameOf(w)) : "" } }
            }
            // On the line.
            Rectangle {
                objectName: "callCard"
                visible: phone.live
                Layout.fillWidth: true
                implicitHeight: callColumn.implicitHeight + 36
                radius: 20
                color: win.veil(.06)
                ColumnLayout {
                    id: callColumn
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
                    spacing: 10
                    Text { Layout.fillWidth: true; text: phone.title; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 20; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                    Text { Layout.fillWidth: true; visible: phone.live && phone.now.name !== ""; text: phone.live ? phone.now.number : ""; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 14 }
                    Text { objectName: "stage"; Layout.fillWidth: true; text: phone.stage + (phone.where ? " · " + phone.where : ""); color: win.soft; font.pixelSize: 14; wrapMode: Text.Wrap }
                    ColumnLayout {
                        visible: phone.ringing
                        Layout.fillWidth: true
                        spacing: 8
                        Btn { objectName: "answer"; Layout.fillWidth: true; implicitHeight: 42; primary: true; icon: "call"; text: qsTr("Answer"); onClicked: phone.answer() }
                        Btn { objectName: "claudeAnswer"; Layout.fillWidth: true; implicitHeight: 40; icon: "smart_toy"; text: qsTr("Let Claude answer"); onClicked: phone.letClaude() }
                        Btn { objectName: "decline"; Layout.fillWidth: true; implicitHeight: 40; icon: "call_end"; text: qsTr("Decline"); onClicked: phone.decline() }
                    }
                    Btn { objectName: "turns"; visible: phone.claude; Layout.fillWidth: true; implicitHeight: 40; text: phone.claudeTalks ? qsTr("Take over") : qsTr("Give back"); onClicked: phone.turns() }
                    RowLayout {
                        visible: phone.live && phone.now.state === "active"
                        spacing: 6
                        IconBtn { objectName: "mute"; visible: !phone.state.onPhone; size: 42; icon: phone.state.muted ? "mic_off" : "mic"; on: phone.state.muted; tip: on ? qsTr("Unmute") : qsTr("Mute"); onClicked: phone.mute() }
                        IconBtn { objectName: "tones"; size: 42; icon: "dialpad"; on: page.tones; tip: qsTr("Keypad"); onClicked: page.tones = !page.tones }
                        IconBtn { objectName: "toPhone"; size: 42; icon: phone.state.onPhone ? "computer" : "phone_forwarded"; tip: phone.state.onPhone ? qsTr("Move the call to the laptop") : qsTr("Move the call to your phone"); onClicked: phone.move() }
                    }
                    Btn { objectName: "hangUp"; visible: phone.live && !phone.ringing; Layout.fillWidth: true; implicitHeight: 42; icon: "call_end"; text: qsTr("Hang up"); onClicked: phone.hangUp() }
                    Keypad { objectName: "tonePad"; visible: page.tones && phone.live && phone.now.state === "active"; size: 44; Layout.alignment: Qt.AlignHCenter; onPressed: key => phone.tone(key) }
                }
            }
          }
        }

        // Claude's call, as it's spoken.
        ColumnLayout {
            visible: phone.claude
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12
            Heading { text: qsTr("What's being said") }
            Text { Layout.fillWidth: true; visible: text !== ""; text: phone.claude ? phone.words.about : ""; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
            TalkView { objectName: "talk"; Layout.fillWidth: true; Layout.fillHeight: true; lines: phone.claude ? phone.words.lines : []; them: phone.title }
            Text { Layout.fillWidth: true; visible: text !== ""; text: phone.claude ? phone.words.problem : ""; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
            Text { Layout.fillWidth: true; text: qsTr("You can save this after the call. If you don't, it's gone 10 minutes later."); color: win.soft; font.pixelSize: 12; wrapMode: Text.Wrap }
        }

        // A finished one, until it's saved or thrown away.
        ColumnLayout {
            objectName: "ended"
            visible: !phone.claude && !!page.talk
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12
            Text { Layout.fillWidth: true; text: page.spoke ? phone.nameOf(page.spoke) : qsTr("Claude's call"); textFormat: Text.PlainText; color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Text { Layout.fillWidth: true; text: page.spoke && page.spoke.name ? page.spoke.number : ""; visible: text !== ""; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13 }
            Rectangle {
                objectName: "message"
                visible: !!page.talk && !!page.talk.message
                Layout.fillWidth: true
                implicitHeight: messageColumn.implicitHeight + 28
                radius: 16
                color: win.veil(.06)
                Column {
                    id: messageColumn
                    x: 16; y: 14; width: parent.width - 32
                    spacing: 4
                    Heading { width: parent.width; text: page.talk && page.talk.message && page.talk.message.who ? qsTr("Message from %1").arg(page.talk.message.who) + when : qsTr("Message") + when; readonly property string when: page.talk && page.talk.message && page.talk.message.at ? ", " + win.time(new Date(page.talk.message.at)) : ""; textFormat: Text.PlainText; elide: Text.ElideRight }
                    Text { width: parent.width; text: page.talk && page.talk.message ? page.talk.message.text : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 15; lineHeight: 1.2; wrapMode: Text.Wrap; maximumLineCount: 8; elide: Text.ElideRight }
                }
            }
            TalkView { Layout.fillWidth: true; Layout.fillHeight: true; lines: page.talk ? page.talk.lines : []; them: page.spoke ? phone.nameOf(page.spoke) : qsTr("Them") }
            RowLayout {
                spacing: 8
                Btn { objectName: "saveTalk"; primary: true; text: qsTr("Save"); onClicked: phone.save() }
                Btn { objectName: "dropTalk"; text: qsTr("Don't save"); quiet: true; onClicked: phone.drop() }
                Text { Layout.fillWidth: true; text: qsTr("Unsaved, it's gone in 10 minutes or with the next call."); color: win.soft; font.pixelSize: 12; elide: Text.ElideRight }
            }
        }

        // People and past calls.
        ColumnLayout {
            visible: !phone.claude && !page.talk
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            RowLayout {
                spacing: 4
                Tab { objectName: "peopleTab"; name: "people"; text: qsTr("Contacts") }
                Tab { objectName: "recentTab"; name: "recent"; text: qsTr("Recent") }
                Item { Layout.fillWidth: true }
                IconBtn { objectName: "addContact"; visible: page.tab === "people"; icon: "person_add"; tip: qsTr("Add a contact"); onClicked: contactCard.edit(null) }
                Btn { objectName: "clearHistory"; visible: page.tab === "recent" && page.history.length > 0 && !page.clearing; quiet: true; text: qsTr("Clear"); onClicked: page.clearing = true }
                Text { visible: page.clearing; text: qsTr("Clear all past calls?"); color: win.soft; font.pixelSize: 13 }
                Btn { objectName: "clearNow"; visible: page.clearing; text: qsTr("Clear"); primary: true; onClicked: { page.clearing = false; win.ask("calls.clear_history", {}, (r, e) => { if (e) win.toast(e); else page.history = r }) } }
                Btn { visible: page.clearing; quiet: true; text: qsTr("Cancel"); onClicked: page.clearing = false }
            }
            Field { id: searchField; objectName: "search"; visible: page.tab === "people"; Layout.fillWidth: true; placeholderText: qsTr("Search contacts"); Keys.onEscapePressed: { text = ""; win.letGo() } }
            Text { Layout.fillWidth: true; visible: page.problem !== "" && phone.state.available; text: page.problem; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
            ListView {
                id: list
                objectName: "callList"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: page.tab === "people" ? page.shownPeople : page.history
                Text { anchors.centerIn: parent; visible: list.count === 0 && !page.problem; text: page.tab === "recent" ? qsTr("No past calls") : page.people.length ? qsTr("Nobody by that name") : qsTr("No contacts yet"); color: win.soft; font.pixelSize: 14 }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool past: modelData.at !== undefined
                    width: ListView.view.width
                    height: 54
                    radius: 14
                    color: !past && page.picked && page.picked.id === modelData.id ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: names.text + ", " + modelData.number
                    Accessible.onPressAction: choose()
                    function choose() { if (modelData.number) page.fill(modelData.number, past ? null : modelData) }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: row.choose() }
                    Icon { visible: row.past; x: 12; anchors.verticalCenter: parent.verticalCenter; size: 18; name: !row.past ? "" : row.modelData.result === "missed" ? "call_missed" : row.modelData.incoming ? "call_received" : "call_made"; color: row.past && row.modelData.result === "missed" ? win.warn : win.soft }
                    Text { id: names; x: row.past ? 42 : 14; y: 9; width: right.x - x - 10; text: phone.nameOf(row.modelData); textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Text { x: names.x; y: 29; width: names.width; text: [row.modelData.name ? row.modelData.number : row.past ? qsTr("Not in your contacts") : "", row.past && row.modelData.claude ? qsTr("Claude") : "", !row.past && row.modelData.fixed ? qsTr("from Life") : "", row.past && row.modelData.result === "no answer" ? qsTr("no answer") : row.past && row.modelData.result === "declined" ? qsTr("declined") : ""].filter(x => x).join(" · "); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 12; elide: Text.ElideRight }
                    Row {
                        id: right
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text { visible: row.past; color: win.soft; font.pixelSize: 12; text: !row.past ? "" : page.dayOf(row.modelData.at) + (row.modelData.seconds ? " · " + phone.length(row.modelData.seconds) : "") }
                        IconBtn { objectName: "editContact"; visible: !row.past && !row.modelData.fixed && hover.hovered; icon: "edit"; tip: qsTr("Edit"); onClicked: contactCard.edit(row.modelData) }
                        IconBtn { objectName: "removeContact"; visible: !row.past && !row.modelData.fixed && hover.hovered; icon: "delete"; tip: qsTr("Delete"); onClicked: page.remove(row.modelData) }
                        IconBtn { visible: row.past && hover.hovered && !row.modelData.name && !!row.modelData.number; icon: "person_add"; tip: qsTr("Add to contacts"); onClicked: contactCard.edit({ id: "", name: "", number: row.modelData.number }) }
                    }
                }
            }
        }
    }

    readonly property bool asking: contactCard.visible || claudeCard.visible

    Popup {
        id: contactCard
        objectName: "contactCard"
        property string editing: ""
        property bool saving: false
        property string wrong: ""
        parent: Overlay.overlay
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 22
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        onOpened: nameField.forceActiveFocus()
        onClosed: win.letGo()
        function edit(person) { editing = person ? person.id : ""; nameField.text = person ? person.name : ""; contactNumber.text = person ? person.number : page.owners.length ? "" : numberField.text; wrong = ""; saving = false; open() }
        function save() { if (saving) return; saving = true; page.saveContact(nameField.text, contactNumber.text, editing, "", e => { saving = false; wrong = e || ""; if (!e) close() }) }
        contentItem: ColumnLayout {
            spacing: 12
            Text { text: contactCard.editing ? qsTr("Edit contact") : qsTr("New contact"); color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold }
            Field { id: nameField; objectName: "contactName"; Layout.preferredWidth: 300; maximumLength: 80; placeholderText: qsTr("Name"); onAccepted: contactNumber.forceActiveFocus() }
            Field { id: contactNumber; objectName: "contactNumber"; Layout.preferredWidth: 300; maximumLength: 40; placeholderText: qsTr("Number"); onAccepted: contactCard.save() }
            Text { Layout.preferredWidth: 300; visible: text !== ""; text: contactCard.wrong; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
            RowLayout {
                Btn { objectName: "saveContact"; text: qsTr("Save"); primary: true; onClicked: contactCard.save() }
                Btn { text: qsTr("Cancel"); quiet: true; onClicked: contactCard.close() }
            }
        }
    }

    // Two steps: what it's about, then everything once more with the button that calls.
    Popup {
        id: claudeCard
        objectName: "claudeCard"
        property bool last: false
        property bool settled: true
        // Taken when it opens, so nothing behind it can change who gets called.
        property string name: ""
        property string shown: ""
        property string number: ""
        property string meant: ""           // Who the text was written for.
        parent: Overlay.overlay
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 22
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        function start() { name = page.who; shown = numberField.text.trim(); number = page.dialable; last = false; if (number !== meant) about.text = ""; meant = number; open(); about.forceActiveFocus() }
        function look() { if (!about.text.trim()) return; last = true; settled = false; still.restart(); forceActiveFocus() }
        onClosed: win.letGo()
        Timer { id: still; interval: 700; onTriggered: claudeCard.settled = true }
        contentItem: ColumnLayout {
            spacing: 12
            Text { Layout.preferredWidth: 420; text: claudeCard.last ? qsTr("Claude calls this number now") : qsTr("Let Claude call"); color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold }
            ColumnLayout {
                spacing: 2
                Text { Layout.preferredWidth: 420; visible: text !== ""; text: claudeCard.name || (claudeCard.last ? qsTr("Not in your contacts") : ""); textFormat: Text.PlainText; color: win.ink; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Text { objectName: "claudeNumber"; Layout.preferredWidth: 420; text: claudeCard.shown; textFormat: Text.PlainText; color: claudeCard.last ? win.ink : win.soft; font.pixelSize: claudeCard.last ? 20 : 14 }
            }
            ScrollView {
                Layout.preferredWidth: 420
                Layout.preferredHeight: 130
                TextArea {
                    id: about
                    objectName: "about"
                    readOnly: claudeCard.last
                    wrapMode: TextArea.Wrap
                    textFormat: TextEdit.PlainText
                    color: win.ink
                    selectionColor: theme.accent
                    selectedTextColor: theme.accentForeground
                    placeholderText: qsTr("What is it about? For example: ask if they're open on Friday")
                    placeholderTextColor: win.soft
                    font.pixelSize: 14
                    padding: 12
                    Accessible.name: qsTr("What the call is about")
                    background: Rectangle { radius: 14; color: win.veil(claudeCard.last ? .03 : .06); border.width: about.activeFocus && !claudeCard.last ? 2 : 0; border.color: theme.accent }
                    onTextChanged: if (length > 600) remove(600, length)
                }
            }
            RowLayout {
                spacing: 8
                Btn { objectName: "claudeNext"; visible: !claudeCard.last; enabled: about.text.trim() !== ""; primary: true; text: qsTr("Next"); onClicked: claudeCard.look() }
                Btn {
                    objectName: "claudeGo"
                    visible: claudeCard.last
                    enabled: claudeCard.settled && phone.state.connected && !phone.live && !phone.starting
                    primary: true
                    icon: "call"
                    text: qsTr("Call %1").arg(claudeCard.shown)
                    onClicked: if (phone.callWithClaude(claudeCard.number, claudeCard.shown, about.text)) { win.view = "calls"; claudeCard.close() }
                }
                Btn { objectName: "claudeBack"; visible: claudeCard.last; text: qsTr("Change it"); onClicked: { claudeCard.last = false; about.forceActiveFocus() } }
                Btn { text: qsTr("Cancel"); quiet: true; onClicked: claudeCard.close() }
            }
        }
    }
}
