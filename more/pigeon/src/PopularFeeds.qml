import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Well-known feeds to follow with one click. Headlines load only for a feed that's opened.
ColumnLayout {
    id: picker
    objectName: "popularFeeds"
    property alias search: search
    property var feeds: []
    property var following: []
    property var own: []         // Followed feeds that aren't in the list. They stay until the page closes, to undo a click.
    property string topic: ""
    property int current: -1
    property string opened: ""
    property var heads: ({})     // address -> { posts } or { problem }
    property var busy: ({})
    readonly property bool korean: translator.language === "ko"
    readonly property var topics: ["world", "korea", "tech", "linux", "games", "science", "art", "sports", "videos"]
    readonly property var followed: following.reduce((all, f) => { all[f.url] = true; return all }, {})
    readonly property string typed: search.text.trim()
    readonly property bool address: /^(https?:\/\/\S+|[^\s\/]+\.[^\s\/.]{2,}(\/\S*)?)$/i.test(typed)
    readonly property var rows: filter(typed.toLowerCase(), translator.language)
    signal done()

    function label(id) {
        return id === "world" ? qsTr("World news") : id === "korea" ? qsTr("Korea") : id === "tech" ? qsTr("Tech") : id === "linux" ? qsTr("Linux")
            : id === "games" ? qsTr("Minecraft and games") : id === "science" ? qsTr("Science") : id === "art" ? qsTr("Art, animation and film")
            : id === "sports" ? qsTr("Sports") : id === "videos" ? qsTr("YouTube channels") : qsTr("Added by you")
    }
    function filter(words, language) {
        const all = own.concat(feeds)
        if (words) return all.filter(f => [f.name, f.about, f.aboutKo, f.url, label(f.topic), f.language === "ko" ? "korean 한국어" : ""].join(" ").toLowerCase().includes(words))
        return topic ? feeds.filter(f => f.topic === topic) : all
    }
    function take(now) {
        following = now
        const listed = feeds.concat(own).map(f => f.url)
        const more = now.filter(f => !listed.includes(f.url)).map(f => ({ topic: "own", name: f.name, language: "", url: f.url, about: f.url, aboutKo: f.url }))
        if (more.length) own = own.concat(more)
    }
    function start() {
        search.text = ""; topic = ""; opened = ""; current = -1; own = []
        win.ask("pick.popular", {}, (r, e) => { if (e) win.toast(e); else { feeds = r.feeds; take(r.following) } })
    }
    function wait(url, on) { const b = Object.assign({}, busy); if (on) b[url] = true; else delete b[url]; busy = b }
    function toggle(feed) {
        if (!feed || busy[feed.url]) return
        wait(feed.url, true)
        const answer = (r, e) => { wait(feed.url, false); if (e) win.toast(e); else take(r) }
        if (followed[feed.url]) win.ask("pick.unfollow", { url: feed.url }, answer)
        else win.ask("pick.follow", { url: feed.url, name: feed.name }, answer)
    }
    function followTyped() {
        const url = typed
        if (!address || busy[url]) return
        wait(url, true)
        win.ask("pick.follow", { url: url }, (r, e) => {
            wait(url, false)
            if (e) { win.toast(e); return }
            take(r)
            if (typed === url) { search.text = ""; topic = "" }
            win.toast(qsTr("Following %1").arg(r[r.length - 1].name))
        })
    }
    function look(index) {
        const feed = rows[index]
        if (!feed) return
        current = index
        opened = opened === feed.url ? "" : feed.url
        if (opened && feed.topic !== "own" && !(heads[feed.url] || {}).posts) {
            const url = feed.url
            const keep = found => { heads = Object.assign({}, heads, { [url]: found }) }
            keep({})
            win.ask("peek.peek", { url: url }, (r, e) => keep(e ? { problem: e } : { posts: r }))
        }
        Qt.callLater(() => list.positionViewAtIndex(current, ListView.Contain))
    }
    function step(n) {
        if (!rows.length) return
        current = Math.max(0, Math.min(rows.length - 1, current < 0 ? 0 : current + n))
        list.positionViewAtIndex(current, ListView.Contain)
    }
    function turn(n) { const all = [""].concat(topics); search.text = ""; topic = all[(all.indexOf(topic) + n + all.length) % all.length] }
    function back() { if (opened) opened = ""; else if (typed) search.text = ""; else done() }
    onTopicChanged: rewind()
    onTypedChanged: rewind()
    function rewind() { current = -1; Qt.callLater(() => list.positionViewAtBeginning()) }

    spacing: 10
    RowLayout {
        Layout.fillWidth: true
        Layout.margins: 14
        Layout.leftMargin: picker.following.length ? 12 : 22
        Layout.bottomMargin: 0
        spacing: 8
        IconBtn { visible: picker.following.length > 0; icon: "arrow_back"; tip: qsTr("Back to the news"); onClicked: picker.done() }
        Text { text: qsTr("Popular"); color: win.ink; font.pixelSize: 19; font.weight: Font.DemiBold }
        Item { Layout.fillWidth: true }
        Field {
            id: search
            objectName: "feedSearch"
            Layout.fillWidth: true
            Layout.minimumWidth: 140
            Layout.maximumWidth: 380
            placeholderText: qsTr("Search, or paste a site's address")
            Keys.onEscapePressed: { text = ""; win.letGo() }
            Keys.onDownPressed: { win.letGo(); picker.step(1) }
            onAccepted: if (picker.address) picker.followTyped(); else { win.letGo(); picker.step(1) }
        }
    }
    Text {
        visible: !picker.following.length
        Layout.fillWidth: true
        Layout.leftMargin: 22; Layout.rightMargin: 22
        text: qsTr("You don't follow anything yet. Pick a few, and their new posts show up here.")
        color: win.soft; font.pixelSize: 14; wrapMode: Text.Wrap
    }
    Flow {
        Layout.fillWidth: true
        Layout.leftMargin: 22; Layout.rightMargin: 22
        spacing: 6
        Repeater {
            model: [""].concat(picker.topics)
            Rectangle {
                id: pill
                required property string modelData
                readonly property bool on: picker.topic === modelData && !picker.typed
                width: name.implicitWidth + 24
                height: 30
                radius: 15
                color: on ? theme.accent : win.veil(over.hovered ? .15 : .08)
                Accessible.role: Accessible.Button
                Accessible.name: name.text
                Accessible.onPressAction: pick()
                function pick() { win.letGo(); search.text = ""; picker.topic = modelData }
                Text { id: name; anchors.centerIn: parent; text: pill.modelData ? picker.label(pill.modelData) : qsTr("All"); color: pill.on ? theme.accentForeground : win.ink; font.pixelSize: 13 }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: pill.pick() }
            }
        }
    }
    Btn {
        visible: picker.address
        enabled: !picker.busy[picker.typed]
        Layout.leftMargin: 22
        Layout.maximumWidth: picker.width - 44
        clip: true
        icon: "add"; primary: true
        text: qsTr("Follow %1").arg(picker.typed.replace(/^https?:\/\//i, ""))
        onClicked: picker.followTyped()
    }
    ListView {
        id: list
        objectName: "feedList"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        bottomMargin: 12
        model: picker.rows
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool titled: (!picker.topic || picker.typed !== "") && (index === 0 || !picker.rows[index - 1] || picker.rows[index - 1].topic !== modelData.topic)
            readonly property bool on: !!picker.followed[modelData.url]
            readonly property bool isOpen: picker.opened === modelData.url && modelData.topic !== "own"
            readonly property var found: picker.heads[modelData.url] || ({})
            width: list.width
            height: box.y + box.height
            Text { visible: row.titled; x: 14; y: 12; text: picker.label(row.modelData.topic); color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
            Rectangle {
                id: box
                y: row.titled ? 34 : 0
                width: parent.width
                height: 58 + (row.isOpen ? posts.height + 12 : 0)
                radius: 14
                color: row.index === picker.current || row.isOpen ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: row.modelData.name + ", " + about.text + (row.on ? ", " + follow.text : "")
                Item {
                    width: parent.width
                    height: 58
                    Text { id: title; x: 14; y: 9; width: Math.min(implicitWidth, follow.x - 28 - (language.visible ? language.width + 8 : 0)); text: row.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Text { id: language; visible: text !== ""; anchors { left: title.right; leftMargin: 8; baseline: title.baseline } text: row.modelData.language === "ko" ? "한국어" : row.modelData.language === "en" ? "English" : ""; color: win.soft; font.pixelSize: 12 }
                    Text { id: about; x: 14; y: 31; width: follow.x - 28; text: picker.korean ? row.modelData.aboutKo : row.modelData.about; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { win.letGo(); picker.look(row.index) } }
                }
                Btn {
                    id: follow
                    anchors { right: parent.right; rightMargin: 12 }
                    y: 12
                    enabled: !picker.busy[row.modelData.url]
                    icon: row.on ? "check" : "add"
                    text: row.on ? qsTr("Following") : qsTr("Follow")
                    onClicked: { win.letGo(); picker.toggle(row.modelData) }
                }
                Column {
                    id: posts
                    visible: row.isOpen
                    x: 14; y: 58
                    width: parent.width - 28
                    spacing: 6
                    Text { visible: !row.found.posts || !row.found.posts.length; width: parent.width; text: row.found.problem || (row.found.posts ? qsTr("Nothing here.") : qsTr("Loading…")); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap }
                    Repeater {
                        model: row.isOpen && row.found.posts ? row.found.posts : []
                        Item {
                            id: post
                            required property var modelData
                            width: posts.width
                            height: 18
                            Text { width: parent.width - date.width - 12; text: post.modelData.title; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13; elide: Text.ElideRight }
                            Text { id: date; anchors.right: parent.right; text: post.modelData.date ? win.shortDate(post.modelData.date, translator.language) : ""; color: win.soft; font.pixelSize: 12 }
                        }
                    }
                }
            }
        }
        Text { anchors.centerIn: parent; visible: list.count === 0 && picker.feeds.length > 0 && !picker.address; text: qsTr("No feed here matches that."); color: win.soft; font.pixelSize: 14 }
    }
}
