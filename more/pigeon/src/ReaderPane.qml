import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: pane
    readonly property var thread: win.open
    readonly property var message: thread && thread.messages[win.messageIndex] || null
    readonly property var plan: message ? (message.invite || (message.when ? { title: message.subject, start: message.when.start, end: "", allDay: message.when.allDay, location: "" } : null)) : null
    property alias snoozeButton: snoozeBtn
    property bool pictures: false
    // The attachment being looked at, or null.
    property var looking: null

    function show(path, clear) { web.backgroundColor = clear ? "transparent" : "white"; web.url = "file://" + path }
    function clear() { web.url = "about:blank"; looking = null }
    function look(file, path) { looking = file; lookView.item.url = "file://" + path }

    IconBtn { x: 10; y: 10; visible: !pane.thread; icon: "close"; tip: qsTr("Close"); onClicked: win.closeThread() }
    Column {
        anchors.centerIn: parent
        width: parent.width - 60
        spacing: 12
        visible: !pane.thread
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: win.threadProblem || qsTr("Loading…"); color: win.soft; font.pixelSize: 14 }
        Btn { visible: win.threadProblem !== ""; anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Try again"); onClicked: win.openAgain() }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: !!pane.thread && !pane.looking
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 10
            spacing: 2
            IconBtn { icon: "close"; tip: qsTr("Close"); onClicked: win.closeThread() }
            Item { Layout.fillWidth: true }
            IconBtn { icon: "reply"; tip: qsTr("Reply"); onClicked: win.reply(false) }
            IconBtn { icon: "archive"; tip: qsTr("Archive"); visible: win.openFolder === "inbox"; onClicked: win.moveOpen("archive") }
            IconBtn { id: snoozeBtn; objectName: "snooze"; icon: "snooze"; filled: !!win.openPlan && win.openPlan.kind === "snooze"; tip: qsTr("Snooze"); visible: ["trash", "spam", "drafts"].indexOf(win.openFolder) < 0; onClicked: win.openSnooze(snoozeBtn) }
            IconBtn {
                id: waitBtn
                objectName: "waitForReply"
                readonly property bool set: !!win.openPlan && win.openPlan.kind === "reply" && !win.openPlan.back
                icon: "notifications"; filled: set; tip: qsTr("Remind me if nobody replies")
                visible: win.openIsMine && snoozeBtn.visible
                onClicked: win.askDays(waitBtn, set ? -1 : 0, days => { if (days) win.remindOpen(days); else win.forgetPlan() })
            }
            IconBtn { icon: "inbox"; tip: qsTr("Move to inbox"); visible: ["archive", "spam", "trash"].indexOf(win.openFolder) >= 0; onClicked: win.moveOpen("inbox") }
            IconBtn { icon: "delete"; tip: qsTr("Delete"); visible: win.openFolder !== "trash"; onClicked: win.moveOpen("trash") }
            IconBtn { icon: "star"; filled: !!win.openRow && win.openRow.starred; ink: filled ? theme.accent : win.ink; tip: filled ? qsTr("Unstar") : qsTr("Star"); onClicked: win.toggleStar() }
            IconBtn {
                id: moreBtn
                icon: "more_horiz"; tip: qsTr("More")
                onClicked: moreMenu.popup(moreBtn, moreBtn.width - moreMenu.width, moreBtn.height + 4)
                Sheet {
                    id: moreMenu
                    SheetItem { text: qsTr("Reply all"); icon.name: "reply_all"; shown: win.othersCount() > 1; onTriggered: win.reply(true) }
                    SheetItem { text: qsTr("Forward"); icon.name: "forward"; onTriggered: win.forward() }
                    SheetItem { text: qsTr("Add to calendar"); icon.name: "event"; onTriggered: win.planFromMail(pane.plan) }
                    SheetItem { text: qsTr("Add to to-do"); icon.name: "add_task"; onTriggered: win.taskFromMail() }
                    SheetItem { text: qsTr("Mark unread"); icon.name: "mark_email_unread"; onTriggered: win.markUnread() }
                    SheetItem { text: qsTr("Spam"); icon.name: "report"; shown: win.openFolder === "inbox"; onTriggered: win.moveOpen("spam") }
                }
            }
        }

        TextEdit {
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            text: pane.thread ? pane.thread.subject : ""
            textFormat: TextEdit.PlainText
            readOnly: true
            selectByMouse: true
            selectionColor: theme.accent
            color: win.ink
            font.pixelSize: 19
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }

        // Older messages in the conversation, one line each.
        ListView {
            id: older
            Layout.fillWidth: true
            Layout.topMargin: 10
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.preferredHeight: Math.min(contentHeight, pane.height * .28)
            visible: count > 1
            clip: true
            model: pane.thread ? pane.thread.messages : []
            onCountChanged: positionViewAtEnd()
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                id: line
                required property var modelData
                required property int index
                width: older.width
                height: 34
                radius: 12
                color: index === win.messageIndex ? win.veil(.1) : lineHover.hovered ? win.veil(.06) : "transparent"
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    spacing: 12
                    Text { text: line.modelData.from.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13; Layout.preferredWidth: 130; elide: Text.ElideRight }
                    Text { text: line.modelData.snippet; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                    Text { text: win.shortDate(line.modelData.date, translator.language); color: win.soft; font.pixelSize: 12 }
                }
                HoverHandler { id: lineHover }
                TapHandler { onTapped: win.showMessage(line.index) }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.topMargin: 10
            Layout.bottomMargin: 12
            spacing: 12
            ColumnLayout {
                spacing: 2
                TextEdit {
                    Layout.fillWidth: true
                    // The address is always shown: a name alone is easy to fake.
                    text: pane.message ? pane.message.from.name + "  <" + pane.message.from.email + ">" : ""
                    textFormat: TextEdit.PlainText
                    readOnly: true; selectByMouse: true; selectionColor: theme.accent
                    color: win.ink; font.pixelSize: 13; wrapMode: Text.Wrap
                }
                RowLayout {
                  Layout.fillWidth: true
                  spacing: 10
                  Text {
                    Layout.maximumWidth: leave.visible ? 220 : -1
                    Layout.fillWidth: !leave.visible
                    text: pane.message ? qsTr("to %1").arg(pane.message.to.concat(pane.message.cc).map(p => p.email === pane.thread.me ? qsTr("me") : p.name).join(", ")) : ""
                    textFormat: Text.PlainText
                    color: win.soft; font.pixelSize: 12; elide: Text.ElideRight
                  }
                  Text {
                    id: leave
                    objectName: "leave"
                    visible: !!pane.message && !!pane.message.leave && win.openFolder !== "spam"
                    text: qsTr("Unsubscribe")
                    color: leaveHover.hovered ? win.ink : win.soft; font.pixelSize: 12; font.underline: true
                    Accessible.role: Accessible.Button
                    Accessible.name: text
                    HoverHandler { id: leaveHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.askToLeave(pane.message) }
                  }
                  Item { Layout.fillWidth: true; visible: leave.visible }
                }
            }
            // The AI's tag; click to say where this sender belongs.
            Rectangle {
                id: chip
                readonly property var tag: win.openRow ? win.tagOf(win.openRow.tag, win.tags) : null
                visible: !!tag && !!win.openRow.address
                implicitWidth: chipText.implicitWidth + 22
                implicitHeight: 26
                radius: 13
                color: win.veil(chipHover.hovered ? .16 : .08)
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Change tag")
                Text { id: chipText; anchors.centerIn: parent; text: chip.tag ? chip.tag.name : ""; textFormat: Text.PlainText; color: chip.tag ? win.tint(chip.tag.color) : win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: win.pickTag(chip) }
            }
            Text { text: pane.message ? win.longDate(pane.message.date, translator.language) : ""; color: win.soft; font.pixelSize: 12 }
        }

        // What this email says about a day, next to what's already on it.
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.bottomMargin: 12
            visible: !!pane.plan
            implicitHeight: planRow.implicitHeight + 20
            color: win.veil(.06)
            radius: 16
            GridLayout {
                id: planRow
                readonly property bool narrow: pane.width < 440
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
                columns: narrow ? 2 : 3
                columnSpacing: 12
                rowSpacing: 8
                Icon { name: "event"; size: 22; color: theme.accent }
                ColumnLayout {
                    spacing: 2
                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: pane.plan ? win.planDate(pane.plan, translator.language) : ""; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { Layout.fillWidth: true; text: win.dayNote; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                }
                Btn { text: qsTr("Add to calendar"); primary: true; Layout.column: planRow.narrow ? 1 : 2; Layout.row: planRow.narrow ? 1 : 0; onClicked: win.planFromMail(pane.plan) }
            }
        }

        RowLayout {
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.bottomMargin: 10
            visible: !!pane.message && pane.message.remote && !pane.pictures
            spacing: 12
            Text { text: qsTr("Pictures are hidden so the sender can't tell you opened this."); color: win.soft; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
            Btn { text: qsTr("Show pictures"); onClicked: { pane.pictures = true; win.renderMessage() } }
        }

        MailWeb {
            id: web
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.bottomMargin: pane.message && pane.message.attachments.length ? 0 : 20
            onLinkHovered: url => win.hoveredLink = url
            Rectangle {
                visible: win.hoveredLink !== ""
                anchors { left: parent.left; bottom: parent.bottom }
                width: Math.min(linkText.implicitWidth + 20, parent.width)
                height: 26
                radius: 8
                color: win.raised
                Text { id: linkText; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } text: win.hoveredLink; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 12; elide: Text.ElideMiddle; verticalAlignment: Text.AlignVCenter }
            }
        }

        Flow {
            Layout.fillWidth: true
            Layout.margins: 14
            visible: !!pane.message && pane.message.attachments.length > 0
            spacing: 6
            Repeater {
                model: pane.message ? pane.message.attachments : []
                Btn {
                    required property var modelData
                    icon: modelData.shows ? "visibility" : "download"
                    text: (modelData.name.length > 40 ? modelData.name.slice(0, 25) + "…" + modelData.name.slice(-12) : modelData.name) + "  " + win.size(modelData.size)
                    Accessible.name: (modelData.shows ? qsTr("Look at %1") : qsTr("Save %1")).arg(modelData.name)
                    onClicked: modelData.shows ? win.lookAt(pane.message.id, modelData) : win.saveAttachment(pane.message.id, modelData.index)
                }
            }
            Btn { visible: !!pane.message && pane.message.attachments.length > 1; quiet: true; icon: "download"; text: qsTr("Save all"); onClicked: win.saveAll(pane.message) }
        }
    }

    // An attachment, drawn by the same locked-down page as the email.
    ColumnLayout {
        anchors.fill: parent
        visible: !!pane.looking
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 10
            spacing: 10
            IconBtn { icon: "arrow_back"; tip: qsTr("Back to the email"); onClicked: pane.looking = null }
            Text { Layout.fillWidth: true; text: pane.looking ? pane.looking.name : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
            Btn { text: qsTr("Save"); icon: "download"; onClicked: win.saveAttachment(pane.message.id, pane.looking.index) }
        }
        Loader {
            id: lookView
            objectName: "lookView"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 20
            Layout.topMargin: 4
            active: !!pane.looking
            sourceComponent: MailWeb {}
        }
    }
}
