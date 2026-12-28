import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: page
    property alias search: searchField
    property alias reader: readerPane
    // With nothing open the list gets the whole window.
    readonly property bool split: !!win.open || win.threadLoading || win.threadProblem !== "" || win.composing
    // In a narrow window the open email takes the list's place.
    readonly property bool alone: split && width < 700
    readonly property real listWidth: alone ? 0 : split ? Math.max(300, Math.min(420, width * .32)) : width

    // The list is replaced as a whole, so put it back where it was.
    function listY() { return list.contentY - list.originY }
    function setListY(y) {
        list.forceLayout()
        if (y <= 0) list.positionViewAtBeginning()
        else list.contentY = list.originY + Math.max(0, Math.min(y, list.contentHeight - list.height))
    }
    function takeFocus() { rest.forceActiveFocus() }
    function follow() { Qt.callLater(() => list.positionViewAtIndex(win.current, ListView.Contain)) }
    onSplitChanged: if (win.current >= 0) follow()

    Item { id: rest }

    ColumnLayout {
        id: column
        visible: !page.alone
        width: page.listWidth
        height: page.height
        spacing: 10

        Field {
            id: searchField
            Layout.fillWidth: true
            Layout.maximumWidth: 720
            Layout.topMargin: 14
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            implicitHeight: 40
            leftPadding: 42
            rightPadding: 52
            placeholderText: win.aiSearch ? qsTr("Describe the email you want") : qsTr("Search mail")
            background: Rectangle { radius: 20; color: win.veil(searchField.activeFocus ? .11 : .07); border.width: searchField.activeFocus ? 2 : 0; border.color: theme.accent }
            onAccepted: { win.runSearch(text.trim()); page.takeFocus() }
            Keys.onEscapePressed: { win.clearSearch(); page.takeFocus() }
            Keys.onTabPressed: if (win.account.ai.on) win.aiSearch = !win.aiSearch
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 19; color: win.soft }
            IconBtn {
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                size: 32
                visible: win.account.ai.on
                icon: "auto_awesome"
                on: win.aiSearch
                filled: on
                tip: win.aiSearch ? qsTr("AI search is on") : qsTr("Search with AI")
                onClicked: { win.aiSearch = !win.aiSearch; searchField.forceActiveFocus() }
            }
        }

        RowLayout {
            Layout.leftMargin: 22
            Layout.rightMargin: 14
            visible: win.query !== ""
            Text { Layout.fillWidth: true; text: win.listLoading ? (win.queryIsAi ? qsTr("AI is looking…") : qsTr("Searching…")) : qsTr("%n found", "", win.threads.length); color: win.soft; font.pixelSize: 13 }
            Btn { text: qsTr("Clear"); quiet: true; onClicked: win.clearSearch() }
        }

        Text {
            visible: win.folder === "snoozed" && !win.query
            Layout.fillWidth: true
            Layout.leftMargin: 22
            Layout.rightMargin: 14
            text: qsTr("Kept on this computer. Gmail and your phone don't know about these.")
            color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            clip: true
            model: win.threads
            currentIndex: win.current
            boundsBehavior: Flickable.StopAtBounds
            bottomMargin: 12
            footer: Item {
                readonly property bool shown: list.count > 0 && !win.more && !win.query && win.folder === "inbox" && win.tucked > 0
                width: list.width
                height: shown ? 48 : 0
                Text {
                    anchors.centerIn: parent
                    visible: parent.shown
                    text: qsTr("%n more hidden by tags", "", win.tucked)
                    color: moreHover.hovered ? win.ink : win.soft; font.pixelSize: 13
                    Accessible.role: Accessible.Button
                    Accessible.name: text
                    HoverHandler { id: moreHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.openSettings() }
                }
            }
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            onAtYEndChanged: if (atYEnd && contentHeight > height) win.loadMore()

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool chosen: index === win.current
                readonly property bool wide: !page.split
                readonly property var tag: win.tagOf(modelData.tag, win.tags)
                readonly property string day: dayOf(modelData, translator.language)
                function dayOf(t, language) { return win.query ? "" : t.back ? win.backName(t.back) : win.folder === "snoozed" ? (t.kind === "reply" ? qsTr("Waiting for a reply") : qsTr("Snoozed")) : win.dayGroup(t.date, language) }
                readonly property bool heads: day !== "" && (index === 0 || !win.threads[index - 1] || dayOf(win.threads[index - 1], translator.language) !== day)
                width: list.width
                height: body.height + (heads ? 34 : 0)

                Text {
                    visible: row.heads
                    x: 14; y: 12
                    text: row.day
                    color: win.soft
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    id: body
                    y: row.heads ? 34 : 0
                    width: parent.width
                    height: row.wide ? 42 : 58
                    radius: 14
                    color: row.chosen ? win.veil(.12) : rowHover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: row.modelData.people.join(", ") + ", " + row.modelData.subject

                    Text {
                        id: who
                        x: 14
                        y: row.wide ? (parent.height - height) / 2 : 9
                        width: row.wide ? Math.min(220, parent.width * .24) : parent.width - 28 - when.implicitWidth - 10
                        text: row.modelData.people.join(", ") + (row.modelData.count > 1 ? "  " + row.modelData.count : "")
                        textFormat: Text.PlainText
                        color: row.modelData.unread ? win.ink : win.soft
                        font.pixelSize: 14
                        font.weight: row.modelData.unread ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    Text {
                        x: row.wide ? who.x + who.width + 16 : 14
                        y: row.wide ? (parent.height - height) / 2 : 31
                        width: (row.wide ? side.x - 16 : parent.width - 14 - (label.visible ? label.implicitWidth + 10 : 0)) - x
                        text: row.modelData.subject
                        textFormat: Text.PlainText
                        color: row.modelData.unread && row.wide ? win.ink : win.soft
                        font.pixelSize: row.wide ? 14 : 13
                        elide: Text.ElideRight
                    }
                    Item { id: side; x: parent.width - 14 - (row.wide ? 176 : 0) }
                    Text {
                        id: label
                        visible: !!row.tag && win.folder !== "snoozed" && !(row.wide && rowHover.hovered)
                        x: row.wide ? side.x : parent.width - 14 - implicitWidth
                        y: row.wide ? (parent.height - height) / 2 : 32
                        width: row.wide ? 100 : Math.ceil(implicitWidth)
                        text: row.tag ? row.tag.name : ""
                        textFormat: Text.PlainText
                        color: row.tag ? win.tint(row.tag.color) : win.soft
                        font.pixelSize: 12
                        elide: row.wide ? Text.ElideRight : Text.ElideNone
                    }
                    Row {
                        id: when
                        visible: !rowHover.hovered || !row.wide
                        anchors { right: parent.right; rightMargin: 14 }
                        y: row.wide ? (parent.height - height) / 2 : 10
                        spacing: 6
                        Icon { visible: row.modelData.attachment; name: "attach_file"; size: 14; color: win.soft; anchors.verticalCenter: parent.verticalCenter }
                        Icon { visible: row.modelData.starred; name: "star"; filled: true; size: 14; color: theme.accent; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: win.folder === "snoozed" && row.modelData.until ? win.longDate(row.modelData.until, translator.language) : win.shortDate(row.modelData.date, translator.language); color: win.soft; font.pixelSize: 12 }
                    }
                    HoverHandler { id: rowHover }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { page.takeFocus(); win.openAt(row.index) } }
                    Row {
                        visible: rowHover.hovered && row.wide
                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        IconBtn { size: 32; icon: "archive"; visible: win.inInbox; tip: qsTr("Archive"); onClicked: win.moveRow(row.index, "archive") }
                        IconBtn { size: 32; icon: "delete"; visible: win.folder !== "trash"; tip: qsTr("Delete"); onClicked: win.moveRow(row.index, "trash") }
                    }
                }
            }

            // Not an empty inbox, only a hidden one: what's in it, and a click to see it.
            Column {
                id: tucked
                objectName: "tucked"
                readonly property bool fits: win.folder === "inbox" && !win.query && win.tucked > 0 && !win.listLoading && !win.listProblem
                anchors.centerIn: parent
                width: Math.min(parent.width - 32, 460)
                spacing: 14
                visible: list.count === 0 && fits
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: win.ink; font.pixelSize: 17; font.weight: Font.DemiBold; text: qsTr("%n emails are hidden", "", win.tucked) }
                Text {
                    readonly property var on: win.tags.filter(t => t.shown).map(t => t.name)
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: win.soft; font.pixelSize: 14; lineHeight: 1.15
                    text: on.length ? qsTr("Your inbox only shows %1, and nothing in it has that tag. Click a tag to show it here.").arg(on.join(", ")) : qsTr("Every tag is turned off. Click one to show it here.")
                    textFormat: Text.PlainText
                }
                Flow {
                    anchors.horizontalCenter: parent.horizontalCenter
                    // As wide as one row of tags when they fit, so that they sit in the middle.
                    width: { let w = -6; for (let i = 0; i < pills.count; i++) { const p = pills.itemAt(i); w += 6 + (p ? p.width : 0) } return Math.min(parent.width, Math.ceil(Math.max(0, w))) }
                    spacing: 6
                    Repeater {
                        id: pills
                        model: win.hiddenTags
                        Rectangle {
                            id: pill
                            required property var modelData
                            width: pillRow.implicitWidth + 26
                            height: 32
                            radius: 16
                            color: win.veil(pillHover.hovered ? .15 : .07)
                            Accessible.role: Accessible.Button
                            Accessible.name: qsTr("Show %1").arg(modelData.name)
                            Accessible.onPressAction: win.showTag(modelData.id, true)
                            Row {
                                id: pillRow
                                anchors.centerIn: parent
                                spacing: 8
                                Rectangle { width: 8; height: 8; radius: 4; color: win.tint(pill.modelData.color); anchors.verticalCenter: parent.verticalCenter }
                                Text { text: pill.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13 }
                                Text { text: win.number(pill.modelData.total); color: win.soft; font.pixelSize: 13 }
                            }
                            HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.showTag(pill.modelData.id, true) }
                        }
                    }
                }
                Btn { objectName: "showAll"; anchors.horizontalCenter: parent.horizontalCenter; visible: win.hiddenTags.length > 0; text: qsTr("Show everything"); primary: true; onClicked: win.showHidden() }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 10
                visible: list.count === 0 && !tucked.fits
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: win.listLoading ? (win.queryIsAi ? "auto_awesome" : "progress_activity") : win.listProblem ? "cloud_off" : win.query ? "search_off" : "inbox"; size: 34; color: win.faint }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: win.soft
                    font.pixelSize: 14
                    text: win.listLoading ? (win.queryIsAi ? qsTr("AI is looking…") : qsTr("Loading…")) : win.listProblem ? win.listProblem : win.query ? (win.queryIsAi ? qsTr("Nothing fits that. Try describing it another way.") : qsTr("Nothing matches that search.")) : qsTr("Nothing here.")
                }
                Btn { anchors.horizontalCenter: parent.horizontalCenter; visible: !win.listLoading && win.listProblem !== ""; text: qsTr("Try again"); onClicked: win.loadList() }
            }
        }
    }

    Rectangle {
        visible: page.split
        x: page.alone ? 10 : page.listWidth
        width: page.width - x - 10
        y: 10
        height: page.height - 20
        radius: 20
        color: win.veil(.045)
        ReaderPane { id: readerPane; anchors.fill: parent; visible: !win.composing }
    }
}
