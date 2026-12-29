import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1280
    height: 800
    minimumWidth: 860
    minimumHeight: 540
    visible: true
    title: view === "news" ? qsTr("News") + " · Pigeon" : view === "life" ? qsTr("Life") + " · Pigeon" : view === "connections" ? qsTr("Connections") + " · Pigeon" : view === "drive" ? "Drive · Pigeon" : view === "calendar" ? qsTr("Calendar") + " · Pigeon" : "Pigeon"
    // Hyprland blurs whatever shows through.
    color: Qt.alpha(theme.background, glass)
    font.family: "Inter"

    readonly property real glass: .78
    readonly property color ink: theme.foreground
    readonly property color soft: theme.colors.soft
    readonly property color faint: theme.colors.faint
    readonly property color raised: theme.colors.raised
    readonly property color sheet: theme.colors.surface
    readonly property color warn: theme.colors.warn
    // Surfaces are a thin veil of the text color, so the blur stays visible.
    function veil(amount) { return Qt.alpha(theme.foreground, amount) }
    function tint(name) { return theme.colors[name] || theme.colors.soft }

    // Mail
    property string view: "mail"
    property string folder: "inbox"
    property string query: ""
    property var folders: ({ roles: { inbox: "INBOX" }, labels: [], address: "" })
    property var threads: []
    property bool more: false
    property int pageNumber: 0
    property int listToken: 0
    property bool listLoading: false
    property int current: -1
    property var open: null
    property var openRow: null
    property string openFolder: ""
    property int messageIndex: 0
    property bool threadLoading: false
    property int threadToken: 0
    property var contacts: []
    property string hoveredLink: ""
    property real newestSeen: 0
    property int inboxUnread: 0
    // Inbox emails that don't show because their tags are off.
    property int tucked: 0
    // Who's signed in, which pages work on this computer, and the AI. Until that's known, everything shows.
    property bool known: false
    property var account: ({ address: "", parts: { life: true, calls: true, drive: true }, ai: { asked: true, on: true, use: "", list: [] } })
    readonly property var pages: ["mail", "calendar", "drive", "life", "connections", "news", "todo", "calls"].filter(p => account.parts[p] !== false)
    function go(page) { if (pages.indexOf(page) >= 0) view = page }
    function loadAccount() { core.call("me.state", {}, (r, e) => { if (e) { toast(translator.say(e)); return } account = r; known = true; if (!r.ai.on) aiSearch = false; if (pages.indexOf(view) < 0) view = "mail" }) }
    function useAi(on, which) {
        core.call("me.use_ai", { on: on, which: which || "" }, (r, e) => {
            if (e) { toast(translator.say(e)); return }
            account = r
            if (on) sortMail(); else aiSearch = false
        })
    }
    function signOut() { core.call("me.sign_out", {}, (r, e) => { if (e) toast(translator.say(e)); else core.startOver() }) }
    // Why Gmail can't be used right now: { kind: "offline" or "signin", text }, or null.
    property var trouble: null
    property int waited: 0
    property string listProblem: ""
    property string threadProblem: ""
    readonly property bool inInbox: !query && (folder === "inbox" || folder.startsWith("tag:"))
    // Tags and AI
    property var tags: []
    property bool sorting: false
    property int sortLeft: 0
    // Senders being sorted a second time, and how many could be.
    property int sortAgain: 0
    property int sortRepeats: 0
    readonly property var hiddenTags: tags.filter(t => !t.shown && t.total > 0).sort((a, b) => b.total - a.total)
    property bool sortComplained: false
    property bool aiSearch: false
    property bool queryIsAi: false
    property bool allFolders: false
    // Snoozed emails and ones waiting for a reply. They live on this computer, not in Gmail.
    property var plans: []
    // The plan for the open conversation, or null.
    readonly property var openPlan: !openRow ? null : openRow.plan ? openRow : plans.find(p => p.thread === openRow.thread) || null
    readonly property bool openIsMine: !!open && open.messages[open.messages.length - 1].from.email.toLowerCase() === open.me.toLowerCase()
    // Writing
    property bool composing: false
    property var pending: null
    property bool quitting: false
    // Calendar
    property date now: new Date()
    property date day: midnight(new Date())
    property var events: []
    property var soon: []
    property var calendars: []
    property bool eventsLoading: false
    property int eventsToken: 0
    property string loadedRange: ""
    property string lastCalendar: ""
    property string dayNote: ""
    property var reminded: ({})

    readonly property var roleNames: ({ inbox: qsTr("Inbox"), starred: qsTr("Starred"), sent: qsTr("Sent"), drafts: qsTr("Drafts"), archive: qsTr("All mail"), spam: qsTr("Spam"), trash: qsTr("Trash") })
    // Something is open on top that has to be finished first.
    readonly property bool covered: card.visible || help.visible || newTag.visible || pickTime.visible || callsPage.asking || laterMenu.visible || replyMenu.visible || settings.visible || leaveCard.visible || hello.visible
    readonly property bool typing: composing || covered || searchCard.visible || mailPage.search.activeFocus || activeFocusItem instanceof TextInput || (activeFocusItem instanceof TextEdit && !activeFocusItem.readOnly) || !!(activeFocusItem && activeFocusItem.ownKeys)

    // Small helpers -------------------------------------------------------

    // Gives the keyboard back to the shortcuts.
    function letGo() { mailPage.takeFocus() }
    function ask(what, args, done) {
        core.call(what, args, (r, e, kind) => {
            if (e) e = translator.say(e)
            heard(what, e, kind)
            if (done) done(r, e, kind); else if (e) toast(e)
        })
    }
    // Every answer from Gmail says whether it can be reached. That shows in one place, instead of a message a minute.
    function heard(what, e, kind) {
        const lane = what.split(".")[0]
        if (["mail", "read", "sort", "out"].indexOf(lane) < 0) return
        if (kind) { trouble = { kind: kind, text: e }; return }
        if (e || !trouble || lane === "sort" || lane === "out") return
        trouble = null; waited = 0
        if (what !== "mail.folders") loadFolders()
        Qt.callLater(() => { if (listProblem || what !== "mail.list") loadList(true) })
        if (!contacts.length) loadContacts()
    }
    function loadFolders() { ask("mail.folders", {}, (r, e, kind) => { if (!e) folders = r; else if (!kind) toast(e, null, 15000) }) }
    function loadContacts() { ask("mail.contacts", {}, (r, e) => { if (!e) contacts = r }) }
    function tryAgain() { if (trouble && trouble.kind === "signin") waited = 0; checkMail(true) }
    function pad(n) { return String(n).padStart(2, "0") }
    function key(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
    function clock(d) { return pad(d.getHours()) + ":" + pad(d.getMinutes()) }
    function midnight(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()) }
    function plusDays(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n) }
    function gridStart(d) { const f = new Date(d.getFullYear(), d.getMonth(), 1); return plusDays(f, -((f.getDay() - Qt.locale().firstDayOfWeek + 7) % 7)) }
    // language is passed in only so that text changes when the language does.
    function say(d, format, language) {
        const korean = { "MMMM yyyy": "yyyy년 M월", "dddd d MMMM": "M월 d일 dddd", "ddd d MMM": "M월 d일 (ddd)", "d MMM": "M월 d일", "d MMM yyyy": "yyyy년 M월 d일" }
        return d.toLocaleString(Qt.locale(), language === "ko" && korean[format] || format)
    }
    function time(d) { return d.toLocaleTimeString(Qt.locale(), "HH:mm") }
    function shortDate(text, language) {
        const d = new Date(text)
        if (key(d) === key(now)) return time(d)
        return say(d, d.getFullYear() === now.getFullYear() ? "d MMM" : "d MMM yyyy", language)
    }
    function dayGroup(text, language) {
        const d = midnight(new Date(text)), ago = Math.round((midnight(now) - d) / 86400000)
        if (ago <= 0) return qsTr("Today")
        if (ago === 1) return qsTr("Yesterday")
        if (ago < 7) return say(d, "dddd", language)
        return say(d, "MMMM yyyy", language)
    }
    function longDate(text, language) { const d = new Date(text); return say(d, "ddd d MMM", language) + ", " + time(d) }
    function planDate(p, language) { const d = new Date(p.start); return say(d, "dddd d MMMM", language) + (p.allDay ? "" : ", " + time(d)) }
    function timeRange(e, language) {
        const a = new Date(e.start), b = new Date(e.end)
        if (e.allDay) { const last = plusDays(b, -1); return key(a) === key(last) ? qsTr("All day") : say(a, "d MMM", language) + " – " + say(last, "d MMM", language) }
        return key(a) === key(b) || (b - a) < 86400000 ? time(a) + " – " + time(b) : say(a, "d MMM", language) + " " + time(a) + " – " + say(b, "d MMM", language) + " " + time(b)
    }
    function size(n) { return n < 1024 ? n + " B" : n < 1048576 ? Math.round(n / 1024) + " KB" : n < 1073741824 ? (n / 1048576).toLocaleString(Qt.locale(), "f", 1) + " MB" : (n / 1073741824).toLocaleString(Qt.locale(), "f", 1) + " GB" }

    property var undoAction: null
    function toast(text, undo, wait) {
        note.text = text
        undoAction = undo || null
        noteTimer.interval = wait || (undo ? 9000 : 5000)
        noteTimer.restart()
        note.visible = true
    }
    function hush() { note.visible = false; undoAction = null }
    function undo() {
        const action = undoAction
        undoAction = null; note.visible = false
        if (action) action()
    }

    // Mail ----------------------------------------------------------------

    // Counts what the user changed here, to spot a list that was fetched before it.
    property int edits: 0
    function loadList(quiet) {
        const token = ++listToken, before = edits
        if (!quiet) { threads = []; current = -1; listLoading = true; closeThread() }
        pageNumber = 0
        if (!quiet) listProblem = ""
        if (!quiet && !query) ask("near.cached_list", { folder: folder }, (r, e) => { if (r && token === listToken && listLoading) threads = r.threads })
        const search = queryIsAi && query
        ask(search ? "find.ask" : "mail.list", search ? { text: query } : { folder: folder, query: query, page: 0 }, (r, e, kind) => {
            if (token !== listToken) return
            if (quiet && !e && edits !== before) { loadList(true); return }
            listLoading = false
            // Offline, the saved list stays, and the sidebar says why nothing is new.
            if (e) {
                listProblem = e
                if (!kind) toast(e)
                else if (folder === "inbox" && !query) ask("later.back", {}, (rows, e2) => { if (!e2 && token === listToken) bringBack(rows) })
                return
            }
            listProblem = ""
            tucked = r.tucked || 0
            showList(r)
            readAhead(threads.slice(0, 12))
            if (folder === "inbox" && !query) noticeNew(r)
            if (!quiet) sortMail()
        })
    }
    function showList(r) {
        const chosen = current >= 0 && threads[current] ? threads[current].thread : openRow ? openRow.thread : ""
        const y = mailPage.listY()
        threads = r.threads; more = r.more
        current = threads.findIndex(t => t.thread === chosen)
        mailPage.setListY(y)
    }
    // Fetch what's likely to be opened next, one at a time, so it opens at once and can be read offline.
    property var fetched: ({})
    property var toFetch: []
    property bool fetching: false
    function readAhead(rows) {
        toFetch = rows.filter(t => t.newest && fetched[t.thread] !== t.newest)
        fetchNext()
    }
    function fetchNext() {
        if (fetching || !toFetch.length || trouble) return
        const row = toFetch[0]
        toFetch = toFetch.slice(1); fetching = true
        core.call("ahead.ahead", { thread: row.thread, newest: row.newest }, (r, e) => {
            fetching = false
            if (e) { toFetch = []; return }
            fetched[row.thread] = row.newest
            fetchNext()
        })
    }
    function runSearch(text) {
        view = "mail"
        if (!text) { clearSearch(); return }
        query = text; queryIsAi = aiSearch
        loadList()
    }
    function clearSearch() {
        mailPage.search.text = ""
        if (query) { query = ""; queryIsAi = false; loadList() }
    }

    // Tags ----------------------------------------------------------------

    function tagOf(id, all) { return id ? all.find(t => t.id === id) || null : null }
    function takeTags(r) { tags = r.tags; sortAgain = r.again; sortRepeats = r.repeats }
    function sortEverythingAgain(on) {
        ask("sort.again", { on: on }, (r, e) => {
            if (e) { toast(e); return }
            takeTags(r); sortLeft = r.left; sortComplained = false
            if (on) sortMail(); else loadListKeep()
        })
    }
    function sortMail() {
        if (sorting) return
        sorting = true
        ask("sort.step", {}, (r, e, kind) => {
            sorting = false
            if (kind) return
            if (e || r.problem) {
                if (r) takeTags(r)
                sortLeft = 0
                if (!sortComplained) { sortComplained = true; toast(e || translator.say(r.problem)) }
                return
            }
            const news = sortLeft > 0 || r.left > 0 || threads.some(t => !t.tag && t.address)
            takeTags(r); sortLeft = r.left; sortComplained = false
            if (r.left > 0) sortMail()
            else if (news && !query) loadListKeep()
        })
    }
    // Fetches the list again so that fresh tags show, without moving anything.
    function loadListKeep() { if (!listLoading && pageNumber === 0) loadList(true) }
    function showTag(id, shown) {
        ask("sort.show", { tag: id, shown: shown }, (r, e) => {
            if (e) { toast(e); return }
            takeTags(r)
            const tag = tagOf(id, tags)
            toast((shown ? qsTr("%1 now shows in the inbox.") : qsTr("%1 stays out of the inbox.")).arg(tag ? tag.name : id))
            if (folder === "inbox" && !query) { pageNumber = 0; loadList(true) }
            else ask("mail.list", { folder: "inbox" }, (r2, e2) => { if (!e2) inboxUnread = r2.unread })
        })
    }
    // Turns every hidden tag on in one go. Undo puts the user's own choice back.
    function showHidden() {
        const ids = hiddenTags.map(t => t.id)
        const put = shown => ask("sort.show", { tag: ids, shown: shown }, (r, e) => {
            if (e) { toast(e); return }
            takeTags(r); pageNumber = 0; loadList(true)
            if (shown) toast(qsTr("Everything now shows in the inbox."), () => put(false))
        })
        put(true)
    }
    function pickTag(near) { tagMenu.popup(near, 0, near.height + 4) }
    function chooseTag(id) {
        if (!openRow || !openRow.address) return
        const address = openRow.address, name = openRow.people ? openRow.people[0] : address
        ask("sort.choose", { address: address, tag: id }, (r, e) => {
            if (e) { toast(e); return }
            takeTags(r)
            const y = mailPage.listY(), tag = tagOf(id, tags)
            threads = threads.map(t => t.address === address ? Object.assign({}, t, { tag: id }) : t)
            if (openRow) openRow = Object.assign({}, openRow, { tag: id })
            mailPage.setListY(y)
            toast(qsTr("Mail from %1 now goes to %2.").arg(name).arg(tag ? tag.name : id))
        })
    }

    // Coming back later ----------------------------------------------------

    function loadPlans() { ask("later.list", {}, (r, e) => { if (!e) plans = r }) }
    function backName(kind) { return kind === "reply" ? qsTr("No reply yet") : qsTr("Back from snooze") }
    function tellReturned(rows) {
        ask("later.told", { ids: rows.map(t => t.plan) })
        loadPlans()
        const one = rows[0], title = rows.length > 1 ? qsTr("%n emails are back", "", rows.length) : one.back === "reply" ? qsTr("No reply from %1 yet").arg(one.people.join(", ")) : qsTr("Back from snooze")
        if (win.active) toast(rows.length > 1 ? title : title + ": " + one.subject); else core.notify(title, rows.map(t => t.subject).slice(0, 3).join("\n"))
    }
    // Gmail is away, but what was snoozed until now is due all the same.
    function bringBack(rows) {
        const have = new Set(threads.map(t => t.thread)), fresh = rows.filter(t => !have.has(t.thread))
        if (!fresh.length) return
        const chosen = current >= 0 && threads[current] ? threads[current].thread : ""
        threads = fresh.concat(threads)
        if (chosen) current = threads.findIndex(t => t.thread === chosen)
        loadPlans()
    }
    function snoozeTimes() {
        const at = (days, hour) => { const d = plusDays(now, days); d.setHours(hour); return d }
        const hour = now.getHours(), weekday = now.getDay(), out = []
        if (hour < 20) out.push([qsTr("Later today"), at(0, hour + 3)])
        if (hour < 14) out.push([qsTr("This evening"), at(0, 18)])
        out.push([qsTr("Tomorrow"), at(1, 8)])
        if (weekday >= 1 && weekday <= 4) out.push([qsTr("This weekend"), at(6 - weekday, 9)])
        if (weekday !== 0) out.push([qsTr("Next week"), at(8 - weekday, 8)])
        return out
    }
    function planRow() {
        const row = openRow, last = open.messages[open.messages.length - 1]
        if (row && row.stamp) return row
        // Opened from the calendar, so there's no line in the list. The time here has no seconds; round up, or the email would look newer than itself.
        return { subject: open.subject, people: [last.from.name], date: last.date, stamp: new Date(last.date).getTime() / 1000 + 60, count: open.messages.length, newest: last.id, address: last.from.email }
    }
    function canSnooze() { return !!open && ["trash", "spam", "drafts"].indexOf(openFolder) < 0 }
    function openSnooze(near) {
        if (!canSnooze()) return
        now = new Date()
        laterMenu.times = snoozeTimes()
        laterMenu.popup(near, near.width - laterMenu.width, near.height + 4)
    }
    function snoozeOpen(date) {
        if (!open) return
        const id = open.thread, index = current, listed = inInbox && index >= 0 && threads[index] && threads[index].thread === id
        ask("later.snooze", { thread: id, row: planRow(), until: key(date) + "T" + clock(date) }, (r, e) => {
            if (e) { toast(e); return }
            ++edits
            loadPlans()
            if (listed) {
                const y = mailPage.listY(), here = !!open && open.thread === id
                threads = threads.filter(t => t.thread !== id)
                if (here) closeThread()
                current = here ? Math.min(index, threads.length - 1) : threads.findIndex(t => openRow && t.thread === openRow.thread)
                mailPage.setListY(y)
                if (here && threads.length) openAt(current)
            } else if (folder === "snoozed") loadList(true)
            toast(qsTr("Back on %1. Kept on this computer, not in Gmail.").arg(longDate(r.until, translator.language)), () => ask("later.clear", { ids: [r.id], was: r.was }, () => { loadPlans(); loadList(true) }))
        })
    }
    function remindOpen(days) {
        const last = open.messages[open.messages.length - 1]
        const row = Object.assign({}, planRow(), { people: last.to.concat(last.cc).map(p => p.name) })
        ask("later.remind", { message: last.messageId, thread: open.thread, days: days, row: row }, (r, e) => {
            if (e) { toast(e); return }
            loadPlans()
            toast(qsTr("You'll be reminded on %1 if nobody replies. Kept on this computer.").arg(say(new Date(r.until), "ddd d MMM", translator.language)), () => ask("later.clear", { ids: [r.id], was: r.was }, () => loadPlans()))
        })
    }
    function forgetPlan() {
        const plan = openPlan
        if (!plan) return
        ask("later.clear", { ids: [plan.plan] }, (r, e) => {
            if (e) { toast(e); return }
            if (openRow && openRow.plan) openRow = Object.assign({}, openRow, { plan: 0, back: "" })
            loadPlans(); if (inInbox || folder === "snoozed") loadList(true)
            toast(plan.back ? qsTr("Taken off the top.") : plan.kind === "reply" ? qsTr("No reminder for this one.") : qsTr("It's in the inbox again."))
        })
    }
    property var pickDays: null
    // Asks how many days to wait for a reply, then calls done with the number.
    function askDays(near, chosen, done) { pickDays = done; replyMenu.chosen = chosen; replyMenu.popup(near, composing ? 0 : near.width - replyMenu.width, near.height + 4) }

    function loadMore() {
        if (!more || listLoading || queryIsAi && query) return
        const token = listToken
        listLoading = true
        ask("mail.list", { folder: folder, query: query, page: pageNumber + 1 }, (r, e) => {
            if (token !== listToken) return
            listLoading = false
            if (e) { toast(e); return }
            pageNumber++
            const have = new Set(threads.map(t => t.thread)), y = mailPage.listY()
            threads = threads.concat(r.threads.filter(t => !have.has(t.thread))); more = r.more
            mailPage.setListY(y)
        })
    }
    function noticeNew(r) {
        const rows = r.threads
        inboxUnread = r.unread
        if (r.returned && r.returned.length) tellReturned(r.returned); else if (plans.length) loadPlans()  // One may have been answered.
        const fresh = rows.filter(t => t.unread && t.stamp > newestSeen)
        if (newestSeen > 0 && fresh.length && !win.active)
            core.notify(fresh.length === 1 ? fresh[0].people.join(", ") : qsTr("%n new emails", "", fresh.length), fresh.map(t => t.subject).slice(0, 3).join("\n"))
        newestSeen = Math.max(newestSeen, ...rows.map(t => t.stamp), 1)
    }
    function checkMail(now) {
        // A refused sign-in won't fix itself, and trying it every minute could lock the account.
        if (!now && trouble && trouble.kind === "signin" && ++waited % 15) return
        sortMail()
        if (listLoading || queryIsAi && query) return
        if (folder === "inbox" && !query && pageNumber === 0) { loadList(true); return }
        ask("mail.list", { folder: "inbox" }, (r, e) => { if (!e) noticeNew(r) })
    }
    function goFolder(id) { view = "mail"; folder = id; query = ""; queryIsAi = false; mailPage.search.text = ""; loadList() }
    function closeThread() { threadToken++; open = null; openRow = null; threadLoading = false; threadProblem = ""; mailPage.reader.clear(); hoveredLink = "" }

    function openAt(index) {
        if (index < 0 || index >= threads.length) return
        if (!threads[index].thread) { toast(qsTr("This was only just sent. Try again in a minute.")); return }
        current = index
        mailPage.follow()
        openRow = threads[index]
        openThread(openRow.thread, query ? "archive" : inInbox || folder === "snoozed" ? "inbox" : folder)
        readAhead(threads.slice(index + 1, index + 4).concat(toFetch))
    }
    function openThreadById(id) {
        view = "mail"
        const index = threads.findIndex(t => t.thread === id)
        if (index >= 0) { openAt(index); return }
        current = -1
        openRow = { thread: id, unread: false, starred: false }
        openThread(id, "archive")
    }
    property string openedFrom: ""
    function openAgain() { if (openRow) openThread(openRow.thread, openedFrom) }
    // Shows the saved copy at once and asks Gmail for a fresh one behind it.
    function openThread(id, from) {
        const token = ++threadToken, newest = openRow ? openRow.newest : ""
        let old = null, marked = false
        open = null; threadProblem = ""; threadLoading = true; openedFrom = from; mailPage.reader.clear()
        const present = (r, fresh) => {
            openFolder = fresh ? r.folder : from
            const last = r.messages[r.messages.length - 1]
            if (last.draft && r.messages.length === 1 && !composing) {
                closeThread()
                compose({ to: names(last.to), cc: names(last.cc), bcc: names(last.bcc), subject: last.subject, body: last.text, draft: last.id })
                if (last.attachments.length) toast(qsTr("This draft had files attached. Add them again before sending."))
                return
            }
            open = r
            showMessage(r.messages.length - 1)
        }
        const markRead = where => {
            if (marked) return
            marked = true
            ask("mail.mark", { thread: id, folder: where, read: true }, (r, e, kind) => { if (e) { patch(id, { unread: true }); if (!kind) toast(e) } })
            patch(id, { unread: false })
        }
        ask("near.saved_thread", { thread: id }, (r, e) => {
            if (!r || token !== threadToken) return
            old = r
            const last = !newest || r.messages.some(m => m.id === newest)
            if (!last && !threadProblem) return  // Something new came in; wait for all of it.
            if (open) return
            threadLoading = false; threadProblem = ""
            present(r, false)
            if (openRow && openRow.unread) markRead(from)
        })
        ask("read.thread", { thread: id, folder: from }, (r, e, kind) => {
            if (token !== threadToken) return
            threadLoading = false
            if (e) {
                if (!open && old) { present(old, false); return }
                if (!open) threadProblem = kind === "offline" ? qsTr("This one isn't saved on this computer, and Gmail can't be reached.") : e
                else if (!kind) toast(e)
                return
            }
            if (!open) present(r, true)
            else {
                openFolder = r.folder
                if (r.messages.map(m => m.id).join() !== open.messages.map(m => m.id).join()) {
                    const kept = open.messages[messageIndex].id, atEnd = messageIndex === open.messages.length - 1
                    open = r
                    const index = atEnd ? r.messages.length - 1 : Math.max(0, r.messages.findIndex(m => m.id === kept))
                    if (r.messages[index].id !== kept) showMessage(index); else messageIndex = index
                }
            }
            if (token === threadToken && r.messages.some(m => m.unread)) markRead(r.folder)
        })
    }
    function names(list) { return list.map(p => p.email).join(", ") }
    function patch(id, change) {
        ++edits
        const y = mailPage.listY(), keep = current, old = threads.find(t => t.thread === id)
        if (old && inInbox && change.unread !== undefined && change.unread !== old.unread) inboxUnread = Math.max(0, inboxUnread + (change.unread ? 1 : -1))
        threads = threads.map(t => t.thread === id ? Object.assign({}, t, change) : t)
        if (openRow && openRow.thread === id) openRow = Object.assign({}, openRow, change)
        current = keep; mailPage.setListY(y)
    }
    function showMessage(index) {
        messageIndex = index
        mailPage.reader.pictures = false
        renderMessage()
        const plan = mailPage.reader.plan
        dayNote = ""
        if (plan) {
            const token = threadToken, date = new Date(plan.start)
            ask("cal.events", { start: key(date), end: key(plusDays(date, 1)) }, (r, e) => {
                if (e || token !== threadToken) return
                dayNote = r.length ? qsTr("Already that day: %1").arg(r.slice(0, 3).map(x => (x.allDay ? "" : x.start.slice(11) + " ") + x.title).join(", ")) : qsTr("Nothing else that day.")
            })
        }
    }
    function renderMessage() {
        const token = threadToken, index = messageIndex, message = open.messages[index]
        ask("near.view", { msgid: message.id, images: mailPage.reader.pictures, colors: { clear: true, fg: theme.foreground, accent: theme.accent } }, (r, e) => {
            if (token !== threadToken || index !== messageIndex) return
            if (e) toast(e); else mailPage.reader.show(r.path, r.clear)
        })
    }
    // Gmail didn't do it, so the row goes back where it was.
    function putBack(row, index) {
        if (!row || threads.some(t => t.thread === row.thread)) return
        const y = mailPage.listY(), chosen = current >= 0 && threads[current] ? threads[current].thread : ""
        const rows = threads.slice(); rows.splice(Math.max(0, index), 0, row); threads = rows
        if (chosen) current = threads.findIndex(t => t.thread === chosen)
        mailPage.setListY(y)
    }
    function moveOpen(to) {
        if (!open) return
        ++edits
        const id = open.thread, from = openFolder, row = openRow, was = threads, index = current
        const saidIt = { archive: qsTr("Archived."), trash: qsTr("Moved to trash."), spam: qsTr("Marked as spam."), inbox: qsTr("Moved to inbox.") }[to]
        const leaves = !(to === "inbox" && from === "archive") && !(to === "archive" && folder === "archive")
        const y = mailPage.listY()
        if (leaves && index >= 0) threads = threads.filter(t => t.thread !== id)
        closeThread()
        current = Math.min(index, threads.length - 1)
        mailPage.setListY(y)
        // Go to the next email, like working down a pile.
        if (leaves && index >= 0 && threads.length) openAt(current)
        ask("mail.move", { thread: id, folder: from, to: to }, (r, e) => {
            if (e) { toast(e); if (leaves && index >= 0) putBack(row, index); loadList(true); return }
            if (r.later && r.later.length) loadPlans()
            toast(saidIt, () => ask("mail.move", { thread: id, folder: to, to: from === "sent" || from === "starred" ? "archive" : ["inbox", "archive", "spam", "trash"].indexOf(from) >= 0 ? from : "archive" }, (r2, e2) => { if (e2) toast(e2); keepPlans(r.later) }))
        })
    }
    function moveRow(index, to) {
        const row = threads[index]
        if (!row) return
        ++edits
        const from = inInbox || folder === "snoozed" ? "inbox" : query ? "archive" : folder, y = mailPage.listY()
        threads = threads.filter(t => t.thread !== row.thread)
        mailPage.setListY(y)
        ask("mail.move", { thread: row.thread, folder: from, to: to }, (r, e) => {
            if (e) { toast(e); putBack(row, index); loadList(true); return }
            toast(to === "trash" ? qsTr("Moved to trash.") : qsTr("Archived."), () => ask("mail.move", { thread: row.thread, folder: to, to: ["inbox", "spam"].indexOf(from) >= 0 ? from : "archive" }, (r2, e2) => { if (e2) toast(e2); keepPlans(r.later) }))
            if (r.later && r.later.length) loadPlans()
        })
    }
    // After undo, what was snoozed is snoozed again.
    function keepPlans(list) {
        if (list && list.length) ask("later.keep", { plans: list }, () => { loadPlans(); loadList(true) }); else loadList(true)
    }
    function toggleStar() {
        if (!openRow) return
        const starred = !openRow.starred, id = openRow.thread
        patch(id, { starred: starred })
        ask("mail.mark", { thread: id, folder: openFolder, starred: starred }, (r, e) => { if (e) { toast(e); patch(id, { starred: !starred }) } })
    }
    function markUnread() {
        if (!openRow) return
        const id = openRow.thread
        ask("mail.mark", { thread: id, folder: openFolder, read: false }, (r, e) => { if (e) { toast(e); patch(id, { unread: false }) } })
        patch(id, { unread: true })
        closeThread()
    }
    function saveAttachment(id, index) {
        ask("near.save_attachment", { msgid: id, index: index }, (r, e) => {
            if (e) { toast(e); return }
            toast(qsTr("Saved to Downloads."))
            core.openFile(r.path)
        })
    }
    function saveAll(message) {
        let left = message.attachments.length, wrong = ""
        for (const file of message.attachments)
            ask("near.save_attachment", { msgid: message.id, index: file.index }, (r, e) => {
                wrong = wrong || e
                if (--left) return
                toast(wrong || qsTr("Saved to Downloads."))
                if (!e) core.openFile(r.path)
            })
    }
    function lookAt(id, file) {
        const token = threadToken
        ask("near.preview", { msgid: id, index: file.index, colors: { fg: theme.foreground, accent: theme.accent } }, (r, e) => {
            if (token !== threadToken) return
            if (e) toast(e); else mailPage.reader.look(file, r.path)
        })
    }
    // Only opens what the sender gave, and only once the user has seen where it goes.
    property var leaving: null
    function askToLeave(message) { leaving = { name: message.from.name, kind: message.leave.kind, address: message.leave.address, where: message.leave.where }; leaveCard.open() }
    function leaveNow() {
        leaveCard.close()
        if (leaving.kind === "web") core.openLink(leaving.address); else composeTo(leaving.address)
    }

    // Writing -------------------------------------------------------------

    function compose(letter) {
        if (pending) { toast(qsTr("Wait a moment, the last email is still going out.")); return }
        if (composing && composer.dirty) { toast(qsTr("Finish or close the email you're writing first.")); return }
        view = "mail"; composing = true
        composer.fill(letter || {})
    }
    function othersCount() {
        if (!open) return 0
        const m = open.messages[messageIndex]
        return m ? new Set([m.from].concat(m.to, m.cc).map(p => p.email.toLowerCase()).filter(a => a !== open.me.toLowerCase())).size : 0
    }
    function reply(all) {
        if (!open) return
        const m = open.messages[messageIndex], me = open.me.toLowerCase()
        const mine = m.from.email.toLowerCase() === me
        let to = mine ? m.to : m.replyTo.length ? m.replyTo : [m.from]
        const used = new Set(to.map(p => p.email.toLowerCase()).concat([me]))
        const cc = all ? (mine ? m.cc : m.to.concat(m.cc)).filter(p => { const a = p.email.toLowerCase(); const add = !used.has(a); used.add(a); return add }) : []
        const quoted = m.text.trim().split("\n").map(l => "> " + l).join("\n")
        compose({ to: names(to), cc: names(cc), reply: m.id, subject: /^re:/i.test(m.subject) ? m.subject : "Re: " + m.subject,
                  body: "\n\nOn " + m.date.replace("T", " ") + ", " + m.from.name + " wrote:\n" + quoted })
    }
    function forward() {
        if (!open) return
        const m = open.messages[messageIndex]
        compose({ subject: /^fwd?:/i.test(m.subject) ? m.subject : "Fwd: " + m.subject,
                  body: "\n\n---------- Forwarded message ----------\nFrom: " + m.from.name + " <" + m.from.email + ">\nDate: " + m.date.replace("T", " ") + "\nSubject: " + m.subject + "\n\n" + m.text })
        if (m.attachments.length) toast(qsTr("Attached files aren't forwarded. Save them and attach them yourself."))
    }
    function queueSend() {
        const letter = composer.letter()
        if (!/@/.test(letter.to + letter.cc + letter.bcc)) { toast(qsTr("Add someone to send it to.")); return }
        if (uploads.some(u => u.serial === composer.serial)) { toast(qsTr("Wait for the upload to finish, so its link is in the email.")); return }
        composing = false
        pending = letter
        ask("writing.keep", { letter: letterOnly(letter) })
        sendTimer.restart()
        toast(qsTr("Sending…"), () => { sendTimer.stop(); const back = pending; pending = null; if (back) { back.changed = true; compose(back) } }, 7000)
    }
    function sendNow() {
        const letter = pending
        if (!letter || letter.going) return
        letter.going = true
        undoAction = null
        ask("writing.keep", { letter: letterOnly(letter), sending: true })
        ask("out.send", letterOnly(letter), (r, e) => {
            pending = null
            if (!e) ask("writing.forget", {})
            if (e) { quitting = false; letter.going = false; letter.changed = true; compose(letter); toast(e, null, 12000); return }
            toast(r.refused.length ? qsTr("Sent, but not to %1.").arg(r.refused.join(", ")) : r.remind ? qsTr("Sent. You'll be reminded on %1 if nobody replies.").arg(say(new Date(r.remind), "ddd d MMM", translator.language))
                : r.remind === "" ? qsTr("Sent, but the reminder couldn't be saved.") : qsTr("Sent."))
            if (letter.remind) loadPlans()
            if (letter.draft && folder === "drafts" || folder === "sent") loadList(true)
            finishQuit()
        })
    }
    function letterOnly(l) { return { to: l.to, cc: l.cc, bcc: l.bcc, subject: l.subject, body: l.body, reply: l.reply, attachments: l.attachments, draft: l.draft, remind: l.remind || 0 } }
    function closeCompose() {
        if (!composer.dirty) { composing = false; ask("writing.forget", {}); finishQuit(); return }
        const letter = composer.letter()
        composing = false
        ask("writing.keep", { letter: letterOnly(letter) })
        ask("mail.save_draft", letterOnly(letter), (r, e, kind) => {
            // It's safe on this computer and comes back next time, so being offline doesn't hold up closing.
            if (e && kind && quitting) { finishQuit(); return }
            if (!e) ask("writing.forget", {})
            if (e) { quitting = false; letter.changed = true; compose(letter); toast(e); return }
            toast(letter.remind ? qsTr("Draft saved. Choose the reminder again when you send it.") : qsTr("Draft saved."))
            if (folder === "drafts") loadList(true)
            finishQuit()
        })
    }
    function discardCompose() {
        const letter = composer.letter(), dirty = composer.dirty
        composing = false
        ask("writing.forget", {})
        const drop = () => { if (letter.draft) ask("mail.discard_draft", { msgid: letter.draft }, () => { if (folder === "drafts") loadList(true) }) }
        drop()
        if (dirty) { letter.draft = ""; letter.changed = true; toast(qsTr("Email thrown away."), () => compose(letter)) }
    }
    function finishQuit() { if (quitting) { pending = null; Qt.quit() } }
    // A hidden text box would otherwise go on catching the keyboard.
    onComposingChanged: if (!composing) { composer.stopKeeping(); mailPage.takeFocus() }
    onViewChanged: { if (!composing) mailPage.takeFocus(); if (view === "drive") loadDrive() }
    onClosing: close => {
        if (uploads.length && !warnedUpload) {
            close.accepted = false; warnedUpload = true
            toast(qsTr("Still uploading. Close again to stop it."))
            return
        }
        if (!warnedCall && phone.live) {
            close.accepted = false; warnedCall = true
            toast(phone.ringing ? qsTr("Someone is calling. Close again to close Pigeon. It keeps ringing on your phone.")
                  : phone.claude ? qsTr("Claude keeps talking without Pigeon. Close again to close. To hang up, use your phone or open Pigeon again.")
                  : qsTr("Your call goes on without Pigeon. Close again to close. To hang up, use your phone or open Pigeon again."), null, 9000)
            return
        }
        todoPage.finish()
        if (uploads.length) stopUploads()
        if (pending || (composing && composer.dirty)) {
            close.accepted = false
            quitting = true
            if (pending) { sendTimer.stop(); toast(qsTr("Sending before closing…")); sendNow() } else closeCompose()
        }
    }

    // Drive ---------------------------------------------------------------

    property var driveFiles: []
    property real driveFree: -1
    property bool driveLoading: false
    property string driveProblem: ""
    property string pickingFor: "mail"
    // Files waiting to upload: { path, serial }. serial is the email it's for, or 0.
    property var uploads: []
    property var uploadNow: ({ name: "", done: 0, total: 0 })
    property bool warnedUpload: false
    property bool warnedCall: false

    function localPaths(urls) { return urls.map(u => u.toString()).filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.slice(7))) }
    function loadDrive() {
        if (driveLoading) return
        driveLoading = true
        ask("drive.list", {}, (r, e) => {
            driveLoading = false; driveProblem = e
            if (e) { if (driveFiles.length) toast(e); return }
            driveFiles = r.files; driveFree = r.free
        })
    }
    function changeFile(id, change) { driveFiles = driveFiles.map(f => f.id === id ? Object.assign({}, f, change) : f) }
    function uploadFiles(paths, serial) {
        if (!paths.length) return
        const idle = uploads.length === 0
        uploads = uploads.concat(paths.map(p => ({ path: p, serial: serial || 0 })))
        if (serial) toast(qsTr("Too big to email, so it's going to Drive. Anyone who gets the link can open it."), null, 8000)
        if (idle) nextUpload()
    }
    function nextUpload() {
        const job = uploads[0]
        if (!job) { warnedUpload = false; return }
        uploadNow = { name: job.path.split("/").pop(), done: 0, total: 0 }
        ask("up.upload", { path: job.path, share: job.serial > 0 }, (r, e) => {
            uploads = uploads.slice(1)
            if (e) toast(e, null, 8000)
            else {
                driveFiles = [r].concat(driveFiles.filter(f => f.id !== r.id))
                if (job.serial && composing && composer.serial === job.serial) composer.addLink(r)
                else toast(qsTr("%1 is in Drive.").arg(r.name))
            }
            nextUpload()
        })
    }
    function stopUploads() { uploads = uploads.slice(0, 1); ask("drive.cancel", {}) }
    function shareFile(file, email) {
        ask("drive.share", { id: file.id }, (r, e) => {
            if (e) { toast(e); return }
            changeFile(file.id, { shared: true, link: r.link })
            if (email) compose({ subject: file.name, body: r.link + "\n" })
            else { core.copy(r.link); toast(qsTr("Link copied. Anyone who has it can open the file.")) }
        })
    }
    function unshareFile(file) {
        ask("drive.unshare", { id: file.id }, (r, e) => {
            if (e) { toast(e); return }
            changeFile(file.id, { shared: false })
            toast(qsTr("The link is off."))
        })
    }
    function trashFile(file) {
        const was = driveFiles
        driveFiles = driveFiles.filter(f => f.id !== file.id)
        ask("drive.trash", { id: file.id }, (r, e) => {
            if (e) { driveFiles = was; toast(e); return }
            toast(qsTr("Moved to Drive's trash."), () => ask("drive.restore", { id: file.id }, (r2, e2) => { if (e2) toast(e2); else loadDrive() }))
        })
    }
    Connections { target: core; enabled: win.pickingFor === "drive"; function onFilesPicked(paths) { win.uploadFiles(paths) } }
    Timer { interval: 500; repeat: true; running: win.uploads.length > 0; onTriggered: win.ask("drive.progress", {}, (r, e) => { if (!e && r.name) win.uploadNow = r }) }

    // Watched pages ---------------------------------------------------------

    function checkPages() {
        ask("watch.news", {}, (r, e) => {
            if (e || !r.length) return
            core.notify(r.length === 1 ? qsTr("%1 changed").arg(r[0].page) : qsTr("%n watched pages changed", "", r.length),
                        r.length === 1 ? (r[0].added[0] || r[0].removed[0] || "") : r.map(p => p.page).join("\n"))
        })
    }
    Timer { interval: 1800000; running: true; repeat: true; onTriggered: { win.checkPages(); if (newsPage.feeds.length) newsPage.load() } }

    // Calendar ------------------------------------------------------------

    function eventsOn(date, all) {
        const a = key(date) + "T00:00", b = key(plusDays(date, 1)) + "T00:00"
        return all.filter(e => e.start < b && (e.end > a || e.start >= a))
    }
    // Tasks with a day show in the calendar too, but only here. Google Calendar isn't told.
    readonly property alias tasks: todoPage.tasks
    function tasksOn(date, all) {
        const day = key(date)
        return all.filter(t => !t.done && t.due.slice(0, 10) === day).sort(todoPage.when)
            .map(t => ({ title: t.text, start: t.due, end: t.due, allDay: t.due.length < 11, location: t.list, task: t }))
    }
    function tickTask(t) { todoPage.tick(t, true) }
    function showTask(id) { todoPage.showTask(id) }
    function taskFromMail() { if (open) todoPage.fromMail(open.subject.replace(/^((re|fwd?):\s*)+/i, "") || qsTr("Answer %1").arg(open.messages[open.messages.length - 1].from.name), open.thread) }
    // From a command: ["mail", THREAD], ["todo", ID] or a page.
    // A number from an email or a web link. It goes in the field on the Calls page, and that's all.
    function fillNumber(text) {
        let number = String(text).split(";")[0]
        try { number = decodeURIComponent(number) } catch (e) {}
        number = number.trim()
        if (!phone.bare(number)) { toast(qsTr("That isn't a phone number.")); return }
        view = "calls"
        callsPage.fill(number)
    }
    function openPage(what) {
        const page = what[0] || ""
        if (pages.indexOf(page) < 0) return
        if (page === "mail" && what[1]) openThreadById(what[1])
        else if (page === "todo" && what[1]) { view = "todo"; todoPage.load(); todoPage.wanted = what[1] }
        else view = page
        if (visibility === Window.Minimized) showNormal()
        raise(); requestActivate()
    }
    function loadEvents(quiet) {
        const token = ++eventsToken, first = gridStart(day)
        eventsLoading = true
        ask("cal.events", { start: key(first), end: key(plusDays(first, 42)) }, (r, e) => {
            if (token !== eventsToken) return
            eventsLoading = false
            if (e) { if (!quiet) toast(e); return }
            events = r; loadedRange = key(first)
        })
        ask("cal.events", { start: key(now), end: key(plusDays(now, 8)) }, (r, e) => { if (!e) { soon = r; remind() } })
    }
    onDayChanged: if (key(gridStart(day)) !== loadedRange && folders) monthTimer.restart()
    Timer { id: monthTimer; interval: 120; onTriggered: loadEvents() }
    function stepMonth(n) {
        const last = new Date(day.getFullYear(), day.getMonth() + n + 1, 0).getDate()
        day = new Date(day.getFullYear(), day.getMonth() + n, Math.min(day.getDate(), last))
    }
    function newEvent() {
        const next = new Date(); next.setHours(next.getHours() + 1, 0)
        const from = view === "calendar" ? new Date(day.getFullYear(), day.getMonth(), day.getDate(), next.getHours()) : next
        const to = new Date(from.getTime() + 3600000)
        card.edit({ title: "", start: key(from) + "T" + clock(from), end: key(to) + "T" + clock(to), allDay: false })
    }
    function editEvent(e) { card.edit(e) }
    function planFromMail(plan) {
        if (!open) return
        const p = plan || {}
        const from = p.start ? new Date(p.start) : new Date(new Date().setMinutes(0) + 3600000)
        const to = p.end ? new Date(p.end) : p.allDay ? plusDays(from, 1) : new Date(from.getTime() + 3600000)
        card.edit({ title: (p.title || open.subject).replace(/^((re|fwd?):\s*)+/i, ""), start: key(from) + "T" + clock(from), end: key(to) + "T" + clock(to),
                    allDay: !!p.allDay, location: p.location || "", thread: open.thread })
    }
    function remind() {
        for (const e of soon) {
            const left = (new Date(e.start) - now) / 60000
            if (!e.allDay && left > 0 && left <= 10 && !reminded[e.id]) {
                reminded[e.id] = true
                core.notify(e.title, time(new Date(e.start)) + (e.location ? " · " + e.location : ""))
            }
        }
    }

    function composeTo(mailto) {
        const parts = mailto.slice(7).split("?"), q = {}
        for (const pair of (parts[1] || "").split("&")) { const i = pair.indexOf("="); if (i > 0) q[pair.slice(0, i).toLowerCase()] = decodeURIComponent(pair.slice(i + 1)) }
        compose({ to: decodeURIComponent(parts[0]) || q.to || "", cc: q.cc, subject: q.subject, body: q.body })
    }
    function pickUpWriting() {
        ask("writing.left", {}, (r, e) => {
            if (!r || composing) return
            compose(Object.assign({}, r.letter, { changed: true }))
            toast(r.sending ? qsTr("Pigeon stopped while this was being sent. Check Sent before sending it again.")
                : r.missing.length ? qsTr("Here's the email you were writing. These files are gone: %1").arg(r.missing.join(", ")) : qsTr("Here's the email you were writing."), null, 9000)
        })
    }
    function openSettings() { settings.open() }

    Component.onCompleted: {
        loadAccount()
        checkPages()
        newsPage.start()
        ask("near.saved_folders", {}, (r, e) => { if (r && !folders.address) folders = r })
        loadList()
        loadFolders()
        loadPlans()
        ask("sort.tags", {}, (r, e) => { if (!e && !tags.length) takeTags(r) })
        ask("cal.calendars", {}, (r, e) => { if (!e) calendars = r })
        loadEvents(true)
        loadContacts()
        todoPage.load()
        if (startMailto) composeTo(startMailto); else pickUpWriting()
        if (core.opening.length) Qt.callLater(() => openPage(core.opening))
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: { win.now = new Date(); win.checkMail(); win.remind() } }
    Timer { interval: 300000; running: true; repeat: true; onTriggered: if (!card.visible) win.loadEvents(true) }
    Timer { id: sendTimer; interval: 6000; onTriggered: win.sendNow() }
    Connections { target: core; function onProblem(message) { win.toast(message) } function onAsked(what) { win.openPage(what) } }

    // Keys ----------------------------------------------------------------

    component Key: Shortcut { context: Qt.ApplicationShortcut; enabled: !win.typing }
    component MailKey: Shortcut { context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "mail" }
    component NewsKey: Shortcut { context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "news" }
    component DayKey: Shortcut { context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "calendar" }
    Key { sequence: "1"; onActivated: win.view = "mail" }
    Key { sequence: "2"; onActivated: win.view = "calendar" }
    Key { sequence: "3"; onActivated: win.go("drive") }
    Key { sequence: "4"; onActivated: win.go("life") }
    Key { sequence: "5"; onActivated: win.view = "connections" }
    Key { sequence: "6"; onActivated: win.view = "news" }
    Key { sequence: "7"; onActivated: win.view = "todo" }
    Key { sequence: "8"; onActivated: win.go("calls") }
    component TaskKey: Shortcut { context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "todo" }
    TaskKey { sequences: ["J", "Down"]; onActivated: todoPage.step(1) }
    TaskKey { sequences: ["K", "Up"]; onActivated: todoPage.step(-1) }
    TaskKey { sequences: ["Shift+J", "Alt+Down"]; onActivated: todoPage.shift(1) }
    TaskKey { sequences: ["Shift+K", "Alt+Up"]; onActivated: todoPage.shift(-1) }
    TaskKey { sequence: "Right"; onActivated: todoPage.turn(1) }
    TaskKey { sequence: "Left"; onActivated: todoPage.turn(-1) }
    TaskKey { sequence: "Space"; onActivated: { const t = todoPage.chosen(); if (t) todoPage.tick(t, !t.done) } }
    TaskKey { sequence: "Return"; onActivated: todoPage.press() }
    TaskKey { sequence: "E"; onActivated: todoPage.rewrite() }
    TaskKey { sequences: ["A", "N"]; onActivated: todoPage.quick.forceActiveFocus() }
    TaskKey { sequence: "T"; onActivated: todoPage.setDay(0) }
    TaskKey { sequences: ["Delete", "#"]; onActivated: { const t = todoPage.chosen(); if (t) todoPage.remove(t) } }
    TaskKey { sequence: "Escape"; onActivated: todoPage.close() }
    MailKey { sequence: "T"; onActivated: win.taskFromMail() }
    NewsKey { sequences: ["J", "Down"]; onActivated: newsPage.step(1) }
    NewsKey { sequences: ["K", "Up"]; onActivated: newsPage.step(-1) }
    NewsKey { sequences: ["Space", "Return"]; onActivated: newsPage.press() }
    NewsKey { sequence: "Escape"; onActivated: newsPage.close() }
    NewsKey { sequence: "P"; onActivated: newsPage.browse() }
    component PickKey: Shortcut { context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "news" && newsPage.browsing }
    PickKey { sequence: "F"; onActivated: newsPage.picker.toggle(newsPage.picker.rows[newsPage.picker.current]) }
    PickKey { sequence: "Right"; onActivated: newsPage.picker.turn(1) }
    PickKey { sequence: "Left"; onActivated: newsPage.picker.turn(-1) }
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "life"; onActivated: lifePage.close() }
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: !win.typing && win.view === "connections"; onActivated: linksPage.openId = "" }
    Key { sequence: "C"; onActivated: win.compose() }
    Key { sequence: "N"; enabled: !win.typing && win.view !== "todo"; onActivated: win.newEvent() }
    Key { sequence: "/"; onActivated: { if (win.view === "calls") { if (callsPage.search.visible) { callsPage.search.forceActiveFocus(); callsPage.search.selectAll() } return } if (win.view === "life") { lifePage.search.forceActiveFocus(); lifePage.search.selectAll(); return } if (win.view === "news" && newsPage.browsing) { newsPage.picker.search.forceActiveFocus(); newsPage.picker.search.selectAll(); return } win.view = "mail"; if (mailPage.alone) win.closeThread(); mailPage.search.forceActiveFocus(); mailPage.search.selectAll() } }
    Key { sequence: "F5"; onActivated: { win.loadList(true); win.loadEvents(); if (win.view === "drive") win.loadDrive(); if (win.view === "life") lifePage.load(); if (win.view === "connections") linksPage.load(); if (win.view === "news") newsPage.load(); if (win.view === "calls") callsPage.load() } }
    Key { sequence: "Q"; onActivated: win.close() }
    Key { sequence: "Ctrl+Z"; onActivated: if (win.view === "todo" && !win.undoAction) todoPage.undo(); else win.undo() }
    Key { sequence: ","; onActivated: settings.open() }
    Key { sequences: ["?", "Shift+?"]; onActivated: help.open() }
    // Works from inside a text box too.
    Shortcut { sequence: "Ctrl+K"; context: Qt.ApplicationShortcut; enabled: !win.composing && !win.covered; onActivated: searchCard.toggle() }
    MailKey { sequences: ["J", "Down"]; onActivated: win.openAt(win.current + 1) }
    MailKey { sequences: ["K", "Up"]; onActivated: win.openAt(win.current - 1) }
    MailKey { sequences: ["Space", "Return"]; onActivated: win.openAt(Math.max(0, win.current)) }
    MailKey { sequence: "E"; enabled: !win.typing && win.view === "mail" && win.openFolder === "inbox"; onActivated: win.moveOpen("archive") }
    MailKey { sequences: ["Delete", "#"]; enabled: !win.typing && win.view === "mail" && win.openFolder !== "trash"; onActivated: win.moveOpen("trash") }
    MailKey { sequence: "S"; onActivated: win.toggleStar() }
    MailKey { sequence: "U"; onActivated: win.markUnread() }
    MailKey { sequence: "R"; onActivated: win.reply(false) }
    MailKey { sequence: "A"; onActivated: win.reply(true) }
    MailKey { sequence: "F"; onActivated: win.forward() }
    MailKey { sequence: "B"; onActivated: win.openSnooze(mailPage.reader.snoozeButton) }
    MailKey { sequence: "D"; onActivated: win.planFromMail(mailPage.reader.plan) }
    DayKey { sequence: "Left"; onActivated: win.day = win.plusDays(win.day, -1) }
    DayKey { sequence: "Right"; onActivated: win.day = win.plusDays(win.day, 1) }
    DayKey { sequence: "Up"; onActivated: win.day = win.plusDays(win.day, -7) }
    DayKey { sequence: "Down"; onActivated: win.day = win.plusDays(win.day, 7) }
    DayKey { sequence: "PgUp"; onActivated: win.stepMonth(-1) }
    DayKey { sequence: "PgDown"; onActivated: win.stepMonth(1) }
    DayKey { sequence: "A"; onActivated: calendarPage.quick.forceActiveFocus() }
    DayKey { sequence: "T"; onActivated: win.day = win.midnight(new Date()) }
    DayKey { sequences: ["Space", "Return"]; onActivated: { const e = win.eventsOn(win.day, win.events); if (e.length) win.editEvent(e[0]); else win.newEvent() } }
    Shortcut { sequence: "Ctrl+Return"; context: Qt.ApplicationShortcut; enabled: win.composing || card.visible; onActivated: card.visible ? card.save() : win.queueSend() }
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: win.composing && !card.visible; onActivated: win.closeCompose() }
    MailKey { sequence: "Escape"; onActivated: if (mailPage.reader.looking) mailPage.reader.looking = null; else if (win.open || win.openRow || win.threadLoading) win.closeThread(); else win.clearSearch() }
    Key { sequence: "I"; enabled: !win.typing && win.account.ai.on; onActivated: { win.view = "mail"; if (mailPage.alone) win.closeThread(); win.aiSearch = true; mailPage.search.forceActiveFocus(); mailPage.search.selectAll() } }

    // Layout --------------------------------------------------------------

    component SideItem: Rectangle {
        id: side
        property string text: ""
        property string icon: ""
        property color dot: "transparent"
        property string badge: ""
        property bool on: false
        // For tags: whether their emails appear in the inbox.
        property bool canHide: false
        property bool shown: true
        signal toggled()
        signal clicked()
        width: parent ? parent.width : 0
        height: 34
        radius: 17
        color: on ? win.veil(.13) : sideHover.hovered ? win.veil(.06) : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: clicked()
        Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; visible: side.icon !== ""; name: side.icon; size: 18; filled: side.on; color: side.on ? win.ink : win.soft }
        Rectangle { x: 17; anchors.verticalCenter: parent.verticalCenter; visible: side.icon === ""; width: 8; height: 8; radius: 4; color: side.shown ? side.dot : "transparent"; border.width: 1.5; border.color: side.dot }
        Text { anchors { left: parent.left; right: count.left; leftMargin: 40; rightMargin: 6; verticalCenter: parent.verticalCenter } text: side.text; textFormat: Text.PlainText; color: side.on ? win.ink : win.soft; font.pixelSize: 14; font.weight: side.on ? Font.DemiBold : Font.Normal; elide: Text.ElideRight }
        Text { id: count; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } visible: !eye.visible; text: side.badge; color: win.soft; font.pixelSize: 12 }
        HoverHandler { id: sideHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: side.clicked() }
        IconBtn { id: eye; objectName: "eye"; visible: side.canHide && sideHover.hovered; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } size: 28; icon: side.shown ? "visibility" : "visibility_off"; tip: side.shown ? qsTr("Hide from inbox") : qsTr("Show in inbox"); onClicked: side.toggled() }
    }
    function number(n) { return n ? n.toLocaleString(Qt.locale(), "f", 0) : "" }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            anchors.fill: parent
            spacing: 0

            ColumnLayout {
                Layout.preferredWidth: 208
                Layout.maximumWidth: 208
                Layout.fillHeight: true
                Layout.margins: 14
                Layout.rightMargin: 0
                spacing: 14
                RowLayout {
                    spacing: 6
                    // Mail, calendar, Drive or Life
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 20
                        color: win.veil(.07)
                        id: tabs
                        readonly property var shown: [["mail", "mail", qsTr("Mail")], ["calendar", "calendar_month", qsTr("Calendar")], ["drive", "cloud", "Drive"], ["life", "person_book", qsTr("Life")]].filter(t => win.pages.indexOf(t[0]) >= 0)
                        Rectangle {
                            readonly property int at: tabs.shown.findIndex(t => t[0] === win.view)
                            visible: at >= 0
                            x: 3 + Math.max(0, at) * width
                            y: 3
                            width: (parent.width - 6) / tabs.shown.length
                            height: 34
                            radius: 17
                            color: win.veil(.14)
                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                        Row {
                            anchors { fill: parent; leftMargin: 3; rightMargin: 3 }
                            Repeater {
                                model: tabs.shown
                                Item {
                                    id: half
                                    required property var modelData
                                    width: parent.width / tabs.shown.length
                                    height: parent.height
                                    Accessible.role: Accessible.Button
                                    Accessible.name: modelData[2]
                                    Icon { anchors.centerIn: parent; name: half.modelData[1]; size: 20; filled: win.view === half.modelData[0]; color: filled ? win.ink : win.soft }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: win.view = half.modelData[0] }
                                }
                            }
                        }
                    }
                    IconBtn { size: 40; on: true; icon: "edit"; tip: qsTr("Write email"); onClicked: win.compose() }
                }
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: boxes.height
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: boxes
                        width: parent.width
                        spacing: 2
                        Repeater {
                            model: (win.allFolders ? ["inbox", "sent", "drafts", "starred", "archive", "spam", "trash"] : ["inbox", "sent", "drafts"]).filter(r => win.folders.roles[r])
                            SideItem {
                                required property string modelData
                                text: win.roleNames[modelData]
                                icon: ({ inbox: "inbox", sent: "send", drafts: "draft", starred: "star", archive: "all_inbox", spam: "report", trash: "delete" })[modelData]
                                badge: modelData === "inbox" ? win.number(win.inboxUnread) : ""
                                on: win.view === "mail" && win.folder === modelData && !win.query
                                onClicked: win.goFolder(modelData)
                            }
                        }
                        SideItem {
                            objectName: "snoozedFolder"
                            visible: win.plans.length > 0 || win.folder === "snoozed"
                            text: qsTr("Snoozed")
                            icon: "snooze"
                            badge: win.number(win.plans.length)
                            on: win.view === "mail" && win.folder === "snoozed" && !win.query
                            onClicked: win.goFolder("snoozed")
                        }
                        Repeater {
                            model: win.allFolders ? win.folders.labels : []
                            SideItem {
                                required property var modelData
                                text: modelData.name
                                icon: "label"
                                on: win.view === "mail" && win.folder === modelData.id && !win.query
                                onClicked: win.goFolder(modelData.id)
                            }
                        }
                        SideItem { text: win.allFolders ? qsTr("Less") : qsTr("More"); icon: win.allFolders ? "expand_less" : "expand_more"; onClicked: win.allFolders = !win.allFolders }
                        Item { width: 1; height: 14 }
                        Item {
                            visible: win.tags.length > 0 || win.sorting
                            width: parent.width
                            height: 32
                            Text {
                                x: 14; anchors.verticalCenter: parent.verticalCenter
                                text: win.sortLeft > 0 ? qsTr("Sorting, %n senders left", "", win.sortLeft) : win.tags.length ? qsTr("Tags") : qsTr("Sorting…")
                                color: win.soft; font.pixelSize: 12
                            }
                            IconBtn { visible: win.tags.length > 0; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } size: 30; icon: "settings"; ink: win.soft; tip: qsTr("Choose what's in the inbox"); onClicked: settings.open() }
                        }
                        Repeater {
                            model: win.tags.filter(t => t.total > 0)
                            SideItem {
                                required property var modelData
                                text: modelData.name
                                dot: win.tint(modelData.color)
                                canHide: true
                                shown: modelData.shown
                                onToggled: win.showTag(modelData.id, !modelData.shown)
                                badge: win.number(modelData.unread)
                                on: win.view === "mail" && win.folder === "tag:" + modelData.id && !win.query
                                onClicked: win.goFolder("tag:" + modelData.id)
                            }
                        }
                    }
                }
                Rectangle {
                    visible: win.uploads.length > 0
                    Layout.fillWidth: true
                    implicitHeight: 58
                    radius: 16
                    color: win.veil(.06)
                    readonly property real part: win.uploadNow.total ? win.uploadNow.done / win.uploadNow.total : 0
                    Text { x: 14; y: 10; width: parent.width - 56; text: win.uploadNow.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                    Text { x: 14; y: 28; text: qsTr("Uploading, %1%").arg(Math.round(parent.part * 100)) + (win.uploads.length > 1 ? "  +" + (win.uploads.length - 1) : ""); color: win.soft; font.pixelSize: 12 }
                    Rectangle { x: 14; y: 48; width: parent.width - 28; height: 3; radius: 1.5; color: win.veil(.12) }
                    Rectangle { x: 14; y: 48; width: (parent.width - 28) * parent.part; height: 3; radius: 1.5; color: theme.accent }
                    IconBtn { anchors { right: parent.right; rightMargin: 8; top: parent.top; topMargin: 8 } size: 30; icon: "close"; tip: qsTr("Stop uploading"); onClicked: win.stopUploads() }
                }
                // Gmail can't be reached: said once, here, for as long as it lasts.
                Rectangle {
                    visible: !!win.trouble
                    Layout.fillWidth: true
                    implicitHeight: troubleText.implicitHeight + 24
                    radius: 16
                    color: win.veil(.06)
                    Accessible.role: Accessible.AlertMessage
                    Accessible.name: troubleText.text
                    Icon { x: 12; y: 11; name: win.trouble && win.trouble.kind === "signin" ? "key_off" : "cloud_off"; size: 18; color: win.warn }
                    Text { id: troubleText; x: 40; y: 12; width: parent.width - 40 - 40; text: !win.trouble ? "" : win.trouble.kind === "signin" ? win.trouble.text : qsTr("Can't reach Gmail. Showing saved mail."); color: win.ink; font.pixelSize: 12; lineHeight: 1.15; wrapMode: Text.Wrap }
                    IconBtn { anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 5 } size: 30; readonly property bool out: win.known && win.account.address === ""; icon: out ? "login" : "refresh"; tip: out ? qsTr("Sign in") : qsTr("Try again"); onClicked: out ? hello.later = false : win.tryAgain() }
                }
                SideItem { Layout.fillWidth: true; Layout.bottomMargin: -12; text: qsTr("To-do"); icon: "checklist"; badge: win.number(todoPage.dueNow); on: win.view === "todo"; onClicked: win.view = "todo" }
                SideItem { visible: win.pages.indexOf("calls") >= 0; Layout.fillWidth: true; Layout.bottomMargin: -12; text: qsTr("Calls"); icon: "call"; badge: phone.live && !phone.ringing && phone.now.state === "active" ? phone.stage : phone.talk ? qsTr("Not saved") : ""; on: win.view === "calls"; onClicked: win.view = "calls" }
                SideItem { Layout.fillWidth: true; Layout.bottomMargin: -12; text: qsTr("News"); icon: "rss_feed"; badge: win.number(newsPage.unread); on: win.view === "news"; onClicked: win.view = "news" }
                SideItem { Layout.fillWidth: true; text: qsTr("Connections"); icon: "hub"; on: win.view === "connections"; onClicked: win.view = "connections" }
                // What's next, always in sight of the mail.
                Repeater {
                    model: win.view === "mail" ? win.soon.filter(e => new Date(e.end) > win.now).slice(0, 1) : []
                    Rectangle {
                        id: next
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: 16
                        color: win.veil(nextHover.hovered ? .1 : .06)
                        Rectangle { x: 14; y: 15; width: 8; height: 8; radius: 4; color: next.modelData.color }
                        Text { x: 32; y: 9; width: parent.width - 42; text: next.modelData.title; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Text { x: 32; y: 28; width: parent.width - 42; text: { const d = new Date(next.modelData.start); return win.say(d, "ddd d MMM", translator.language) + (next.modelData.allDay ? "" : ", " + win.time(d)) } color: win.soft; font.pixelSize: 12; elide: Text.ElideRight }
                        HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { win.day = win.midnight(new Date(next.modelData.start)); win.view = "calendar"; win.editEvent(next.modelData) } }
                    }
                }
            }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: 0
              CallBar { visible: phone.live && win.view !== "calls"; Layout.fillWidth: true; Layout.margins: 10; Layout.bottomMargin: 0 }
              Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                MailPage { id: mailPage; anchors.fill: parent; visible: win.view === "mail" }
                ComposePane {
                    id: composer
                    visible: win.composing && win.view === "mail"
                    anchors { top: parent.top; right: parent.right; bottom: parent.bottom; margins: 10 }
                    width: parent.width - (mailPage.alone ? 20 : mailPage.listWidth + 10)
                }
                CalendarPage { id: calendarPage; anchors.fill: parent; visible: win.view === "calendar" }
                DrivePage { anchors.fill: parent; visible: win.view === "drive" }
                LifePage { id: lifePage; anchors.fill: parent; visible: win.view === "life" }
                NewsPage { id: newsPage; anchors.fill: parent; visible: win.view === "news" }
                TodoPage { id: todoPage; anchors.fill: parent; visible: win.view === "todo" }
                ConnectionsPage { id: linksPage; anchors.fill: parent; visible: win.view === "connections" }
                CallsPage { id: callsPage; anchors.fill: parent; visible: win.view === "calls" }
              }
            }
        }

        Welcome { id: hello; anchors.fill: parent; z: 5 }
        Rectangle {
            id: note
            objectName: "note"
            property alias text: noteText.text
            visible: false
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: win.composing && win.view === "mail" ? 84 : 24 }
            width: Math.min(noteRow.implicitWidth + 40, parent.width - 40)
            height: Math.max(44, noteText.implicitHeight + 24)
            color: win.raised
            radius: 22
            Accessible.role: Accessible.AlertMessage
            Accessible.name: text
            RowLayout {
                id: noteRow
                anchors { fill: parent; leftMargin: 20; rightMargin: 20 }
                spacing: 16
                Text { id: noteText; Layout.fillWidth: true; Layout.maximumWidth: 560; color: win.ink; font.pixelSize: 14; wrapMode: Text.Wrap }
                Text {
                    visible: !!win.undoAction
                    text: qsTr("Undo"); color: theme.accent; font.pixelSize: 14; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Button
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.undo() }
                }
            }
            Timer { id: noteTimer; onTriggered: { note.visible = false; win.undoAction = null } }
        }
    }

    Phone { id: phone }
    SearchCard { id: searchCard }
    EventCard { id: card; onClosed: if (!win.composing) mailPage.takeFocus(); else composer.takeFocus() }

    Sheet {
        id: tagMenu
        Instantiator {
            model: win.tags
            SheetItem { required property var modelData; text: modelData.name; dot: win.tint(modelData.color); onTriggered: win.chooseTag(modelData.id) }
            onObjectAdded: (index, item) => tagMenu.insertItem(index, item)
            onObjectRemoved: (index, item) => tagMenu.removeItem(item)
        }
        SheetItem { text: qsTr("New tag"); icon.name: "add"; onTriggered: { tagName.text = ""; newTag.open() } }
    }
    Sheet {
        id: laterMenu
        objectName: "laterMenu"
        property var times: []
        width: 290
        Instantiator {
            model: laterMenu.times
            SheetItem { required property var modelData; text: modelData[0]; note: (win.key(modelData[1]) === win.key(win.now) ? "" : win.say(modelData[1], "ddd d MMM", translator.language) + ", ") + win.time(modelData[1]); onTriggered: win.snoozeOpen(modelData[1]) }
            onObjectAdded: (index, item) => laterMenu.insertItem(index, item)
            onObjectRemoved: (index, item) => laterMenu.removeItem(item)
        }
        SheetItem { text: qsTr("Pick a time"); icon.name: "event"; onTriggered: pickTime.start() }
        SheetItem { text: win.openPlan && win.openPlan.back ? qsTr("Take it off the top") : win.openPlan && win.openPlan.kind === "reply" ? qsTr("Don't remind me") : qsTr("Back to the inbox now"); icon.name: "close"; shown: !!win.openPlan; onTriggered: win.forgetPlan() }
        SheetItem { text: qsTr("Only here. Gmail and your phone won't know."); enabled: false }
    }
    Sheet {
        id: replyMenu
        objectName: "replyMenu"
        property int chosen: 0
        width: 290
        SheetItem { text: qsTr("If nobody replies, remind me"); enabled: false }
        Instantiator {
            model: [2, 4, 7, 14]
            onObjectAdded: (index, item) => replyMenu.insertItem(index + 1, item)
            onObjectRemoved: (index, item) => replyMenu.removeItem(item)
            SheetItem { required property int modelData; text: qsTr("After %n days", "", modelData); icon.name: replyMenu.chosen === modelData ? "check" : "notifications"; note: win.say(win.plusDays(win.now, modelData), "ddd d MMM", translator.language); onTriggered: win.pickDays(modelData) }
        }
        SheetItem { text: qsTr("Don't remind me"); icon.name: "close"; shown: replyMenu.chosen !== 0; onTriggered: win.pickDays(0) }
        SheetItem { text: qsTr("If Pigeon is closed, you hear it when it opens."); enabled: false }
    }
    Popup {
        id: pickTime
        objectName: "pickTime"
        property string problem: ""
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 20
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        function start() { problem = ""; onDay.text = win.key(win.plusDays(new Date(), 1)); onTime.text = "08:00"; open(); onDay.forceActiveFocus(); onDay.selectAll() }
        function done() {
            const when = new Date(onDay.text + "T" + onTime.text.padStart(5, "0"))
            if (!/^\d{4}-\d{2}-\d{2}$/.test(onDay.text) || isNaN(when) || win.key(when) !== onDay.text) { problem = qsTr("Write the date like 2027-01-31."); return }
            if (when <= new Date()) { problem = qsTr("Pick a time that's still to come."); return }
            close(); win.snoozeOpen(when)
        }
        contentItem: ColumnLayout {
            spacing: 12
            Text { text: qsTr("Bring it back"); color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold }
            RowLayout {
                spacing: 8
                Field { id: onDay; Layout.preferredWidth: 170; Accessible.name: qsTr("Start date"); onAccepted: pickTime.done() }
                Field { id: onTime; Layout.preferredWidth: 110; Accessible.name: qsTr("Start time"); onAccepted: pickTime.done() }
            }
            Text { visible: text !== ""; text: pickTime.problem; color: win.warn; font.pixelSize: 13 }
            RowLayout {
                Btn { text: qsTr("Snooze"); primary: true; onClicked: pickTime.done() }
                Btn { text: qsTr("Cancel"); quiet: true; onClicked: pickTime.close() }
            }
        }
    }
    Popup {
        id: newTag
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 20
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        onOpened: tagName.forceActiveFocus()
        function make() {
            if (!tagName.text.trim()) return
            win.ask("sort.new_tag", { name: tagName.text }, (r, e) => { if (e) win.toast(e); else { newTag.close(); win.chooseTag(r.id) } })
        }
        contentItem: ColumnLayout {
            spacing: 12
            Field { id: tagName; Layout.preferredWidth: 280; maximumLength: 30; placeholderText: qsTr("Tag name"); onAccepted: newTag.make() }
            RowLayout {
                Btn { text: qsTr("Add tag"); primary: true; onClicked: newTag.make() }
                Btn { text: qsTr("Cancel"); quiet: true; onClicked: newTag.close() }
            }
        }
    }

    Popup {
        id: leaveCard
        objectName: "leaveCard"
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 22
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        contentItem: ColumnLayout {
            spacing: 6
            Text { Layout.preferredWidth: 360; text: win.leaving ? qsTr("Unsubscribe from %1?").arg(win.leaving.name) : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
            Text {
                Layout.preferredWidth: 360; Layout.bottomMargin: 10
                text: !win.leaving ? "" : (win.leaving.kind === "web" ? qsTr("This opens %1 in your browser. The sender will know you're reading their emails.") : qsTr("This starts an email to %1. You look it over and send it.")).arg(win.leaving.where)
                textFormat: Text.PlainText; color: win.soft; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap
            }
            RowLayout {
                Btn { text: win.leaving && win.leaving.kind === "web" ? qsTr("Open the page") : qsTr("Write the email"); primary: true; onClicked: win.leaveNow() }
                Btn { text: qsTr("Cancel"); quiet: true; onClicked: leaveCard.close() }
            }
        }
    }

    Popup {
        id: settings
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 22
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        contentItem: ColumnLayout {
            spacing: 4
            Text { text: qsTr("In your inbox"); color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold }
            Text { text: qsTr("Tags that are off stay in the sidebar."); color: win.soft; font.pixelSize: 13; Layout.bottomMargin: 10 }
            ListView {
                id: choices
                Layout.preferredWidth: 340
                Layout.preferredHeight: Math.min(contentHeight, win.height - 380)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.tags
                delegate: AbstractButton {
                    id: choice
                    required property var modelData
                    width: choices.width
                    height: 40
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: modelData.name
                    Accessible.checked: modelData.shown
                    onClicked: win.showTag(modelData.id, !modelData.shown)
                    background: Rectangle { radius: 12; color: choice.hovered || choice.visualFocus ? win.veil(.07) : "transparent" }
                    contentItem: Item {
                        Rectangle { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: win.tint(choice.modelData.color) }
                        Text { x: 34; width: parent.width - 160; anchors.verticalCenter: parent.verticalCenter; text: choice.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight }
                        Text { anchors { right: knob.left; rightMargin: 14; verticalCenter: parent.verticalCenter } text: win.number(choice.modelData.total); color: win.soft; font.pixelSize: 12 }
                        Rectangle {
                            id: knob
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            width: 40; height: 22; radius: 11
                            color: choice.modelData.shown ? theme.accent : win.veil(.16)
                            Rectangle { x: choice.modelData.shown ? 21 : 3; y: 3; width: 16; height: 16; radius: 8; color: choice.modelData.shown ? theme.accentForeground : win.soft }
                        }
                    }
                }
            }
            RowLayout {
                visible: win.sortRepeats > 0
                Layout.topMargin: 8
                Layout.preferredWidth: 340
                spacing: 12
                Text {
                    Layout.fillWidth: true; Layout.leftMargin: 12
                    text: win.sortAgain > 0 ? qsTr("Sorting, %n senders left", "", win.sortAgain) : qsTr("AI looks at %n senders again. Tags you picked stay.", "", win.sortRepeats)
                    color: win.soft; font.pixelSize: 13; lineHeight: 1.1; wrapMode: Text.Wrap
                }
                Btn { objectName: "sortAgain"; text: win.sortAgain > 0 ? qsTr("Stop") : qsTr("Sort again"); onClicked: win.sortEverythingAgain(win.sortAgain === 0) }
            }
            Toggle {
                visible: win.account.ai.list.length > 0
                Layout.topMargin: 10; Layout.preferredWidth: 340; Layout.leftMargin: 12; Layout.rightMargin: 10
                text: qsTr("Sort and search with AI")
                note: qsTr("It gets names, addresses, dates and subject lines.")
                on: win.account.ai.on
                onClicked: win.useAi(!win.account.ai.on)
            }
            AiPicker { visible: win.account.ai.on && win.account.ai.list.length > 1; Layout.preferredWidth: 340; use: win.account.ai.use; onPicked: id => win.useAi(true, id) }
            RowLayout {
                visible: win.account.address !== ""
                Layout.topMargin: 8; Layout.preferredWidth: 340
                Text { Layout.fillWidth: true; Layout.leftMargin: 12; text: win.account.address; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideMiddle }
                Btn { objectName: "anotherAccount"; quiet: true; text: qsTr("Switch"); onClicked: { settings.close(); hello.byPassword = false; hello.another = true } }
                Btn { objectName: "signOut"; property bool sure: false; text: sure ? qsTr("Sign out and forget saved mail?") : qsTr("Sign out"); onClicked: if (sure) win.signOut(); else sure = true; onVisibleChanged: sure = false }
            }
            Btn { Layout.topMargin: 10; text: qsTr("Done"); primary: true; onClicked: settings.close() }
        }
    }

    Popup {
        id: help
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        padding: 24
        background: Rectangle { color: win.sheet; radius: 22 }
        Overlay.modal: Rectangle { color: "#80000000" }
        contentItem: ColumnLayout {
            spacing: 14
            Text { text: qsTr("Keyboard shortcuts"); color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold }
            GridLayout {
                columns: 4
                columnSpacing: 18
                rowSpacing: 8
                Repeater {
                    model: ["1 / 2 / 3 / 4", qsTr("Mail / Calendar / Drive / Life"), "5 / 6 / 7 / 8", qsTr("Connections / News / To-do / Calls"), "P / F", qsTr("In News: popular feeds / follow"), "C", qsTr("Write email"), "J / K", qsTr("Next / previous email"), "N", qsTr("New event"),
                            "R / A", qsTr("Reply / reply all"), "F", qsTr("Forward"), "E", qsTr("Archive"), "Del", qsTr("Delete"),
                            "B", qsTr("Snooze"), "S", qsTr("Star"), "U", qsTr("Mark unread"), "D", qsTr("Add to calendar"), "T", qsTr("Add an email to to-do"), "A", qsTr("In To-do: add a task"), "Space", qsTr("In To-do: done"), "Shift+J / K", qsTr("In To-do: move down / up"), "/", qsTr("Search"), "Ctrl+K", qsTr("Search everything"), "I", qsTr("Search with AI"), "Esc", qsTr("Close"),
                            "Ctrl+Enter", qsTr("Send or save"), "Ctrl+Z", qsTr("Undo"), "A", qsTr("In Calendar: add an event"), "T", qsTr("Go to today"), "PgUp / PgDn", qsTr("Change month"),
                            "F5", qsTr("Refresh"), ",", qsTr("Choose what's in the inbox"), "Q", qsTr("Quit")]
                    Text {
                        required property string modelData
                        required property int index
                        text: modelData
                        color: index % 2 ? win.soft : win.ink
                        font.pixelSize: 14
                    }
                }
            }
            Btn { text: qsTr("Close"); onClicked: help.close() }
        }
    }
}
