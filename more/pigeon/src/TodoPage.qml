import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// The to-do list. The file is shared with the desktop widget and Relay, so this shows it again whenever it changes.
Item {
    id: page
    objectName: "todoPage"
    property var tasks: []
    property var lists: []
    property string problem: ""
    property bool loaded: false
    property string wanted: ""          // A task to open once the list is here.
    property string view: "today"       // today, upcoming, all, or "#" and a list's name
    property string fresh: ""           // A list that's named but has nothing in it yet.
    property string current: ""         // The chosen task's id
    property string openId: ""
    property bool showDone: false
    property int stepFocus: -1          // The step that gets the keyboard back once the list is read again.
    property var undos: []              // Numbers of the changes made here
    readonly property var open: tasks.find(t => t.id === openId) || null
    readonly property bool split: !!open
    readonly property bool alone: split && width < 760
    readonly property real listWidth: alone ? 0 : split ? Math.max(320, width * .5) : width
    readonly property string listName: view[0] === "#" ? view.slice(1) : ""
    readonly property var views: ["today", "upcoming", "all"].concat(lists.map(l => "#" + l.name), fresh && !lists.some(l => l.name.toLowerCase() === fresh.toLowerCase()) ? ["#" + fresh] : [])
    readonly property var rows: arrange(tasks, view, showDone, win.now)
    readonly property bool sortable: view === "all" || listName !== ""
    readonly property int dueNow: tasks.filter(t => ["late", "today"].indexOf(groupOf(t, win.now)) >= 0).length
    readonly property alias quick: quickField

    // Working things out --------------------------------------------------

    function groupOf(t, now) {
        if (t.done) return "done"
        if (!t.due) return "anytime"
        const today = win.key(now)
        if (t.due.slice(0, 10) < today || t.due.length > 10 && t.due < today + "T" + win.clock(now)) return "late"
        return t.due.slice(0, 10) === today ? "today" : "upcoming"
    }
    function when(a, b) { const x = a.due.length > 10 ? a.due : a.due + "~", y = b.due.length > 10 ? b.due : b.due + "~"; return x < y ? -1 : x > y ? 1 : 0 }
    function inView(t, where) { return where[0] !== "#" || t.list.toLowerCase() === where.slice(1).toLowerCase() }
    function arrange(all, where, withDone, now) {
        let found = [], head = () => ""
        if (where === "today") {
            found = all.filter(t => ["late", "today"].indexOf(groupOf(t, now)) >= 0).sort(when)
            head = t => groupOf(t, now) === "late" ? qsTr("Late") : qsTr("Today")
            found.sort((a, b) => (groupOf(a, now) === "late" ? 0 : 1) - (groupOf(b, now) === "late" ? 0 : 1))
        } else if (where === "upcoming") {
            found = all.filter(t => groupOf(t, now) === "upcoming").sort(when)
            head = t => dayName(t.due, now)
        } else {
            found = all.filter(t => !t.done && inView(t, where))
            if (withDone) found = found.concat(all.filter(t => t.done && inView(t, where)).sort((a, b) => a.doneAt < b.doneAt ? 1 : -1))
            head = t => t.done ? qsTr("Done") : ""
        }
        return found.map((t, i) => ({ task: t, head: head(t) && (i === 0 || head(found[i - 1]) !== head(t)) ? head(t) : "" }))
    }
    function dayName(due, now) {
        const d = new Date(due.slice(0, 10) + "T00:00"), ahead = Math.round((d - win.midnight(now)) / 86400000)
        return ahead === 0 ? qsTr("Today") : ahead === 1 ? qsTr("Tomorrow") : ahead === -1 ? qsTr("Yesterday")
            : win.say(d, d.getFullYear() === now.getFullYear() ? "ddd d MMM" : "d MMM yyyy", translator.language)
    }
    function dueText(due, now) { return due ? dayName(due, now) + (due.length > 10 ? ", " + win.time(new Date(due)) : "") : "" }
    function repeatText(r) {
        return !r ? "" : ({ daily: qsTr("every day"), weekdays: qsTr("weekdays"), weekly: qsTr("every week"), monthly: qsTr("every month"), yearly: qsTr("every year") })[r] || qsTr("every %1").arg(r)
    }
    function viewName(v) { return v === "today" ? qsTr("Today") : v === "upcoming" ? qsTr("Upcoming") : v === "all" ? qsTr("All") : v.slice(1) }
    function countIn(v) {
        return v === "today" ? dueNow : tasks.filter(t => !t.done && (v === "upcoming" ? groupOf(t, win.now) === "upcoming" : inView(t, v))).length
    }

    // Loading and changing ------------------------------------------------

    function load() {
        win.ask("todo.everything", {}, (r, e) => {
            problem = e || ""
            if (e) return
            const y = list.contentY - list.originY
            tasks = r.tasks; lists = r.lists; loaded = true
            if (fresh && lists.some(l => l.name.toLowerCase() === fresh.toLowerCase())) fresh = ""
            if (views.indexOf(view) < 0) view = "all"
            list.forceLayout()
            list.contentY = list.originY + Math.max(0, Math.min(y, list.contentHeight - list.height))
            core.watch(r.path)
            fill()
            if (wanted) { const id = wanted; wanted = ""; showTask(id) }
        })
    }
    // Everything that changes the list goes through here, so that it can all be undone.
    function change(what, args, done) {
        win.ask("todo." + what, args, (r, e) => {
            if (e) { win.toast(e); load(); return }
            if (r.undo) undos = undos.concat([r.undo]).slice(-60)
            load()
            if (done) done(r)
        })
    }
    function undo(number) {
        const last = number || undos[undos.length - 1]
        if (!last) return
        undos = undos.filter(n => n !== last)
        win.ask("todo.undo", { number: last }, (r, e) => { if (e) win.toast(e); else win.toast(qsTr("Undone.")); load() })
    }
    function tick(t, on) {
        change("tick", { id: t.id, on: on }, r => {
            if (!on) return
            win.toast(r.task.done ? qsTr("Done: %1").arg(t.text) : qsTr("Done. Next: %1").arg(dueText(r.task.due, win.now)), () => undo(r.undo))
        })
    }
    function remove(t) {
        const at = rows.findIndex(r => r.task.id === t.id), next = rows[at + 1] || rows[at - 1]
        change("remove", { ids: [t.id] }, r => win.toast(qsTr("Removed: %1").arg(t.text), () => undo(r.undo)))
        if (openId === t.id) openId = ""
        current = next ? next.task.id : ""
    }
    function edit(given) { if (open) change("edit", Object.assign({ id: open.id }, given)) }
    function clearDone() { change("clear", { name: listName }, r => win.toast(qsTr("%n finished tasks removed.", "", r.removed.length), () => undo(r.undo))) }
    // From an email, linked back to it. One task per conversation.
    function fromMail(subject, thread) {
        const there = tasks.find(t => t.mail === thread && !t.done)
        if (there) { win.toast(qsTr("That's already in your to-do list.")); return }
        change("add", { text: subject, mail: thread, quick: false }, r => win.toast(qsTr("Added to your to-do list."), () => undo(r.undo)))
    }

    // Adding ---------------------------------------------------------------

    property var read: null           // What the typed text means: { typed, text, due, repeat, list }
    property bool noDate: false       // The date was taken off again.
    readonly property var plan: {
        if (!read) return null
        const p = noDate ? { text: read.typed, due: "", repeat: "", list: read.list } : { text: read.text, due: read.due, repeat: read.repeat, list: read.list }
        if (noDate && read.list) p.text = p.text.split(" ").filter(w => w.toLowerCase() !== "#" + read.list.toLowerCase()).join(" ")
        if (!p.list) p.list = listName
        if (!p.due && !noDate && view === "today") p.due = win.key(win.now)
        return p
    }
    function understand(then) {
        const typed = quickField.text.trim()
        if (!typed) { read = null; noDate = false; return }
        win.ask("todo.understand", { text: typed }, (r, e) => {
            if (e) { win.toast(e); return }
            if (quickField.text.trim() !== typed) return
            read = Object.assign({ typed: typed }, r)
            if (then) then()
        })
    }
    function addNow() {
        if (!quickField.text.trim()) return
        if (!read || read.typed !== quickField.text.trim()) { understand(addNow); return }
        const p = plan
        quickField.text = ""; read = null; noDate = false
        change("add", { text: p.text, due: p.due, repeat: p.repeat, list: p.list, quick: false }, r => {
            current = r.task.id
            Qt.callLater(() => { const at = rows.findIndex(x => x.task.id === current); if (at >= 0) list.positionViewAtIndex(at, ListView.Contain) })
        })
    }

    // Moving around ---------------------------------------------------------

    readonly property int index: rows.findIndex(r => r.task.id === current)
    function step(n) {
        if (!rows.length) return
        const at = Math.max(0, Math.min(rows.length - 1, index < 0 ? 0 : index + n))
        current = rows[at].task.id
        if (split) openId = current
        list.positionViewAtIndex(at, ListView.Contain)
    }
    function turn(n) { pick(views[(views.indexOf(view) + n + views.length) % views.length]) }
    function pick(v) { view = v; current = ""; if (alone) openId = "" }
    function chosen() { return index >= 0 ? rows[index].task : null }
    function show(id) { win.letGo(); current = id; openId = id }
    function press() { const t = chosen(); if (t) show(t.id) }
    function rewrite() { press(); if (open) { title.forceActiveFocus(); title.selectAll() } }
    function close() { openId = "" }
    // Up or down one place among the tasks that are showing.
    function shift(n) {
        const to = index + n
        if (!sortable || index < 0 || to < 0 || to >= rows.length || rows[to].task.done || rows[index].task.done) return
        put(index, n > 0 ? to + 1 : to)
    }
    // before is a row: the task goes in front of it.
    function put(from, before) {
        const t = rows[from].task, open = rows.filter(r => !r.task.done)
        if (before === from || before === from + 1) return
        let next = before < open.length ? open[before].task.id : ""
        if (!next) {  // Right behind the last one that shows, wherever that is in the whole list.
            const at = tasks.findIndex(x => x.id === open[open.length - 1].task.id)
            next = at + 1 < tasks.length ? tasks[at + 1].id : ""
        }
        change("move", { id: t.id, before: next })
    }
    function showTask(id) { win.view = "todo"; const t = tasks.find(x => x.id === id); if (!t) return; if (!rows.some(r => r.task.id === id)) { view = "all"; if (t.done) showDone = true } show(id) }

    onVisibleChanged: if (visible) load()
    Connections { target: core; function onFileChanged() { page.load() } }

    // The list ---------------------------------------------------------------

    ColumnLayout {
        visible: !page.alone
        width: page.listWidth
        height: page.height
        spacing: 10
        Field {
            id: quickField
            objectName: "quickTask"
            Layout.fillWidth: true
            Layout.margins: 14
            Layout.bottomMargin: 0
            implicitHeight: 40
            leftPadding: 42
            placeholderText: page.listName ? qsTr("Add to %1").arg(page.listName) : qsTr("Add a task, such as: math homework friday 5pm")
            background: Rectangle { radius: 20; color: win.veil(quickField.activeFocus ? .11 : .07); border.width: quickField.activeFocus ? 2 : 0; border.color: theme.accent }
            onTextChanged: page.understand()
            onAccepted: page.addNow()
            Keys.onEscapePressed: { text = ""; win.letGo() }
            Keys.onDownPressed: { win.letGo(); page.step(page.index < 0 ? 0 : 1) }
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "add"; size: 20; color: win.soft }
        }
        // What was understood, before it's saved.
        Rectangle {
            id: preview
            objectName: "taskPreview"
            readonly property string words: !page.plan ? "" : [page.plan.text, page.dueText(page.plan.due, win.now), page.repeatText(page.plan.repeat), page.plan.list].filter(x => x).join(", ")
            visible: !!page.plan
            Layout.fillWidth: true
            Layout.leftMargin: 14; Layout.rightMargin: 14
            implicitHeight: 44
            radius: 14
            color: win.veil(.06)
            Accessible.role: Accessible.StaticText
            Accessible.name: words
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 6 }
                spacing: 8
                Text { Layout.fillWidth: true; text: page.plan ? page.plan.text : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight }
                Icon { visible: !!page.plan && page.plan.due !== ""; name: page.plan && page.plan.repeat ? "repeat" : "event"; size: 17; color: theme.accent }
                Text { visible: text !== ""; text: page.plan ? [page.dueText(page.plan.due, win.now), page.repeatText(page.plan.repeat)].filter(x => x).join(", ") : ""; color: win.ink; font.pixelSize: 13 }
                IconBtn { visible: !!page.plan && page.plan.due !== ""; size: 28; icon: "close"; tip: qsTr("No date"); onClicked: page.noDate = true }
                Text { visible: text !== ""; text: page.plan && page.plan.list ? "#" + page.plan.list : ""; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13 }
                Btn { text: qsTr("Add"); primary: true; implicitHeight: 32; onClicked: { page.addNow(); quickField.forceActiveFocus() } }
            }
        }
        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: 22; Layout.rightMargin: 22
            spacing: 6
            Repeater {
                model: page.views
                Rectangle {
                    id: pill
                    required property string modelData
                    readonly property bool on: page.view === modelData
                    readonly property int count: page.countIn(modelData)
                    width: name.width + (count ? amount.width + 6 : 0) + 24
                    height: 30
                    radius: 15
                    color: on ? theme.accent : win.veil(over.hovered ? .15 : .08)
                    Accessible.role: Accessible.Button
                    Accessible.name: name.text + (count ? ", " + count : "")
                    Accessible.onPressAction: page.pick(modelData)
                    Text { id: name; x: 12; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 180); elide: Text.ElideRight; text: page.viewName(pill.modelData); textFormat: Text.PlainText; color: pill.on ? theme.accentForeground : win.ink; font.pixelSize: 13 }
                    Text { id: amount; visible: pill.count > 0; anchors { left: name.right; leftMargin: 6; verticalCenter: parent.verticalCenter } text: pill.count; color: pill.on ? theme.accentForeground : win.soft; font.pixelSize: 12 }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { win.letGo(); page.pick(pill.modelData) } }
                }
            }
            IconBtn { visible: !naming.visible; size: 30; icon: "add"; tip: qsTr("New list"); onClicked: { naming.visible = true; naming.forceActiveFocus() } }
            Field {
                id: naming
                objectName: "newList"
                visible: false
                width: 160
                implicitHeight: 30
                placeholderText: qsTr("New list")
                onAccepted: { const n = text.trim().replace(/\s+/g, " ").slice(0, 60); text = ""; visible = false; win.letGo(); if (n) { const old = page.lists.find(l => l.name.toLowerCase() === n.toLowerCase()); if (!old) page.fresh = n; page.pick("#" + (old ? old.name : n)); quickField.forceActiveFocus() } }
                Keys.onEscapePressed: { text = ""; visible = false; win.letGo() }
                onActiveFocusChanged: if (!activeFocus && !text) visible = false
            }
        }
        ListView {
            id: list
            objectName: "taskList"
            property int dropAt: -1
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
                required property int index
                readonly property var task: modelData.task
                readonly property bool late: page.groupOf(task, win.now) === "late"
                readonly property int stepsDone: task.steps.filter(s => s.done).length
                // In its own list or day, that isn't said again.
                readonly property var facts: [page.view === "upcoming" ? (task.due.length > 10 ? win.time(new Date(task.due)) : "") : page.view === "today" && !late ? (task.due.length > 10 ? win.time(new Date(task.due)) : "") : page.dueText(task.due, win.now),
                    page.repeatText(task.repeat), page.listName ? "" : task.list, task.steps.length ? qsTr("%1 of %2 steps").arg(stepsDone).arg(task.steps.length) : ""].filter(x => x)
                width: list.width
                height: box.y + box.height
                z: grab.active ? 2 : 0
                Text { visible: row.modelData.head !== ""; x: 14; y: 12; text: row.modelData.head; color: row.late ? win.warn : win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle { visible: list.dropAt === row.index; y: box.y - 1; x: 14; width: parent.width - 28; height: 2; radius: 1; color: theme.accent }
                Rectangle { visible: list.dropAt === row.index + 1 && row.index === list.count - 1; y: box.y + box.height - 1; x: 14; width: parent.width - 28; height: 2; radius: 1; color: theme.accent }
                Rectangle {
                    id: box
                    y: row.modelData.head ? 34 : 0
                    width: parent.width
                    height: row.facts.length || row.task.notes || row.task.mail ? 58 : 44
                    radius: 14
                    opacity: grab.active ? .95 : 1
                    transform: Translate { y: grab.active ? grab.activeTranslation.y : 0 }
                    color: grab.active ? win.raised : row.task.id === page.current || row.task.id === page.openId ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: row.task.done
                    Accessible.name: [row.task.text].concat(row.facts).join(", ")
                    Accessible.onPressAction: page.tick(row.task, !row.task.done)
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: page.show(row.task.id) }
                    IconBtn {
                        x: 6; anchors.verticalCenter: parent.verticalCenter
                        icon: row.task.done ? "check_circle" : "radio_button_unchecked"; filled: row.task.done; ink: row.task.done ? theme.accent : win.soft
                        tip: row.task.done ? qsTr("Not done") : qsTr("Done")
                        onClicked: page.tick(row.task, !row.task.done)
                    }
                    Text {
                        x: 48; y: parent.height > 50 ? 9 : (parent.height - height) / 2
                        width: tail.x - 56
                        text: row.task.text; textFormat: Text.PlainText; color: row.task.done ? win.soft : win.ink; font.pixelSize: 14; font.strikeout: row.task.done; elide: Text.ElideRight
                    }
                    Row {
                        visible: box.height > 50
                        x: 48; y: 32
                        spacing: 8
                        Text { visible: text !== ""; width: Math.min(implicitWidth, tail.x - 56 - 44); text: row.facts.join("  ·  "); textFormat: Text.PlainText; color: row.late && page.view !== "today" ? win.warn : win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                        Icon { visible: row.task.notes !== ""; name: "notes"; size: 15; color: win.soft }
                        Icon { visible: row.task.mail !== ""; name: "mail"; size: 15; color: win.soft }
                    }
                    Item {
                        id: tail
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 28; height: parent.height
                        Icon { anchors.centerIn: parent; visible: page.sortable && !row.task.done && (hover.hovered || grab.active); name: "drag_indicator"; size: 19; color: win.soft }
                        HoverHandler { enabled: page.sortable && !row.task.done; cursorShape: grab.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
                        DragHandler {
                            id: grab
                            target: null
                            xAxis.enabled: false
                            enabled: page.sortable && !row.task.done
                            onActiveTranslationChanged: if (active) {
                                const y = row.y + box.y + box.height / 2 + activeTranslation.y
                                const at = list.indexAt(20, Math.max(0, Math.min(y, list.contentHeight - 1)))
                                const over = at < 0 ? null : list.itemAtIndex(at)
                                const most = page.rows.filter(r => !r.task.done).length
                                list.dropAt = !over ? -1 : Math.min(most, y > over.y + over.height / 2 ? at + 1 : at)
                            }
                            onActiveChanged: if (!active) { const to = list.dropAt; list.dropAt = -1; if (to >= 0) page.put(row.index, to) }
                        }
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                }
            }
            footer: Item {
                readonly property int done: page.sortable ? page.tasks.filter(t => t.done && page.inView(t, page.view)).length : 0
                width: list.width
                height: done ? 48 : 0
                visible: done > 0
                Row {
                    x: 6; y: 8
                    spacing: 6
                    Btn { quiet: true; text: page.showDone ? qsTr("Hide finished") : qsTr("Show %n finished", "", parent.parent.done); icon: page.showDone ? "expand_less" : "expand_more"; onClicked: page.showDone = !page.showDone }
                    Btn { visible: page.showDone; quiet: true; text: qsTr("Remove finished"); icon: "delete_sweep"; onClicked: page.clearDone() }
                }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 10
                visible: list.count === 0 && (page.loaded || page.problem !== "")
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: page.problem ? "error" : "checklist"; size: 34; color: page.problem ? win.warn : win.faint }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: win.soft; font.pixelSize: 14; textFormat: Text.PlainText
                    text: page.problem || (page.view === "today" ? qsTr("Nothing due today.") : page.view === "upcoming" ? qsTr("Nothing coming up.") : qsTr("Nothing to do."))
                }
            }
        }
    }

    // One task ----------------------------------------------------------------

    // Puts the task in the fields, except in one that's being typed in.
    function fill() {
        if (!open) return
        if (!title.activeFocus) title.text = open.text
        if (!due.activeFocus) due.text = open.due.replace("T", " ")
        if (!inList.activeFocus) inList.text = open.list
        if (!notes.activeFocus) notes.text = open.notes
    }
    // On open, not openId: openId changes first, while open is still the task from before.
    onOpenChanged: fill()
    onOpenIdChanged: newStep.text = ""
    function setSteps(steps) { edit({ steps: steps }) }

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
                Layout.margins: 10
                IconBtn { icon: "close"; tip: qsTr("Close"); onClicked: page.close() }
                Item { Layout.fillWidth: true }
                Btn { visible: !!page.open && page.open.mail !== ""; text: qsTr("Open the email"); icon: "mail"; onClicked: win.openThreadById(page.open.mail) }
                IconBtn { icon: "delete"; tip: qsTr("Remove"); onClicked: page.remove(page.open) }
                Btn { text: page.open && page.open.done ? qsTr("Not done") : qsTr("Done"); icon: page.open && page.open.done ? "undo" : "check"; primary: !page.open || !page.open.done; onClicked: page.tick(page.open, !page.open.done) }
            }
            Flickable {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 18
                Layout.rightMargin: 10
                Layout.bottomMargin: 12
                clip: true
                contentHeight: sheet.implicitHeight + 10
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                ColumnLayout {
                    id: sheet
                    width: Math.min(scroll.width - 12, 620)
                    spacing: 10
                    component Say: Text { color: win.soft; font.pixelSize: 13; Layout.preferredWidth: 76 }
                    component Quick: Btn { implicitHeight: 30 }
                    Field {
                        id: title
                        objectName: "taskTitle"
                        Layout.fillWidth: true
                        implicitHeight: 44
                        font.pixelSize: 17; font.weight: Font.DemiBold
                        placeholderText: qsTr("What to do")
                        onEditingFinished: if (page.open && text.trim() && text.trim() !== page.open.text) page.edit({ text: text }); else if (page.open) text = page.open.text
                        onAccepted: win.letGo()
                        Keys.onEscapePressed: { text = page.open.text; win.letGo() }
                    }
                    RowLayout {
                        spacing: 8
                        Say { text: qsTr("Due") }
                        Field {
                            id: due
                            objectName: "taskDue"
                            Layout.fillWidth: true
                            placeholderText: qsTr("friday 5pm")
                            function save() { if (page.open && text.trim() !== page.open.due.replace("T", " ")) page.edit({ due: text }) }
                            onEditingFinished: save()
                            onAccepted: win.letGo()
                            Keys.onEscapePressed: { text = page.open.due.replace("T", " "); win.letGo() }
                        }
                        IconBtn { visible: !!page.open && page.open.due !== ""; icon: "close"; tip: qsTr("No date"); onClicked: { win.letGo(); page.edit({ due: "", repeat: "" }) } }
                    }
                    Flow {
                        Layout.fillWidth: true
                        Layout.leftMargin: 84
                        spacing: 6
                        Quick { text: qsTr("Today"); onClicked: page.setDay(0) }
                        Quick { text: qsTr("Tomorrow"); onClicked: page.setDay(1) }
                        Quick { text: qsTr("In a week"); onClicked: page.setDay(7) }
                    }
                    RowLayout {
                        spacing: 8
                        Say { text: qsTr("Repeat") }
                        Picker {
                            id: repeat
                            objectName: "taskRepeat"
                            readonly property var kinds: ["", "daily", "weekdays", "weekly", "monthly", "yearly"].concat(page.open && page.open.repeat && ["daily", "weekdays", "weekly", "monthly", "yearly"].indexOf(page.open.repeat) < 0 ? [page.open.repeat] : [])
                            Layout.fillWidth: true
                            model: kinds.map(k => k ? page.repeatText(k) : qsTr("never"))
                            currentIndex: page.open ? Math.max(0, kinds.indexOf(page.open.repeat)) : 0
                            Keys.onEscapePressed: win.letGo()
                            onActivated: index => { if (popup.visible) win.letGo(); page.edit({ repeat: kinds[index] }); currentIndex = Qt.binding(() => page.open ? Math.max(0, kinds.indexOf(page.open.repeat)) : 0) }
                        }
                    }
                    RowLayout {
                        visible: !!page.open && page.open.due !== ""
                        spacing: 8
                        Say { text: qsTr("Remind") }
                        Picker {
                            id: remind
                            readonly property bool timed: !!page.open && page.open.due.length > 10
                            // A day without a time starts at midnight, so only "never" and the default make sense there.
                            readonly property var kinds: timed ? ["", "10", "30", "60", "1440", "off"] : ["", "off"]
                            function at() { const r = page.open ? page.open.remind : null, k = r === false ? "off" : r === null || r === undefined || r === 0 ? "" : String(r); return Math.max(0, kinds.indexOf(k)) }
                            Layout.fillWidth: true
                            model: timed ? [qsTr("when it's due"), qsTr("10 minutes before"), qsTr("30 minutes before"), qsTr("an hour before"), qsTr("a day before"), qsTr("never")] : [qsTr("only with a time"), qsTr("never")]
                            currentIndex: at()
                            Keys.onEscapePressed: win.letGo()
                            onActivated: index => { if (popup.visible) win.letGo(); page.edit({ remind: kinds[index] }); currentIndex = Qt.binding(at) }
                        }
                    }
                    RowLayout {
                        spacing: 8
                        Say { text: qsTr("List") }
                        Field {
                            id: inList
                            objectName: "taskListName"
                            Layout.fillWidth: true
                            placeholderText: qsTr("none")
                            onEditingFinished: if (page.open && text.trim() !== page.open.list) page.edit({ list: text })
                            onAccepted: win.letGo()
                            Keys.onEscapePressed: { text = page.open.list; win.letGo() }
                        }
                    }
                    Flow {
                        visible: page.lists.length > 0
                        Layout.fillWidth: true
                        Layout.leftMargin: 84
                        spacing: 6
                        Repeater {
                            model: page.lists.filter(l => !page.open || l.name !== page.open.list).slice(0, 8)
                            Quick { required property var modelData; text: modelData.name; onClicked: { win.letGo(); page.edit({ list: modelData.name }) } }
                        }
                    }
                    Text { Layout.topMargin: 6; text: qsTr("Steps"); color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Column {
                        Layout.fillWidth: true
                        Repeater {
                            model: page.open ? page.open.steps : []
                            Item {
                                id: part
                                required property var modelData
                                required property int index
                                width: parent.width
                                height: Math.max(36, words.implicitHeight + 14)
                                readonly property bool ownKeys: true
                                activeFocusOnTab: true
                                function tick() { page.change("tick", { id: page.open.id, on: !modelData.done, step: index + 1 }) }
                                function drop() { page.setSteps(page.open.steps.filter((s, i) => i !== index)) }
                                Accessible.role: Accessible.CheckBox
                                Accessible.name: modelData.text
                                Accessible.checked: modelData.done
                                Accessible.onPressAction: tick()
                                Keys.onSpacePressed: { const at = index; tick(); page.stepFocus = at }
                                Keys.onDeletePressed: drop()
                                Keys.onEscapePressed: win.letGo()
                                Component.onCompleted: if (page.stepFocus === index) { page.stepFocus = -1; forceActiveFocus() }
                                Rectangle { anchors.fill: parent; radius: 12; visible: parent.activeFocus; color: "transparent"; border.width: 2; border.color: theme.accent }
                                IconBtn {
                                    y: 2; size: 32; icon: part.modelData.done ? "check_circle" : "radio_button_unchecked"; filled: part.modelData.done; ink: part.modelData.done ? theme.accent : win.soft
                                    tip: part.modelData.done ? qsTr("Not done") : qsTr("Done")
                                    onClicked: part.tick()
                                }
                                Text { id: words; x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; text: part.modelData.text; textFormat: Text.PlainText; color: part.modelData.done ? win.soft : win.ink; font.pixelSize: 14; font.strikeout: part.modelData.done; wrapMode: Text.Wrap }
                                IconBtn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } visible: partHover.hovered || part.activeFocus; size: 30; icon: "close"; tip: qsTr("Remove"); onClicked: part.drop() }
                                HoverHandler { id: partHover }
                            }
                        }
                    }
                    Field {
                        id: newStep
                        objectName: "newStep"
                        Layout.fillWidth: true
                        placeholderText: qsTr("Add a step")
                        onAccepted: { const t = text.trim(); if (!t) { win.letGo(); return } text = ""; page.setSteps(page.open.steps.concat([{ text: t, done: false }])) }
                        Keys.onEscapePressed: { text = ""; win.letGo() }
                    }
                    Text { Layout.topMargin: 6; text: qsTr("Notes"); color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                    TextArea {
                        id: notes
                        objectName: "taskNotes"
                        property string owner: ""
                        Layout.fillWidth: true
                        Layout.minimumHeight: 110
                        padding: 14
                        color: win.ink; placeholderTextColor: win.soft; selectionColor: theme.accent; selectedTextColor: theme.accentForeground
                        font.pixelSize: 14; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText
                        placeholderText: qsTr("Notes")
                        background: Rectangle { radius: 12; color: win.veil(notes.activeFocus ? .11 : .06); border.width: notes.activeFocus ? 2 : 0; border.color: theme.accent }
                        function save() {
                            keep.stop()
                            const t = page.tasks.find(x => x.id === owner)
                            if (t && text.trim() !== t.notes) page.change("edit", { id: owner, notes: text })
                        }
                        onActiveFocusChanged: if (activeFocus) owner = page.openId; else save()
                        onTextChanged: if (activeFocus) keep.restart()
                        Keys.onEscapePressed: win.letGo()
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        KeyNavigation.tab: title
                        // Kept while typing too, in case the window closes.
                        Timer { id: keep; interval: 2000; onTriggered: notes.save() }
                    }
                }
            }
        }
    }
    function setDay(n) {
        win.letGo()
        const t = page.open || chosen()
        if (t) change("edit", { id: t.id, due: win.key(win.plusDays(win.now, n)) + (t.due.length > 10 ? t.due.slice(10) : "") })
    }
    function finish() { notes.save() }
}
