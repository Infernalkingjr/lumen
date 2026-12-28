import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// The newest posts from the feeds the user follows. Only their words: no pictures, nothing loads by itself.
Item {
    id: page
    objectName: "newsPage"
    property var posts: []
    property var feeds: []
    property var problems: []
    property bool loading: false
    property int current: -1
    property var open: null
    property var read: ({})
    property bool browsing: false    // Picking feeds to follow. Also what shows when nothing is followed.
    property bool again: false
    property alias picker: picker
    readonly property int unread: posts.filter(p => p.new).length
    readonly property bool split: !!open
    readonly property bool alone: split && width < 700
    readonly property real listWidth: alone ? 0 : split ? Math.max(300, Math.min(420, width * .36)) : width

    function take(r) {
        const y = list.contentY - list.originY
        // Something opened while the feeds were loading stays read.
        posts = r.posts.map(p => read[p.id] ? Object.assign({}, p, { new: false }) : p)
        feeds = r.feeds; problems = r.problems
        current = open ? posts.findIndex(p => p.id === open.id) : -1
        list.forceLayout()
        list.contentY = list.originY + Math.max(0, Math.min(y, list.contentHeight - list.height))
    }
    function start() { win.ask("feeds.saved_posts", {}, (r, e) => { if (e) return; take(r); if (feeds.length) load(); else if (visible) browse() }) }
    function browse() { if (browsing) return; open = null; browsing = true; picker.start() }
    function leave() { if (!browsing) return; browsing = false; start() }
    function load() {
        if (loading) { again = true; return }
        loading = true
        win.ask("feeds.posts", {}, (r, e) => { loading = false; if (e) win.toast(e); else take(r); if (again) { again = false; load() } })
    }
    function seen(ids) {
        if (!ids.length) return
        for (const id of ids) read[id] = true
        const y = list.contentY
        posts = posts.map(p => read[p.id] && p.new ? Object.assign({}, p, { new: false }) : p)
        list.forceLayout(); list.contentY = y
        win.ask("feeds.seen_posts", { ids: ids })
    }
    function show(index) {
        if (index < 0 || index >= posts.length) return
        current = index
        open = posts[index]
        scroll.contentY = 0
        if (open.new) seen([open.id])
        Qt.callLater(() => list.positionViewAtIndex(current, ListView.Contain))
    }
    function step(n) { if (browsing) picker.step(n); else show(current < 0 ? 0 : current + n) }
    function press() { if (browsing) picker.look(Math.max(0, picker.current)); else if (open) visit(); else show(Math.max(0, current)) }
    function close() { if (browsing) picker.back(); else open = null }
    function visit() { if (open && open.url) core.openLink(open.url) }
    onVisibleChanged: if (visible) start(); else browsing = false

    PopularFeeds {
        id: picker
        visible: page.browsing
        anchors.fill: parent
        // With nothing followed there's no news to go back to.
        onDone: if (following.length) page.leave()
    }

    ColumnLayout {
        visible: !page.alone && !page.browsing
        width: page.listWidth
        height: page.height
        spacing: 10
        RowLayout {
            Layout.margins: 14
            Layout.leftMargin: 22
            Layout.bottomMargin: 0
            spacing: 4
            Text { Layout.fillWidth: true; text: qsTr("News"); color: win.ink; font.pixelSize: 19; font.weight: Font.DemiBold }
            IconBtn { visible: page.unread > 0; icon: "done_all"; tip: qsTr("Mark all as read"); onClicked: page.seen(page.posts.filter(p => p.new).map(p => p.id)) }
            IconBtn { icon: "add"; tip: qsTr("Popular feeds"); onClicked: page.browse() }
        }
        Text {
            visible: page.problems.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: 22; Layout.rightMargin: 22
            text: page.problems.length === 1 ? translator.say(page.problems[0].problem, translator.language) : qsTr("%n feeds didn't answer.", "", page.problems.length)
            textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap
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
            model: page.posts
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property string day: modelData.date ? win.dayGroup(modelData.date, translator.language) : ""
                readonly property bool heads: day !== "" && (index === 0 || !page.posts[index - 1] || !page.posts[index - 1].date || win.dayGroup(page.posts[index - 1].date, translator.language) !== day)
                width: list.width
                height: 58 + (heads ? 34 : 0)
                Text { visible: row.heads; x: 14; y: 12; text: row.day; color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle {
                    y: row.heads ? 34 : 0
                    width: parent.width
                    height: 58
                    radius: 14
                    color: row.index === page.current && page.split ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: row.modelData.title + ", " + row.modelData.feed
                    Text { x: 14; y: 9; width: parent.width - 28; text: row.modelData.title; textFormat: Text.PlainText; color: row.modelData.new ? win.ink : win.soft; font.pixelSize: 14; font.weight: row.modelData.new ? Font.DemiBold : Font.Normal; elide: Text.ElideRight }
                    Text { x: 14; y: 31; width: parent.width - 28 - time.width - 10; text: row.modelData.feed + (page.split || !row.modelData.text ? "" : "  ·  " + row.modelData.text); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                    Text { id: time; anchors { right: parent.right; rightMargin: 14 } y: 32; text: row.modelData.date ? win.shortDate(row.modelData.date, translator.language) : ""; color: win.soft; font.pixelSize: 12 }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { win.letGo(); page.show(row.index) } }
                }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 12
                visible: list.count === 0
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "rss_feed"; size: 34; color: win.faint }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: win.soft; font.pixelSize: 14; text: page.loading ? qsTr("Loading…") : qsTr("Nothing here.") }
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
        ColumnLayout {
            anchors.fill: parent
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 10
                IconBtn { icon: "close"; tip: qsTr("Close"); onClicked: page.close() }
                Item { Layout.fillWidth: true }
                Btn { visible: !!page.open && page.open.url !== ""; text: qsTr("Open in browser"); icon: "open_in_new"; onClicked: page.visit() }
            }
            Flickable {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 20
                Layout.rightMargin: 8
                Layout.bottomMargin: 14
                clip: true
                contentHeight: words.height + 20
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                Column {
                    id: words
                    width: Math.min(scroll.width - 16, 680)
                    spacing: 8
                    Text { width: parent.width; text: page.open ? page.open.title : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 19; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
                    Text { width: parent.width; text: page.open ? page.open.feed + (page.open.date ? "  ·  " + win.longDate(page.open.date, translator.language) : "") : ""; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                    TextEdit {
                        width: parent.width
                        topPadding: 8
                        text: page.open ? (page.open.body || page.open.text || "").replace(/\n/g, "\n\n") || qsTr("This feed only gives titles. Open it in the browser to read it.") : ""
                        textFormat: TextEdit.PlainText
                        readOnly: true; selectByMouse: true; selectionColor: theme.accent
                        color: win.ink; font.pixelSize: 15; wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}
