import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Adding, viewing and changing one event.
Popup {
    id: card
    objectName: "eventCard"
    property var event: ({})
    property bool sure: false
    readonly property bool isNew: !event.href
    readonly property bool locked: !isNew && !event.editable
    readonly property var repeats: ["", "daily", "weekly", "monthly", "yearly"]
    readonly property string repeating: repeats[repeat.currentIndex] || ""
    property string problem: ""
    property bool saving: false
    signal added()

    modal: true
    focus: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(480, win.width - 40)
    padding: 22
    closePolicy: Popup.CloseOnEscape
    background: Rectangle { color: win.sheet; radius: 22 }
    Overlay.modal: Rectangle { color: "#80000000" }

    function edit(e) {
        event = e; sure = false; problem = ""; saving = false
        title.text = e.title || ""
        allDay.checked = !!e.allDay
        startDay.text = e.start.slice(0, 10); startTime.text = e.start.slice(11, 16)
        // An all-day event ends on the morning after; show its last day instead.
        endDay.text = e.allDay ? win.key(win.plusDays(new Date(e.end), -1)) : e.end.slice(0, 10)
        endTime.text = e.end.slice(11, 16)
        place.text = e.location || ""; notes.text = e.notes || ""
        repeat.currentIndex = e.href ? 0 : Math.max(0, repeats.indexOf(e.repeat || ""))
        const options = win.calendars.filter(c => c.editable)
        calendar.model = options
        calendar.currentIndex = Math.max(0, options.findIndex(c => c.href === win.lastCalendar))
        open()
        if (isNew) { title.forceActiveFocus(); title.selectAll() }
    }
    function values() {
        const day = /^\d{4}-\d{2}-\d{2}$/, time = /^([01]?\d|2[0-3]):[0-5]\d$/
        const okDay = t => day.test(t) && win.key(new Date(t + "T00:00")) === t
        if (!title.text.trim()) return fail(qsTr("Give the event a name first."), title)
        if (!okDay(startDay.text)) return fail(qsTr("Write the date like 2027-01-31."), startDay)
        if (!okDay(endDay.text)) return fail(qsTr("Write the date like 2027-01-31."), endDay)
        const out = { title: title.text.trim(), allDay: allDay.checked, location: place.text, notes: notes.text }
        if (allDay.checked) {
            if (endDay.text < startDay.text) return fail(qsTr("The event ends before it starts."), endDay)
            out.start = startDay.text + "T00:00"
            out.end = win.key(win.plusDays(new Date(endDay.text + "T00:00"), 1)) + "T00:00"
            return out
        }
        if (!time.test(startTime.text)) return fail(qsTr("Write the time like 15:30."), startTime)
        if (!time.test(endTime.text)) return fail(qsTr("Write the time like 15:30."), endTime)
        out.start = startDay.text + "T" + startTime.text.padStart(5, "0")
        out.end = endDay.text + "T" + endTime.text.padStart(5, "0")
        if (out.end < out.start) return fail(qsTr("The event ends before it starts."), endTime)
        return out
    }
    function fail(text, field) { problem = text; if (field) field.forceActiveFocus(); return null }
    function save() {
        if (locked || saving) return
        const v = values()
        if (!v) return
        problem = ""; saving = true
        if (isNew) {
            v.repeat = repeating
            v.calendar = calendar.model[calendar.currentIndex] ? calendar.model[calendar.currentIndex].href : ""
            v.thread = event.thread || ""
            win.lastCalendar = v.calendar
            win.ask("cal.add", v, done(qsTr("Added to your calendar.")))
        } else {
            v.href = event.href; v.was = event.start; v.etag = event.etag
            win.ask("cal.update", v, done(qsTr("Event saved.")))
        }
    }
    function done(text) {
        return (result, error) => {
            saving = false
            if (error) { problem = error; return }
            if (isNew) added()
            close(); win.toast(text); win.loadEvents()
        }
    }
    function remove(only) {
        saving = true
        const old = event
        win.ask("cal.delete", { href: old.href, only: only ? old.start : "", etag: old.etag }, (result, error) => {
            saving = false
            if (error) { problem = error; return }
            close(); win.loadEvents()
            win.toast(qsTr("Event deleted."), result.undo ? () => win.ask("cal.restore", { href: result.href, text: result.undo }, (r, e) => { if (e) win.toast(e); win.loadEvents() }) : null)
        })
    }
    // Keep the length when the start moves, as people expect.
    property string lastStart: ""
    function shiftEnd() {
        const a = new Date(lastStart), b = new Date(startDay.text + "T" + startTime.text), e = new Date(endDay.text + "T" + endTime.text)
        if (isNaN(a) || isNaN(b) || isNaN(e)) return
        const moved = new Date(e.getTime() + (b - a))
        endDay.text = win.key(moved); endTime.text = win.clock(moved)
        lastStart = startDay.text + "T" + startTime.text
    }
    onOpened: lastStart = startDay.text + "T" + startTime.text

    contentItem: ColumnLayout {
        spacing: 10
        Field { id: title; Layout.fillWidth: true; placeholderText: qsTr("Event name"); font.pixelSize: 17; implicitHeight: 42; readOnly: card.locked; onAccepted: card.save() }
        GridLayout {
            columns: 3
            columnSpacing: 8
            rowSpacing: 8
            Text { text: qsTr("Starts"); color: win.soft; font.pixelSize: 13; Layout.preferredWidth: 60 }
            Field { id: startDay; Layout.fillWidth: true; Accessible.name: qsTr("Start date"); readOnly: card.locked; onEditingFinished: card.shiftEnd() }
            Field { id: startTime; Layout.preferredWidth: 110; opacity: allDay.checked ? 0 : 1; enabled: !allDay.checked; Accessible.name: qsTr("Start time"); readOnly: card.locked; onEditingFinished: card.shiftEnd() }
            Text { text: qsTr("Ends"); color: win.soft; font.pixelSize: 13 }
            Field { id: endDay; Layout.fillWidth: true; Accessible.name: qsTr("End date"); readOnly: card.locked }
            Field { id: endTime; Layout.preferredWidth: 110; opacity: allDay.checked ? 0 : 1; enabled: !allDay.checked; Accessible.name: qsTr("End time"); readOnly: card.locked }
        }
        CheckBox {
            id: allDay
            enabled: !card.locked
            text: qsTr("All day")
            spacing: 8
            padding: 0
            contentItem: Text { text: allDay.text; color: win.ink; font.pixelSize: 14; leftPadding: 28; verticalAlignment: Text.AlignVCenter }
            indicator: Rectangle {
                width: 20; height: 20; y: (allDay.height - height) / 2; radius: 7
                color: allDay.checked ? theme.accent : win.veil(.12)
                border.width: allDay.activeFocus ? 2 : 0
                border.color: win.ink
                Icon { anchors.centerIn: parent; visible: allDay.checked; name: "check"; color: theme.accentForeground; size: 15 }
            }
        }
        Field { id: place; Layout.fillWidth: true; placeholderText: qsTr("Place"); readOnly: card.locked }
        ScrollView {
            Layout.fillWidth: true
            Layout.preferredHeight: 84
            TextArea {
                id: notes
                readOnly: card.locked
                wrapMode: TextArea.Wrap
                textFormat: TextEdit.PlainText
                color: win.ink; font.pixelSize: 14
                placeholderText: qsTr("Notes"); placeholderTextColor: win.soft
                selectionColor: theme.accent
                KeyNavigation.priority: KeyNavigation.BeforeItem
                KeyNavigation.tab: repeat
                leftPadding: 14; topPadding: 10
                background: Rectangle { color: win.veil(notes.activeFocus ? .11 : .06); border.width: notes.activeFocus ? 2 : 0; border.color: theme.accent; radius: 12 }
            }
        }
        RowLayout {
            visible: card.isNew
            spacing: 8
            Picker { id: repeat; Layout.fillWidth: true; Accessible.name: qsTr("Repeat"); model: [qsTr("Doesn't repeat"), qsTr("Every day"), qsTr("Every week"), qsTr("Every month"), qsTr("Every year")] }
            Picker { id: calendar; Layout.fillWidth: true; Accessible.name: qsTr("Calendar"); textRole: "name"; visible: count > 1 }
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            wrapMode: Text.Wrap
            color: card.problem ? win.warn : win.soft
            font.pixelSize: 13
            text: card.problem ? card.problem
                : card.locked ? qsTr("This is in \"%1\", which you can't change.").arg(card.event.calendar)
                : card.sure && card.event.repeats ? qsTr("Delete just this one, or every one?")
                : !card.isNew && card.event.repeats ? qsTr("This repeats. Changes apply to every one of them.")
                : !card.isNew && card.event.guests ? qsTr("Google may tell the guests about changes.") : ""
        }
        RowLayout {
            spacing: 8
            Btn { visible: !card.locked && !card.sure; enabled: !card.saving; text: card.saving ? qsTr("Saving…") : card.isNew ? qsTr("Add event") : qsTr("Save"); primary: true; onClicked: card.save() }
            Btn { visible: !card.isNew && !!card.event.thread && !card.sure; text: qsTr("Open email"); onClicked: { card.close(); win.openThreadById(card.event.thread) } }
            Btn { visible: card.sure; enabled: !card.saving; text: qsTr("Just this one"); onClicked: card.remove(true) }
            Btn { visible: card.sure; enabled: !card.saving; text: qsTr("Every one"); onClicked: card.remove(false) }
            Btn { visible: !card.isNew && !card.locked && !card.sure; enabled: !card.saving; text: qsTr("Delete"); onClicked: { if (card.event.repeats) { card.problem = ""; card.sure = true } else card.remove(false) } }
            Item { Layout.fillWidth: true }
            Btn { text: card.locked ? qsTr("Close") : qsTr("Cancel"); quiet: true; onClicked: card.close() }
        }
    }
}
