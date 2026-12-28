import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

// Widgets on the wallpaper, and the apps connected to Lumen.
Flickable {
    id: page
    contentHeight: col.implicitHeight
    clip: true
    property string said: ""         // why a layout couldn't be saved

    // one button per look
    component Looks: RowLayout {
        id: ls
        property string look
        signal picked(string id)
        spacing: 4
        Repeater {
            model: Desktop.looks
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: ls.look === modelData.id
                Layout.fillWidth: true; Layout.preferredWidth: 1
                implicitHeight: 28; radius: Theme.r(14)
                color: on ? Theme.accent : Theme.alpha(Theme.text, hov.hovered ? 0.12 : 0.06)
                Label { anchors.centerIn: parent; text: chip.modelData.name; font.pixelSize: Theme.px(11); font.weight: Font.Medium; color: chip.on ? Theme.accentFg : Theme.text }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: ls.picked(chip.modelData.id) }
            }
        }
    }

    component Line: Rectangle {
        id: line
        property string icon
        property string title
        property string about
        property bool on
        signal toggled()
        Layout.fillWidth: true; Layout.preferredWidth: 1
        property string look: ""         // set for widgets that have looks
        signal picked(string id)
        implicitHeight: look ? 100 : 58
        radius: Theme.r(16)
        color: Theme.surface
        border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
        Looks { visible: line.look !== ""; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 } look: line.look; onPicked: id => line.picked(id); opacity: line.on ? 1 : 0.5 }
        RowLayout {
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 14 }
            height: 58
            spacing: 14
            Icon { name: line.icon; size: 21; filled: line.on; color: line.on ? Theme.accent : Theme.muted }
            ColumnLayout {
                spacing: 1
                Layout.fillWidth: true
                Label { text: line.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { visible: text !== ""; text: line.about; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            }
            Switch { on: line.on; onToggled: line.toggled() }
        }
    }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Label { text: "Widgets"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { text: "Reset places"; icon: "restart_alt"; onClicked: Desktop.resetPlaces() }
            Switch { on: Desktop.on; onToggled: Desktop.toggleAll() }
        }
        Label { text: "They sit on the wallpaper, under your windows. Drag one to move it, right-click it to change how it looks."
                color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        // ---------- saved layouts ----------
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Label { text: "Layouts"; font.weight: Font.DemiBold }
            Label { text: Layouts.list.length ? "Click one to switch to it" : "Save how your widgets sit and look"; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
            AddBox { implicitWidth: 260; hint: "Name this one to save it"; most: 80
                     onAdd: t => { try { Layouts.save(t); page.said = "" } catch (e) { page.said = e.message[0].toUpperCase() + e.message.slice(1) } } }
        }
        Label { visible: text !== ""; text: page.said || Layouts.badNote; color: Theme.red; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        OptionRow { visible: Layouts.undoing !== null; icon: "history"; text: Layouts.undoing?.text ?? ""
                    PillButton { text: "Undo"; icon: "undo"; onClicked: { page.said = ""; Layouts.undo() } } }
        GridLayout {
            visible: Layouts.list.length > 0
            Layout.fillWidth: true
            columns: 3; columnSpacing: 8; rowSpacing: 8
            Repeater {
                model: ScriptModel { values: Layouts.list; objectProp: "name" }
                LayoutCard { required property var modelData; layout: modelData; onFailed: why => page.said = why; Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999 }
            }
        }

        // ---------- the ones that are off ----------
        Label { visible: off.count > 0; text: "Add one"; font.weight: Font.DemiBold }
        GridLayout {
            Layout.fillWidth: true
            columns: 3; columnSpacing: 8; rowSpacing: 8
            Repeater {
                id: off
                model: ScriptModel { values: Desktop.all.filter(w => !Desktop.isOn(w.id)); objectProp: "id" }
                Rectangle {
                    id: o
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999
                    implicitHeight: 36; radius: Theme.r(12); color: Theme.alpha(Theme.text, oh.hovered ? 0.1 : 0.05)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14; rightMargin: 12 }
                        spacing: 10
                        Icon { name: o.modelData.icon; size: 19; color: Theme.muted }
                        Label { text: o.modelData.name; font.weight: Font.Medium; Layout.fillWidth: true }
                        Icon { name: "add"; size: 18; color: Theme.accent }
                    }
                    HoverHandler { id: oh; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Desktop.setOn(o.modelData.id, true) }
                }
            }
        }

        // ---------- the ones that are on ----------
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Label { text: "All of them"; font.weight: Font.DemiBold }
            Looks {
                Layout.fillWidth: true
                look: { const l = Desktop.builtin.map(w => Desktop.look(w.id)); return l.every(x => x === l[0]) ? l[0] : "" }
                onPicked: id => Desktop.setLooks(id)
            }
        }
        GridLayout {
            Layout.fillWidth: true
            columns: 2; columnSpacing: 10; rowSpacing: 10
            opacity: Desktop.on ? 1 : 0.5
            Repeater {
                model: ScriptModel { values: Desktop.all.filter(w => Desktop.isOn(w.id)); objectProp: "id" }
                Line {
                    required property var modelData
                    icon: modelData.icon; title: modelData.name; about: modelData.about
                    on: true
                    onToggled: Desktop.setOn(modelData.id, false)
                    look: modelData.app ? "" : Desktop.look(modelData.id)
                    onPicked: id => Desktop.setLook(modelData.id, id)
                }
            }
        }

        // ---------- what some of them need to know ----------
        OptionRow { visible: Desktop.isOn("weather") && Desktop.town !== ""; icon: "partly_cloudy_day"; text: "Weather for " + Desktop.town
                    PillButton { text: "Change town"; icon: "edit_location_alt"; onClicked: Desktop.setTown("") } }
        OptionRow { visible: Desktop.isOn("mail") || Desktop.isOn("calls"); icon: "mail"; text: Desktop.isOn("calls") ? "Mail and calls: only show who it's from" : "Mail: only show who it's from"
                    Switch { on: Desktop.mailNames; onToggled: Desktop.setMailNames(!Desktop.mailNames) } }
        OptionRow { visible: Desktop.isOn("photo"); icon: "image"; text: "Photo: " + (Desktop.photo ? Desktop.photo.replace(Lumen.home, "~") : "nothing chosen")
                    PillButton { text: "Picture"; icon: "image"; onClicked: Photo.choose(false) }
                    PillButton { text: "Folder"; icon: "folder_open"; onClicked: Photo.choose(true) } }
        OptionRow { visible: Desktop.isOn("calls"); icon: "call"; text: "Calls: show phone numbers"
                    Switch { on: Desktop.callNumbers; onToggled: Desktop.setCallNumbers(!Desktop.callNumbers) } }
        OptionRow { visible: Desktop.isOn("calls"); icon: "star"; text: "Calls: " + Desktop.callPeople.length + " of " + Calls.most + " people"
                    onVisibleChanged: if (visible) Calls.refresh()
                    Component.onCompleted: if (visible) Calls.refresh()
                    AddBox { id: who; implicitWidth: 240; hint: "Find a contact"; live: true
                             onAdd: t => { const p = Calls.find(t)[0]; if (p && !Calls.has(p.id)) Calls.toggle(p.id) } } }
        Flow {
            visible: Desktop.isOn("calls")
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Desktop.isOn("calls") ? Calls.find(who.typed) : []
                Rectangle {
                    id: k
                    required property var modelData
                    readonly property bool picked: Calls.has(modelData.id)
                    width: kr.implicitWidth + 24; height: 34; radius: Theme.r(17)
                    color: picked ? Theme.alpha(Theme.accent, 0.22) : Theme.alpha(Theme.text, kh.hovered ? 0.12 : 0.06)
                    Row { id: kr; anchors.centerIn: parent; spacing: 7
                          Label { text: k.modelData.name; font.pixelSize: Theme.px(12); anchors.verticalCenter: parent.verticalCenter }
                          Icon { name: k.picked ? "close" : "add"; size: 15; color: Theme.subtext; anchors.verticalCenter: parent.verticalCenter } }
                    HoverHandler { id: kh; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Calls.toggle(k.modelData.id) }
                }
            }
        }
        OptionRow { visible: Desktop.isOn("shortcuts"); icon: "apps"; text: "Shortcuts: " + Desktop.shortcuts.length + " of " + Picks.most
                    AddBox { id: search; implicitWidth: 240; hint: "Find an app"; live: true
                             onAdd: t => { const e = Picks.find(t)[0]; if (e && !Picks.has(e.id)) Picks.toggle(e.id) }
                             onTypedChanged: if (typed) Qt.callLater(() => page.contentY = Math.max(page.contentY, Math.min(found.y + found.height + 12, page.contentHeight) - page.height)) } }
        Flow {
            id: found
            visible: Desktop.isOn("shortcuts")
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Desktop.isOn("shortcuts") ? Picks.find(search.typed) : []
                Rectangle {
                    id: a
                    required property var modelData
                    readonly property bool picked: Picks.has(modelData.id)
                    width: r.implicitWidth + 20; height: 34; radius: Theme.r(17)
                    color: picked ? Theme.alpha(Theme.accent, 0.22) : Theme.alpha(Theme.text, h.hovered ? 0.12 : 0.06)
                    Row { id: r; anchors.centerIn: parent; spacing: 7
                          IconImage { implicitSize: 20; source: Picks.icon(a.modelData); anchors.verticalCenter: parent.verticalCenter }
                          Label { text: a.modelData.name; font.pixelSize: Theme.px(12); anchors.verticalCenter: parent.verticalCenter }
                          Icon { name: a.picked ? "close" : "add"; size: 15; color: Theme.subtext; anchors.verticalCenter: parent.verticalCenter } }
                    HoverHandler { id: h; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Picks.toggle(a.modelData.id) }
                }
            }
        }

        Label { text: "Connected apps"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.topMargin: 12 }
        Label {
            text: Apps.list.length ? "These can show things in the island, on the desktop and as notifications. Turn one off and it can't."
                                   : "None yet. Apps join with a small file in ~/.config/lumen/apps."
            color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true
        }
        GridLayout {
            Layout.fillWidth: true
            columns: 2; columnSpacing: 10; rowSpacing: 10
            Repeater {
                model: Apps.list
                Line {
                    required property var modelData
                    icon: modelData.icon; title: modelData.name; about: modelData.about || modelData.id
                    on: !Apps.isOff(modelData.id)
                    onToggled: Desktop.setApp(modelData.id, !on)
                }
            }
        }
    }
}
