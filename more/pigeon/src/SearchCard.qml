import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// One box that finds an email, event, task, note or file from any page.
Popup {
    id: card
    objectName: "searchCard"
    // What this computer knows and what Google knows come separately: { text, places, problems }
    property var near: null
    property var far: null
    property string asked: ""        // The words being looked for now
    property bool nearBusy: false
    property bool farBusy: false
    property string chosen: ""       // The chosen row's key. It stays chosen when more rows come in.
    property bool picked: false      // Chosen with a click or an arrow key, so nothing else may open instead.
    property bool eager: false       // Enter or a click came before there was anything to open.
    readonly property var order: ["To-do", "Calendar", "Mail", "Life notes", "Files"]
    readonly property var names: ({ "To-do": qsTr("To-do"), "Calendar": qsTr("Calendar"), "Mail": qsTr("Mail"), "Life notes": qsTr("Life notes"), "Files": qsTr("Files") })
    readonly property var icons: ({ "To-do": "checklist", "Calendar": "event", "Mail": "mail", "Life notes": "person_book", "Files": "description" })
    readonly property var answers: [near, far].filter(a => !!a)
    readonly property bool nearDone: !!near && near.text === asked
    readonly property bool farWanted: asked.length >= 3
    readonly property bool farDone: !farWanted || !!far && far.text === asked
    readonly property var rows: {
        const out = []
        for (const name of order)
            for (const a of answers)
                for (const p of a.places.filter(p => p.name === name))
                    p.found.forEach((r, i) => out.push({ place: name, head: i === 0 ? names[name] : "", key: name + "|" + r.id + "|" + r.title, row: r }))
        return out
    }
    readonly property var problems: {
        const out = []
        for (const a of answers) for (const p of a.problems) { const t = names[p.name] ? names[p.name] + ": " + translator.say(p.problem) : translator.say(p.problem); if (out.indexOf(t) < 0) out.push(t) }
        return out
    }
    readonly property int rowHeight: 40
    readonly property int headHeight: 30

    modal: true
    focus: true
    parent: Overlay.overlay
    x: Math.round((win.width - width) / 2)
    y: Math.round(Math.min(90, win.height * .1))
    width: Math.min(620, win.width - 40)
    padding: 14
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { color: win.sheet; radius: 22 }
    Overlay.modal: Rectangle { color: "#80000000" }

    onOpened: { field.forceActiveFocus(); field.selectAll(); look() }
    onClosed: { eager = false; nearTimer.stop(); farTimer.stop() }
    onRowsChanged: {
        // A picked row can be gone until its own side has answered. If it's still gone then, nothing opens.
        if (at() < 0 && !(picked && !current(chosen))) {
            if (picked) { picked = false; eager = false }
            const first = rows.find(r => current(r.key))
            chosen = first ? first.key : ""
        }
        list.forceLayout()
        if (at() >= 0) list.positionViewAtIndex(at(), ListView.Contain)
        if (eager) press()
    }
    // Worked out when asked, since a property might not have caught up with new rows yet.
    function at() { return rows.findIndex(r => r.key === chosen) }
    function answered(answer) { return !!answer && answer.text === asked }
    // Whether the side a row comes from has answered the words that are there now.
    function current(key) { return ["Mail", "Calendar"].indexOf(key.split("|")[0]) >= 0 ? !farWanted || answered(far) : answered(near) }
    function pick(key) { chosen = key; picked = true; press() }

    function toggle() { if (visible) close(); else open() }
    // New words. The old rows stay in sight until there are new ones, but can't be opened any more.
    function look() {
        asked = field.text.trim(); eager = false; picked = false; chosen = ""
        nearTimer.stop(); farTimer.stop()
        if (asked.length < 2) { near = null; far = null; return }
        nearTimer.restart()
        if (farWanted) farTimer.restart(); else far = null
    }
    // One question at a time to each side. When the words changed meanwhile, the newest are asked next.
    function askNear() {
        if (nearBusy) return
        const text = asked
        nearBusy = true
        win.ask("look.near", { text: text }, (r, e) => {
            nearBusy = false
            if (text !== asked) { if (visible && asked.length >= 2 && !nearTimer.running) askNear(); return }
            if (!answered(far)) far = null
            near = { text: text, places: r ? r.places : [], problems: r ? r.problems : [{ name: "", problem: e }] }
            settle()
        })
    }
    function askFar() {
        if (farBusy) return
        const text = asked
        farBusy = true
        win.ask("lookfar.far", { text: text }, (r, e) => {
            farBusy = false
            if (text !== asked) { if (visible && farWanted && !farTimer.running) askFar(); return }
            if (!answered(near)) near = null
            far = { text: text, places: r ? r.places : [], problems: r ? r.problems : [{ name: "", problem: e }] }
            settle()
        })
    }
    function settle() { if (answered(near) && (!farWanted || answered(far))) eager = false }
    function step(n) {
        eager = false
        if (!rows.length) return
        const now = at()
        chosen = rows[Math.max(0, Math.min(rows.length - 1, now < 0 ? 0 : now + n))].key
        picked = true
        list.positionViewAtIndex(at(), ListView.Contain)
    }
    function press() {
        const row = rows[at()]
        // Only what belongs to the words that are there now.
        if (row && current(row.key)) { show(row); return }
        if (asked.length < 2 || answered(near) && (!farWanted || answered(far))) return
        eager = true
        if (nearTimer.running) { nearTimer.stop(); askNear() }
        if (farTimer.running) { farTimer.stop(); askFar() }
    }
    function show(found) {
        const place = found.place, id = found.row.id, path = found.row.path
        close()
        win.letGo()
        if (place === "Mail") win.openThreadById(id)
        else if (place === "To-do") win.openPage(["todo", id])
        else if (place === "Life notes") { win.view = "life"; lifePage.show(id) }
        else if (place === "Calendar") { win.view = "calendar"; win.day = win.midnight(dayOf(id)) }
        else if (path) core.openFile(path)
    }
    function dayOf(id) { return new Date(id.slice(id.lastIndexOf("|") + 1)) }
    function detail(found, language) {
        const day = d => win.say(d, d.getFullYear() === win.now.getFullYear() ? "ddd d MMM" : "d MMM yyyy", language)
        if (found.place === "Calendar") return day(dayOf(found.row.id)) + (found.row.allDay ? "" : ", " + win.time(dayOf(found.row.id)))
        // Mail and notes end in a date such as 2026-12-24.
        return found.place === "Files" ? found.row.detail : found.row.detail.replace(/\b\d{4}-\d{2}-\d{2}$/, d => day(new Date(d + "T00:00")))
    }

    Timer { id: nearTimer; interval: 150; onTriggered: card.askNear() }
    Timer { id: farTimer; interval: 500; onTriggered: card.askFar() }

    contentItem: ColumnLayout {
        spacing: 8
        Field {
            id: field
            objectName: "searchField"
            Layout.fillWidth: true
            implicitHeight: 42
            leftPadding: 42
            font.pixelSize: 15
            placeholderText: qsTr("Search everything")
            background: Rectangle { radius: 21; color: win.veil(.09) }
            onTextEdited: if (text.trim() !== card.asked) card.look()
            onAccepted: card.press()
            Keys.onUpPressed: card.step(-1)
            Keys.onDownPressed: card.step(1)
            // The text box may take this for itself, to delete to the end of the line.
            Keys.onPressed: event => { if (event.key === Qt.Key_K && event.modifiers === Qt.ControlModifier) { event.accepted = true; card.close() } }
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 19; color: win.soft }
        }
        ListView {
            id: list
            objectName: "searchRows"
            visible: card.rows.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(card.rows.reduce((sum, r) => sum + card.rowHeight + (r.head ? card.headHeight : 0), 0), win.height - card.y * 2 - 120)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: card.rows
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property string detail: card.detail(modelData, translator.language)
                width: list.width
                height: box.y + box.height
                Text { visible: row.modelData.head !== ""; x: 14; y: 9; text: row.modelData.head; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle {
                    id: box
                    y: row.modelData.head ? card.headHeight : 0
                    width: parent.width
                    height: card.rowHeight
                    radius: 12
                    color: row.modelData.key === card.chosen ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: [title.text, row.detail].filter(x => x).join(", ")
                    Accessible.selected: row.modelData.key === card.chosen
                    Accessible.onPressAction: card.pick(row.modelData.key)
                    Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: card.icons[row.modelData.place]; size: 18; color: win.soft }
                    Text {
                        id: title
                        x: 44; anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width - 44 - 14 - (more.visible ? more.width + 14 : 0))
                        text: row.modelData.place === "Life notes" ? lifePage.plain(row.modelData.row.title) : row.modelData.row.title
                        textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight; maximumLineCount: 1
                    }
                    Text {
                        id: more
                        visible: text !== ""
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        width: Math.min(implicitWidth, parent.width * .42)
                        text: row.detail
                        textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight; maximumLineCount: 1
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: card.pick(row.modelData.key) }
                }
            }
        }
        Text { visible: card.asked.length >= 2 && card.nearDone && card.farDone && !card.rows.length; Layout.leftMargin: 14; Layout.bottomMargin: 4; text: qsTr("Nothing matches that."); color: win.soft; font.pixelSize: 14 }
        Repeater {
            model: card.problems
            Text { required property string modelData; Layout.fillWidth: true; Layout.leftMargin: 14; Layout.rightMargin: 14; Layout.bottomMargin: 4; text: modelData; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
        }
        Text { objectName: "searchWaiting"; visible: card.farWanted && !card.farDone; Layout.leftMargin: 14; Layout.bottomMargin: 4; text: qsTr("Looking in mail and calendar"); color: win.soft; font.pixelSize: 13 }
    }
}
