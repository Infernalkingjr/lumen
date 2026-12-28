import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// What Pigeon is connected to, for the user and for AIs.
Item {
    id: page
    objectName: "connectionsPage"
    property var all: []
    property string openId: ""
    property bool busy: false
    property string problem: ""
    readonly property var open: all.find(c => c.id === openId) || null
    readonly property bool split: !!open
    readonly property real listWidth: split ? Math.max(290, Math.min(340, width * .34)) : width
    readonly property var rows: {
        const on = all.filter(c => c.connected), off = all.filter(c => !c.connected)
        return on.map((c, i) => ({ c: c, head: i ? "" : qsTr("Connected") })).concat(off.map((c, i) => ({ c: c, head: i ? "" : qsTr("Not connected") })))
    }

    function load() { win.ask("link.list", {}, (r, e) => { problem = e; if (!e) all = r }) }
    function take(r) {
        const y = list.contentY - list.originY
        all = all.map(c => c.id === r.id ? r : c)
        list.forceLayout()
        list.contentY = list.originY + Math.max(0, Math.min(y, list.contentHeight - list.height))
    }
    // Every change answers with how the connection looks now.
    function change(what, args, words) {
        if (busy) return
        busy = true
        win.ask("link." + what, Object.assign({ id: openId }, args), (r, e) => {
            busy = false
            if (e) { win.toast(e, null, 9000); return }
            take(r)
            if (words) win.toast(words); else win.hush()
            itemName.text = ""; itemValue.text = ""
            for (let i = 0; i < keys.count; i++) keys.itemAt(i).clear()
        })
    }
    function connectIt() {
        const values = {}
        for (let i = 0; i < keys.count; i++) values[open.fields[i].key] = keys.itemAt(i).value
        win.letGo()
        change("setup", { values: values }, qsTr("%1 is connected.").arg(open.name))
    }
    function addItem() {
        if (!itemValue.text.trim()) return
        win.letGo()
        change("add", { name: itemName.text, value: itemValue.text })
    }
    function detail(c) { return c.off ? qsTr("Turned off") : c.connected && c.item ? qsTr("%n added", "", c.items.length) : c.connected ? c.detail ? translator.say(c.detail, translator.language) : qsTr("Ready") : c.fields.length ? qsTr("Needs a sign-in") : translator.say(c.detail, translator.language) }
    onVisibleChanged: if (visible) load()
    onOpenIdChanged: scroll.contentY = 0

    ColumnLayout {
        width: page.listWidth
        height: page.height
        spacing: 10
        Text { Layout.margins: 22; Layout.topMargin: 22; Layout.bottomMargin: 0; text: qsTr("Connections"); color: win.ink; font.pixelSize: 19; font.weight: Font.DemiBold }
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
                readonly property var c: modelData.c
                width: list.width
                height: 44 + (modelData.head ? 34 : 0)
                Text { visible: !!row.modelData.head; x: 14; y: 12; text: row.modelData.head; color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle {
                    y: row.modelData.head ? 34 : 0
                    width: parent.width
                    height: 44
                    radius: 14
                    color: page.openId === row.c.id ? win.veil(.12) : hover.hovered ? win.veil(.06) : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: row.c.name + ", " + status.text
                    Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: row.c.icon; size: 20; color: row.c.connected ? win.ink : win.soft }
                    Text { id: called; x: 48; anchors.verticalCenter: parent.verticalCenter; width: page.split ? parent.width - x - 14 : 170; text: qsTr(row.c.name); color: row.c.connected ? win.ink : win.soft; font.pixelSize: 14; font.weight: row.c.connected ? Font.DemiBold : Font.Normal; elide: Text.ElideRight }
                    Text { visible: !page.split; x: 234; width: status.x - x - 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr(row.c.about); color: win.soft; font.pixelSize: 13; elide: Text.ElideRight }
                    Text { id: status; visible: !page.split; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: page.detail(row.c); textFormat: Text.PlainText; color: win.soft; font.pixelSize: 12 }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { win.letGo(); page.openId = row.c.id } }
                }
            }
            Text { anchors.centerIn: parent; visible: list.count === 0; text: page.problem || qsTr("Loading…"); color: win.soft; font.pixelSize: 14 }
        }
    }

    Rectangle {
        visible: page.split
        x: page.listWidth
        width: page.width - x - 10
        y: 10
        height: page.height - 20
        radius: 20
        color: win.veil(.045)
        IconBtn { z: 1; anchors { right: parent.right; top: parent.top; margins: 16 } icon: "close"; tip: qsTr("Close"); onClicked: page.openId = "" }
        Flickable {
            id: scroll
            anchors { fill: parent; margins: 24; rightMargin: 14 }
            clip: true
            contentHeight: about.height
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            ColumnLayout {
                id: about
                width: Math.min(scroll.width - 14, 620)
                spacing: 8
                Text { Layout.rightMargin: 40; Layout.fillWidth: true; text: page.open ? qsTr(page.open.name) : ""; color: win.ink; font.pixelSize: 22; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Text { Layout.fillWidth: true; text: page.open ? qsTr(page.open.about) : ""; color: win.soft; font.pixelSize: 14; wrapMode: Text.Wrap }
                Text { Layout.fillWidth: true; visible: !!page.open && page.open.connected && page.open.detail !== "" && !page.open.item; text: page.open ? page.detail(page.open) : ""; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 14 }

                // Signing in
                Repeater {
                    model: page.open && page.open.fields.length && !page.open.connected ? page.open.steps : []
                    RowLayout {
                        required property string modelData
                        required property int index
                        Layout.topMargin: index ? 0 : 10
                        spacing: 12
                        Text { Layout.alignment: Qt.AlignTop; Layout.preferredWidth: 14; text: index + 1; color: win.soft; font.pixelSize: 14 }
                        Text { Layout.fillWidth: true; text: translator.say(modelData, translator.language); color: win.ink; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
                    }
                }
                Repeater {
                    id: keys
                    model: page.open && !page.open.connected ? page.open.fields : []
                    Field {
                        required property var modelData
                        required property int index
                        readonly property string value: text
                        Layout.fillWidth: true
                        Layout.topMargin: index ? 0 : 8
                        placeholderText: qsTr(modelData.label)
                        echoMode: modelData.secret ? TextInput.Password : TextInput.Normal
                        onAccepted: page.connectIt()
                        Keys.onEscapePressed: win.letGo()
                    }
                }
                Btn { visible: keys.count > 0; Layout.topMargin: 4; text: page.busy ? qsTr("Connecting…") : qsTr("Connect"); primary: true; enabled: !page.busy; onClicked: page.connectIt() }

                // Feeds, pages, folders and calendars
                Repeater {
                    model: page.open ? page.open.items : []
                    Rectangle {
                        id: thing
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 44
                        radius: 12
                        color: thingHover.hovered ? win.veil(.06) : "transparent"
                        Text { id: thingName; x: 10; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, parent.width * .5); text: thing.modelData.name; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; elide: Text.ElideRight }
                        Text { x: thingName.x + thingName.width + 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 48; text: thing.modelData.value; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 12; elide: Text.ElideMiddle }
                        HoverHandler { id: thingHover }
                        IconBtn { visible: thingHover.hovered; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } size: 32; icon: "close"; tip: qsTr("Remove"); onClicked: page.change("drop", { name: thing.modelData.name }) }
                    }
                }
                RowLayout {
                    visible: !!page.open && !!page.open.item
                    Layout.topMargin: 6
                    spacing: 8
                    Field { id: itemValue; objectName: "itemValue"; Layout.fillWidth: true; placeholderText: page.open && page.open.item ? qsTr(page.open.item.label) : ""; onAccepted: page.addItem(); Keys.onEscapePressed: win.letGo() }
                    Field { id: itemName; Layout.preferredWidth: 130; placeholderText: qsTr("Name"); onAccepted: page.addItem(); Keys.onEscapePressed: win.letGo() }
                    Btn { text: qsTr("Add"); enabled: !page.busy && itemValue.text.trim() !== ""; onClicked: page.addItem() }
                }

                Toggle {
                    visible: !!page.open && page.open.canWrite && page.open.connected
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    text: qsTr("Let AIs make changes")
                    note: qsTr("Off means they can only look.")
                    on: !!page.open && page.open.writes
                    onClicked: page.change("allow", { writes: !page.open.writes })
                }
                Toggle {
                    visible: !!page.open && !page.open.fields.length && (page.open.connected || page.open.off)
                    Layout.fillWidth: true
                    text: qsTr("Let AIs use this")
                    on: !!page.open && !page.open.off
                    onClicked: page.change("switch", { on: page.open.off })
                }

                Text { Layout.topMargin: 14; text: qsTr("What it can do"); color: win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
                Repeater {
                    model: page.open ? page.open.actions : []
                    RowLayout {
                        id: can
                        required property var modelData
                        readonly property bool usable: !modelData.write || page.open && page.open.writes
                        spacing: 12
                        Icon { Layout.alignment: Qt.AlignTop; name: can.modelData.write ? "edit" : "visibility"; size: 17; color: win.soft }
                        Text { Layout.fillWidth: true; text: qsTr(can.modelData.about) + (can.usable ? "" : "  (" + qsTr("off") + ")"); color: can.usable ? win.ink : win.soft; font.pixelSize: 14; wrapMode: Text.Wrap }
                    }
                }
                Btn { visible: !!page.open && page.open.fields.length > 0 && page.open.connected; Layout.topMargin: 14; text: qsTr("Disconnect"); onClicked: page.change("disconnect", {}, qsTr("Disconnected. The key is gone from this computer.")) }
                Item { implicitHeight: 10 }
            }
        }
    }
}
