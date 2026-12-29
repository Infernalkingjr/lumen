import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import ".."

// The window where apps get your own name and picture, or are hidden
LazyLoader {
    active: Extras.windows.includes("appnames")
    ExtraWindow {
        id: win
        extra: "appnames"; title: "Your apps"; implicitWidth: 680; implicitHeight: 560
        property string find: ""
        property string open: AppLooks.edit
        readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay)
        readonly property var shown: apps.filter(e => (e.name + " " + (AppLooks.saved[e.id]?.name ?? "")).toLowerCase().includes(find)).sort((a, b) => (b.id === AppLooks.edit) - (a.id === AppLooks.edit) || a.name.localeCompare(b.name))
        component Field: Rectangle {
            property alias text: input.text
            property string about
            signal edited(string text)
            implicitHeight: 34; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 300; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                onTextEdited: parent.edited(text)
                Label { visible: !parent.text; anchors.fill: parent; text: parent.parent.about; color: Theme.muted; font.pixelSize: Theme.px(12) }
            }
        }
        ColumnLayout {
            anchors.fill: parent; spacing: 10
            RowLayout {
                Layout.fillWidth: true; spacing: 16
                Label { text: "Your apps"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true }
                Field { Layout.preferredWidth: 240; about: "Search"; onEdited: t => win.find = t.trim().toLowerCase() }
            }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: win.shown }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property var s: AppLooks.saved[modelData.id] ?? { name: "", icon: "", hide: false }
                    readonly property bool wide: win.open === modelData.id
                    width: ListView.view.width; height: wide ? 188 : 50; radius: Theme.r(16); color: Theme.surface; border.width: 1; border.color: Theme.alpha(Theme.text, 0.08); clip: true
                    MouseArea { width: parent.width; height: 50; cursorShape: Qt.PointingHandCursor; onClicked: win.open = row.wide ? "" : row.modelData.id }
                    IconImage { id: ic; x: 14; y: 11; implicitSize: 28; source: AppLooks.image(row.s.icon || row.modelData.icon); opacity: row.s.hide ? 0.4 : 1 }
                    Label { anchors { left: ic.right; leftMargin: 12; verticalCenter: ic.verticalCenter } width: 330; text: row.s.name || row.modelData.name; font.weight: Font.DemiBold; color: row.s.hide ? Theme.subtext : Theme.text }
                    RowLayout {
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: ic.verticalCenter }
                        Label { text: row.s.hide ? "Hidden" : "Shown"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                        Switch { on: !row.s.hide; onToggled: AppLooks.set(row.modelData.id, { hide: !row.s.hide }) }
                    }
                    Loader {
                        active: row.wide; x: 14; y: 54; width: parent.width - 28
                        sourceComponent: ColumnLayout {
                            id: more
                            property string icons: ""
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Field { Layout.fillWidth: true; about: row.modelData.name; Component.onCompleted: text = row.s.name; onEdited: t => AppLooks.set(row.modelData.id, { name: t }) }
                                Field { id: icon; Layout.fillWidth: true; about: "An icon's name, or the full path of a picture"; Component.onCompleted: text = row.s.icon; onEdited: t => { more.icons = t.trim().toLowerCase(); AppLooks.set(row.modelData.id, { icon: t }) } }
                                PillButton { visible: row.s.name !== "" || row.s.icon !== ""; icon: "undo"; onClicked: { AppLooks.set(row.modelData.id, { name: "", icon: "" }); win.open = "" } }
                            }
                            // the other apps' pictures, to take one of those
                            Flow {
                                Layout.fillWidth: true; Layout.preferredHeight: 80; clip: true; spacing: 6
                                Repeater {
                                    model: [...new Set(win.apps.filter(e => e.icon && (!more.icons || (e.icon + " " + e.name).toLowerCase().includes(more.icons))).map(e => e.icon))].slice(0, 30)
                                    Rectangle {
                                        id: pic
                                        required property string modelData
                                        width: 36; height: 36; radius: Theme.r(10); color: hv.hovered || row.s.icon === modelData ? Theme.alpha(Theme.accent, 0.25) : "transparent"
                                        IconImage { anchors.centerIn: parent; implicitSize: 26; source: AppLooks.image(pic.modelData); asynchronous: true }
                                        HoverHandler { id: hv; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: { icon.text = pic.modelData; AppLooks.set(row.modelData.id, { icon: pic.modelData }) } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Component.onDestruction: AppLooks.edit = ""
    }
}
