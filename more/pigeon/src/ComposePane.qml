import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: pane
    color: "transparent"
    property string replyTo: ""
    property string draft: ""
    property var files: []
    property string original: ""
    property bool more: false
    // Days to wait for a reply before the email comes back; 0 is no reminder.
    property int remind: 0
    readonly property string now: snapshot()
    readonly property bool dirty: now !== original
    // Kept on this computer as it's typed, so a crash can't lose it.
    onNowChanged: if (win.composing && dirty) keeper.restart()
    Timer { id: keeper; interval: 700; onTriggered: if (win.composing && pane.dirty) win.ask("writing.keep", { letter: pane.letter() }) }
    function stopKeeping() { keeper.stop() }

    function snapshot() { return JSON.stringify([to.text, cc.text, bcc.text, subject.text, body.text, files]) }
    function letter() {
        return { to: to.text, cc: cc.text, bcc: bcc.text, subject: subject.text, body: body.text, reply: replyTo, attachments: files, draft: draft, remind: remind }
    }
    function fill(l) {
        serial++
        to.text = l.to || ""; cc.text = l.cc || ""; bcc.text = l.bcc || ""
        subject.text = l.subject || ""; body.text = l.body || ""
        replyTo = l.reply || ""; draft = l.draft || ""; files = l.attachments || []; remind = l.remind || 0
        more = !!(cc.text || bcc.text)
        original = l.changed ? "" : snapshot()
        if (l.changed) keeper.restart()
        body.cursorPosition = 0
        if (to.text) body.forceActiveFocus(); else to.forceActiveFocus()
        suggestions.close()
    }
    function takeFocus() { body.forceActiveFocus() }
    // Goes up with every email, so a slow upload can't land in the wrong one.
    property int serial: 0
    // What fits is attached; what's too big goes to Drive and becomes a link.
    function addFiles(paths) {
        const mine = serial
        win.ask("drive.measure", { paths: paths.filter(p => files.indexOf(p) < 0), already: files }, (r, e) => {
            if (e) { win.toast(e); return }
            if (mine !== serial || !win.composing) return
            files = files.concat(r.fits)
            if (r.big.length) win.uploadFiles(r.big, mine)
        })
    }
    function addLink(file) { body.insert(body.cursorPosition, (body.cursorPosition > 0 && body.text[body.cursorPosition - 1] !== "\n" ? "\n" : "") + file.name + ": " + file.link + "\n") }

    Connections { target: core; enabled: win.pickingFor === "mail"; function onFilesPicked(paths) { pane.addFiles(paths) } }
    DropArea {
        anchors.fill: parent
        onDropped: drop => { if (drop.hasUrls) pane.addFiles(win.localPaths(drop.urls)) }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            IconBtn { icon: "close"; tip: qsTr("Close and save draft"); onClicked: win.closeCompose() }
            Text { text: pane.replyTo ? qsTr("Reply") : qsTr("New email"); color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.fillWidth: true }
            Btn { text: qsTr("Cc and Bcc"); quiet: true; visible: !pane.more; onClicked: { pane.more = true; cc.forceActiveFocus() } }
        }
        Field {
            id: to
            Layout.fillWidth: true
            placeholderText: qsTr("To")
            onTextEdited: suggestions.update()
            onActiveFocusChanged: if (!activeFocus) suggestions.close()
            Keys.onDownPressed: suggestions.pick = Math.min(suggestions.pick + 1, suggestions.found.length - 1)
            Keys.onUpPressed: suggestions.pick = Math.max(suggestions.pick - 1, 0)
            Keys.onPressed: event => {
                if (suggestions.opened && (event.key === Qt.Key_Return || event.key === Qt.Key_Tab)) { suggestions.choose(suggestions.pick); event.accepted = true }
                else if (event.key === Qt.Key_Return) { subject.forceActiveFocus(); event.accepted = true }
            }
            Popup {
                id: suggestions
                property var found: []
                property int pick: 0
                y: to.height + 2
                width: to.width
                padding: 4
                focus: false
                closePolicy: Popup.CloseOnPressOutside
                background: Rectangle { color: win.raised; radius: 12 }
                function update() {
                    const word = to.text.split(/[,;]/).pop().trim().toLowerCase()
                    found = word ? win.contacts.filter(c => (c.name + " " + c.email).toLowerCase().includes(word)).slice(0, 5) : []
                    pick = 0
                    if (found.length) open(); else close()
                }
                function choose(i) {
                    const parts = to.text.split(/[,;]/); parts.pop()
                    to.text = parts.map(p => p.trim()).concat([found[i].email]).join(", ") + ", "
                    close()
                }
                contentItem: Column {
                    Repeater {
                        model: suggestions.found
                        Rectangle {
                            required property var modelData
                            required property int index
                            width: to.width - 8; height: 34; radius: 10
                            color: index === suggestions.pick ? win.veil(.1) : "transparent"
                            Text { anchors { fill: parent; leftMargin: 10; rightMargin: 10 } text: parent.modelData.name + "  <" + parent.modelData.email + ">"; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                            TapHandler { onTapped: suggestions.choose(parent.index) }
                        }
                    }
                }
            }
        }
        Field { id: cc; visible: pane.more; Layout.fillWidth: true; placeholderText: qsTr("Cc") }
        Field { id: bcc; visible: pane.more; Layout.fillWidth: true; placeholderText: qsTr("Bcc") }
        Field { id: subject; Layout.fillWidth: true; placeholderText: qsTr("Subject"); onAccepted: body.forceActiveFocus() }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            TextArea {
                id: body
                wrapMode: TextArea.Wrap
                textFormat: TextEdit.PlainText
                color: win.ink
                placeholderText: qsTr("Write your message")
                placeholderTextColor: win.soft
                selectionColor: theme.accent
                selectedTextColor: theme.accentForeground
                font.pixelSize: 15
                padding: 14
                background: Rectangle { color: win.veil(.05); radius: 16 }
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: pane.files.length > 0
            spacing: 6
            Repeater {
                model: pane.files
                Btn {
                    required property string modelData
                    icon: "close"
                    text: modelData.split("/").pop()
                    Accessible.name: qsTr("Remove %1").arg(modelData.split("/").pop())
                    onClicked: pane.files = pane.files.filter(f => f !== modelData)
                }
            }
        }
        RowLayout {
            spacing: 8
            Btn { text: qsTr("Send"); icon: "send"; primary: true; onClicked: win.queueSend() }
            IconBtn { icon: "attach_file"; tip: qsTr("Attach files"); onClicked: { win.pickingFor = "mail"; core.pickFiles(qsTr("Attach files")) } }
            IconBtn { id: remindBtn; objectName: "remind"; icon: "notifications"; filled: pane.remind > 0; ink: filled ? theme.accent : win.ink; tip: qsTr("Remind me if nobody replies"); onClicked: win.askDays(remindBtn, pane.remind, days => pane.remind = days) }
            Text { Layout.fillWidth: true; text: pane.remind > 0 ? qsTr("Reminder after %n days without a reply", "", pane.remind) : ""; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
            IconBtn { icon: "delete"; tip: qsTr("Throw away"); onClicked: win.discardCompose() }
        }
    }
}
