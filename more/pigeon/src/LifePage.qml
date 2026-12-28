import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// The Life notes: people and topics on the left, everything about one on the right.
Item {
    id: page
    objectName: "lifePage"
    property var people: []
    property var soon: []
    property var found: []
    property string query: ""
    property var open: null
    property string problem: ""
    property bool loading: false
    property string editing: ""
    property int token: 0
    readonly property alias search: searchField
    readonly property bool split: !!open
    readonly property real listWidth: split ? Math.max(300, Math.min(400, width * .36)) : width
    readonly property var rows: {
        if (query) return found.map(f => ({ name: f.name, kind: f.kind, text: f.text, date: f.date, head: "" }))
        const all = soon.map(s => ({ name: s.name, text: s.text, date: s.date, group: qsTr("Coming up") }))
            .concat(people.map(p => ({ name: p.name, text: [p.relation, p.aliases].filter(x => x).join(", "), kind: p.kind, count: p.count, group: p.kind === "person" ? qsTr("People") : qsTr("Topics") })))
        return all.map((r, i) => Object.assign({ head: i === 0 || all[i - 1].group !== r.group ? r.group : "" }, r))
    }

    // [[games]] in a note is a link to a topic.
    function plain(text) { return text.replace(/\[\[(.+?)\]\]/g, "$1") }
    function load() {
        if (loading) return
        loading = true
        win.ask("life.list", {}, (r, e) => { loading = false; problem = e; if (!e) people = r })
        win.ask("life.soon", {}, (r, e) => { if (!e) soon = r.slice(0, 3) })
        if (query) find(query)
    }
    function find(text) {
        const mine = ++token
        query = text
        if (!text) { found = []; return }
        win.ask("life.search", { text: text }, (r, e) => { if (mine !== token) return; if (e) win.toast(e); else found = r })
    }
    function show(name) {
        editing = ""
        win.ask("life.show", { name: name }, (r, e) => { if (e) win.toast(e); else open = r })
    }
    function close() { if (open) { open = null; editing = "" } else { searchField.text = ""; find("") } }
    function took(r, e, words) {
        if (e) { win.toast(e); return }
        editing = ""
        if (r && r.name) open = r
        win.toast(words, () => win.ask("life.undo", {}, (r2, e2) => { if (e2) win.toast(e2); if (open) show(open.name); load() }))
        load()
    }
    function add(name, fact) {
        if (!name.trim() || !fact.trim()) return
        win.ask("life.add", { name: name, fact: fact }, (r, e) => { took(null, e, r ? r.said : ""); if (!e) show(name) })
    }
    function fix(old, fresh) {
        if (fresh.trim() === old || !fresh.trim()) { editing = ""; return }
        win.ask("life.fix", { name: open.name, old: old, "new": fresh }, (r, e) => took(r, e, qsTr("Fixed.")))
    }
    function forget(text) { win.ask("life.forget", { name: open.name, text: text }, (r, e) => took(r, e, qsTr("Removed."))) }
    onVisibleChanged: if (visible) load()

    Timer { id: typed; interval: 220; onTriggered: page.find(searchField.text.trim()) }

    ColumnLayout {
        width: page.listWidth
        height: page.height
        spacing: 10
        Field {
            id: searchField
            Layout.fillWidth: true
            Layout.maximumWidth: 720
            Layout.margins: 14
            Layout.bottomMargin: 0
            implicitHeight: 40
            leftPadding: 42
            placeholderText: qsTr("Search people and facts")
            background: Rectangle { radius: 20; color: win.veil(searchField.activeFocus ? .11 : .07); border.width: searchField.activeFocus ? 2 : 0; border.color: theme.accent }
            onTextEdited: typed.restart()
            onAccepted: { typed.stop(); page.find(text.trim()); win.letGo() }
            Keys.onEscapePressed: { typed.stop(); text = ""; page.find(""); win.letGo() }
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 19; color: win.soft }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            bottomMargin: 12
            model: page.rows
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Item {
                id: row
                required property var modelData
                readonly property bool chosen: !!page.open && page.open.name === modelData.name
                // A fact needs room for its words; a name doesn't.
                readonly property bool tall: page.query !== "" && page.split
                width: list.width
                height: body.height + (modelData.head ? 34 : 0)
                Text { visible: !!row.modelData.head; x: 14; y: 12; text: row.modelData.head; color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle {
                    id: body
                    y: row.modelData.head ? 34 : 0
                    width: parent.width
                    height: row.tall ? 58 : 42
                    radius: 14
                    color: row.chosen ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: row.modelData.name + ", " + row.modelData.text
                    Text {
                        id: who
                        x: 14; y: row.tall ? 9 : (parent.height - height) / 2
                        width: row.tall ? parent.width - 28 : Math.min(200, parent.width * .4)
                        text: row.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight
                    }
                    Text {
                        x: row.tall ? 14 : who.x + who.width + 16; y: row.tall ? 31 : (parent.height - height) / 2
                        width: (row.tall ? parent.width - 14 : side.x - 10) - x
                        text: page.plain(row.modelData.text); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight
                    }
                    Text {
                        id: side
                        visible: !row.tall
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        text: row.modelData.date ? win.shortDate(row.modelData.date + "T00:00", translator.language) : win.number(row.modelData.count)
                        color: win.soft; font.pixelSize: 12
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { win.letGo(); page.show(row.modelData.name) } }
                }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 10
                visible: list.count === 0
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: page.query ? "search_off" : "person_book"; size: 34; color: win.faint }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: win.soft; font.pixelSize: 14
                    text: page.query ? qsTr("Nothing matches that search.") : page.loading ? qsTr("Loading…") : page.problem || qsTr("Nothing here.")
                }
            }
        }
        // Someone new, or a quick fact about anyone.
        RowLayout {
            visible: !page.split
            Layout.margins: 14
            Layout.topMargin: 0
            Layout.maximumWidth: 720
            spacing: 8
            Field { id: newName; objectName: "newName"; Layout.preferredWidth: 180; placeholderText: qsTr("Name"); onAccepted: newFact.forceActiveFocus(); Keys.onEscapePressed: win.letGo() }
            Field { id: newFact; Layout.fillWidth: true; placeholderText: qsTr("Something to remember"); onAccepted: page.addNew(); Keys.onEscapePressed: win.letGo() }
            Btn { text: qsTr("Save"); enabled: newName.text.trim() !== "" && newFact.text.trim() !== ""; onClicked: page.addNew() }
        }
    }
    function addNew() {
        if (!newName.text.trim() || !newFact.text.trim()) return
        add(newName.text.trim(), newFact.text.trim())
        newName.text = ""; newFact.text = ""; win.letGo()
    }

    Rectangle {
        visible: page.split
        x: page.listWidth
        width: page.width - x - 10
        y: 10
        height: page.height - 20
        radius: 20
        color: win.veil(.045)
        ColumnLayout {
            anchors { fill: parent; margins: 22 }
            spacing: 12
            RowLayout {
                Text { Layout.fillWidth: true; text: page.open ? page.open.name : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 22; font.weight: Font.DemiBold; elide: Text.ElideRight }
                IconBtn { icon: "close"; tip: qsTr("Close"); onClicked: { page.open = null; page.editing = "" } }
            }
            Flickable {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentHeight: about.height
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                Column {
                    id: about
                    width: scroll.width
                    spacing: 2
                    Repeater {
                        model: page.open ? Object.keys(page.open.fields) : []
                        Item {
                            id: detail
                            required property string modelData
                            width: about.width
                            height: Math.max(28, value.implicitHeight + 10)
                            Text { x: 10; y: 5; width: 120; text: detail.modelData; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 14; elide: Text.ElideRight }
                            Text { id: value; x: 140; y: 5; width: parent.width - 150; text: page.open ? page.open.fields[detail.modelData] || "" : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; wrapMode: Text.Wrap }
                        }
                    }
                    Item { width: 1; height: 10; visible: !!page.open && Object.keys(page.open.fields).length > 0 }
                    Repeater {
                        model: page.open ? page.open.facts : []
                        Rectangle {
                            id: fact
                            required property var modelData
                            readonly property bool changing: page.editing === modelData.text
                            width: about.width
                            height: changing ? 44 : Math.max(38, words.implicitHeight + 18)
                            radius: 12
                            color: factHover.hovered && !changing ? win.veil(.06) : "transparent"
                            Text { id: words; visible: !fact.changing; x: 10; y: 9; width: parent.width - 100; text: page.plain(fact.modelData.text); textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; wrapMode: Text.Wrap }
                            Text { visible: !factHover.hovered && !fact.changing && !!fact.modelData.date; anchors { right: parent.right; rightMargin: 10 } y: 10; text: fact.modelData.date ? win.shortDate(fact.modelData.date + "T00:00", translator.language) : ""; color: win.soft; font.pixelSize: 12 }
                            HoverHandler { id: factHover }
                            Row {
                                visible: factHover.hovered && !fact.changing
                                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                IconBtn { size: 32; icon: "edit"; tip: qsTr("Fix"); onClicked: { page.editing = fact.modelData.text; fixer.text = fact.modelData.text; fixer.forceActiveFocus() } }
                                IconBtn { size: 32; icon: "delete"; tip: qsTr("Delete"); onClicked: page.forget(fact.modelData.text) }
                            }
                            Field {
                                id: fixer
                                visible: fact.changing
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                onAccepted: { page.fix(fact.modelData.text, text); win.letGo() }
                                Keys.onEscapePressed: { page.editing = ""; win.letGo() }
                            }
                        }
                    }
                    Item { width: 1; height: 8 }
                    Field {
                        id: more
                        width: about.width
                        placeholderText: qsTr("Add a fact")
                        onAccepted: { page.add(page.open.name, text); text = ""; win.letGo() }
                        Keys.onEscapePressed: { text = ""; win.letGo() }
                    }
                    Text { visible: !!page.open && page.open.mentions.length > 0; topPadding: 16; bottomPadding: 6; leftPadding: 10; text: qsTr("Mentioned elsewhere"); color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Repeater {
                        model: page.open ? page.open.mentions : []
                        Rectangle {
                            id: mention
                            required property var modelData
                            width: about.width
                            height: said.implicitHeight + 18
                            radius: 12
                            color: mentionHover.hovered ? win.veil(.06) : "transparent"
                            Text { x: 10; y: 9; width: 120; text: mention.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight }
                            Text { id: said; x: 140; y: 9; width: parent.width - 150; text: page.plain(mention.modelData.text); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 14; wrapMode: Text.Wrap }
                            HoverHandler { id: mentionHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: page.show(mention.modelData.name) }
                        }
                    }
                }
            }
        }
    }
}
