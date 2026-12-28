import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

RowLayout {
    id: page
    objectName: "calendarPage"
    spacing: 10
    readonly property date first: win.gridStart(win.day)
    readonly property var dayEvents: win.eventsOn(win.day, win.events).concat(win.tasksOn(win.day, win.tasks))
    readonly property alias quick: quickField

    // Typing an event -------------------------------------------------------

    property var read: null           // What the typed text means: { typed, on, title, start, end, allDay, repeat, problem }
    property string failed: ""        // Why the last one wasn't added.
    property bool saving: false
    property string inForm: ""        // The words that were taken to the full form.
    readonly property string problem: failed || (read && read.problem ? translator.say(read.problem) : "")

    function understand(then) {
        const typed = quickField.text.trim(), on = win.key(win.day)
        failed = ""
        if (!typed) { read = null; return }
        win.ask("todo.read_event", { text: typed, day: on }, (r, e) => {
            if (e) { win.toast(e); return }
            if (quickField.text.trim() !== typed || win.key(win.day) !== on) return
            read = Object.assign({ typed: typed, on: on }, r)
            if (then) then()
        })
    }
    function upToDate() { return !!read && read.typed === quickField.text.trim() && read.on === win.key(win.day) }
    function addNow() {
        if (saving || !quickField.text.trim()) return
        if (!upToDate()) { understand(addNow); return }
        if (read.problem) return
        const plan = read
        saving = true; failed = ""
        win.ask("cal.add", { title: plan.title, start: plan.start, end: plan.end, allDay: plan.allDay, repeat: plan.repeat, calendar: win.lastCalendar }, (r, e) => {
            saving = false
            if (e) { failed = e; return }
            if (quickField.text.trim() === plan.typed) quickField.text = ""
            win.day = win.midnight(new Date(plan.start))
            win.loadEvents()
            win.toast(qsTr("Added to your calendar."), () => win.ask("cal.delete", { href: r.href, only: "", etag: "" }, (r2, e2) => { if (e2) win.toast(e2); win.loadEvents() }))
        })
    }
    // The full form, for a place, notes or another calendar.
    function openForm() {
        if (saving || !quickField.text.trim()) return
        if (!upToDate()) { understand(openForm); return }
        inForm = read.typed
        card.edit({ title: read.title, start: read.start, end: read.end, allDay: read.allDay, repeat: read.repeat })
    }
    Connections {
        target: card
        function onAdded() { if (page.inForm && quickField.text.trim() === page.inForm) quickField.text = "" }
        function onClosed() { page.inForm = "" }
    }
    Connections { target: win; function onDayChanged() { if (quickField.text.trim()) page.understand() } }

    ColumnLayout {
        id: month
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: 14
        Layout.bottomMargin: 10
        spacing: 0
        RowLayout {
            Layout.topMargin: 14
            Layout.bottomMargin: 14
            spacing: 4
            Text { text: win.say(win.day, "MMMM yyyy", translator.language); color: win.ink; font.pixelSize: 19; font.weight: Font.DemiBold; Layout.fillWidth: true; Layout.leftMargin: 6 }
            IconBtn { icon: "chevron_left"; tip: qsTr("Previous month"); onClicked: win.stepMonth(-1) }
            IconBtn { icon: "chevron_right"; tip: qsTr("Next month"); onClicked: win.stepMonth(1) }
            Btn { text: qsTr("Today"); onClicked: win.day = win.midnight(new Date()) }
        }
        Row {
            Layout.fillWidth: true
            Repeater {
                model: 7
                Text {
                    required property int index
                    width: month.width / 7
                    leftPadding: 10; bottomPadding: 6
                    text: win.say(win.plusDays(page.first, index), "ddd", translator.language)
                    color: win.soft; font.pixelSize: 12
                }
            }
        }
        Grid {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            spacing: 4
            Repeater {
                model: 42
                Rectangle {
                    id: cell
                    required property int index
                    readonly property date date: win.plusDays(page.first, index)
                    readonly property var events: win.eventsOn(date, win.events).concat(win.tasksOn(date, win.tasks))
                    readonly property bool today: win.key(date) === win.key(win.now)
                    readonly property bool chosen: win.key(date) === win.key(win.day)
                    readonly property bool inside: date.getMonth() === win.day.getMonth()
                    readonly property int room: Math.max(0, Math.floor((height - 40) / 20))
                    width: (grid.width - 24) / 7
                    height: (grid.height - 20) / 6
                    radius: 14
                    color: win.veil(chosen ? .14 : cellHover.hovered ? .09 : inside ? .045 : .015)
                    clip: true
                    Rectangle {
                        x: 7; y: 7; width: 26; height: 26; radius: 13
                        color: cell.today ? theme.accent : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: cell.date.getDate()
                            font.pixelSize: 13
                            font.weight: cell.today ? Font.DemiBold : Font.Normal
                            color: cell.today ? theme.accentForeground : cell.inside ? win.ink : win.faint
                        }
                    }
                    Column {
                        x: 12; y: 36; width: parent.width - 18; spacing: 2
                        Repeater {
                            model: cell.events.slice(0, cell.events.length > cell.room ? Math.max(0, cell.room - 1) : cell.room)
                            Row {
                                required property var modelData
                                spacing: 7; height: 18; width: parent.width
                                Rectangle { width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: parent.modelData.task ? "transparent" : parent.modelData.color; border.width: parent.modelData.task ? 1 : 0; border.color: win.soft }
                                Text { width: parent.width - 13; text: parent.modelData.title; textFormat: Text.PlainText; color: cell.inside ? win.ink : win.soft; font.pixelSize: 12; elide: Text.ElideRight; height: 18; verticalAlignment: Text.AlignVCenter }
                            }
                        }
                        Text { visible: cell.events.length > cell.room; text: qsTr("%n more", "", cell.events.length - Math.max(0, cell.room - 1)); color: win.soft; font.pixelSize: 12; leftPadding: 13 }
                    }
                    HoverHandler { id: cellHover }
                    TapHandler { onTapped: win.day = cell.date; onDoubleTapped: { win.day = cell.date; win.newEvent() } }
                }
            }
        }
    }

    Rectangle {
        Layout.preferredWidth: Math.max(260, Math.min(340, win.width * .24))
        Layout.fillWidth: false
        Layout.fillHeight: true
        Layout.margins: 10
        Layout.leftMargin: 0
        radius: 20
        color: win.veil(.045)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6
            RowLayout {
                Layout.leftMargin: 12
                Text { text: win.say(win.day, "dddd d MMMM", translator.language); color: win.ink; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                IconBtn { icon: "add"; tip: qsTr("New event"); on: true; onClicked: win.newEvent() }
            }
            Field {
                id: quickField
                objectName: "quickEvent"
                Layout.fillWidth: true
                implicitHeight: 40
                leftPadding: 42
                rightPadding: 10
                placeholderText: qsTr("Such as: dentist friday 3pm")  // Longer words are cut off in this panel.
                Accessible.name: qsTr("Add an event")
                background: Rectangle { radius: 20; color: win.veil(quickField.activeFocus ? .11 : .07); border.width: quickField.activeFocus ? 2 : 0; border.color: theme.accent }
                onTextChanged: page.understand()
                onAccepted: page.addNow()
                Keys.onPressed: event => { if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && event.modifiers & Qt.ShiftModifier) { event.accepted = true; page.openForm() } }
                Keys.onEscapePressed: { text = ""; win.letGo() }
                Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "add"; size: 20; color: win.soft }
            }
            // What was understood, before it's saved.
            Rectangle {
                id: preview
                objectName: "eventPreview"
                readonly property string when: !page.read ? "" : [todoPage.dayName(page.read.start, win.now), win.timeRange(page.read, translator.language), todoPage.repeatText(page.read.repeat)].filter(x => x).join(", ")
                visible: !!page.read
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                implicitHeight: facts.implicitHeight + 20
                radius: 14
                color: win.veil(.06)
                Accessible.role: Accessible.StaticText
                Accessible.name: [page.read ? page.read.title : "", when, page.problem].filter(x => x).join(", ")
                Column {
                    id: facts
                    anchors { left: parent.left; right: addButton.left; leftMargin: 14; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text { width: parent.width; text: page.read ? page.read.title : ""; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight; maximumLineCount: 1 }
                    Text { width: parent.width; text: preview.when; color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap }
                    Text { objectName: "eventProblem"; width: parent.width; visible: text !== ""; text: page.problem; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
                }
                Btn {
                    id: addButton
                    objectName: "addQuickEvent"
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    implicitHeight: 32
                    text: qsTr("Add"); primary: true
                    enabled: !page.saving && !(page.read && page.read.problem)
                    onClicked: { page.addNow(); quickField.forceActiveFocus() }
                }
            }
            Text { visible: page.dayEvents.length === 0; text: win.eventsLoading ? qsTr("Loading…") : qsTr("Nothing planned."); color: win.soft; font.pixelSize: 14; Layout.leftMargin: 12 }
            ListView {
                id: agenda
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: page.dayEvents
                ScrollBar.vertical: ScrollBar {}
                delegate: Rectangle {
                    id: item
                    required property var modelData
                    width: agenda.width
                    height: details.implicitHeight + 20
                    radius: 14
                    color: itemHover.hovered ? win.veil(.07) : "transparent"
                    Rectangle { visible: !item.modelData.task; x: 12; y: 16; width: 8; height: 8; radius: 4; color: item.modelData.task ? "transparent" : item.modelData.color }
                    IconBtn { visible: !!item.modelData.task; x: 1; y: 5; size: 30; icon: "radio_button_unchecked"; ink: win.soft; tip: qsTr("Done"); onClicked: win.tickTask(item.modelData.task) }
                    Column {
                        id: details
                        anchors { left: parent.left; right: parent.right; leftMargin: 30; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text { width: parent.width; text: item.modelData.title; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; wrapMode: Text.Wrap }
                        Text { width: parent.width; text: item.modelData.task ? qsTr("To-do") + (item.modelData.allDay ? "" : ", " + win.time(new Date(item.modelData.start))) : win.timeRange(item.modelData, translator.language); color: win.soft; font.pixelSize: 13; wrapMode: Text.Wrap }
                        Text { width: parent.width; visible: text !== ""; text: item.modelData.location; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                    }
                    HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: if (item.modelData.task) win.showTask(item.modelData.task.id); else win.editEvent(item.modelData) }
                }
            }
        }
    }
}
