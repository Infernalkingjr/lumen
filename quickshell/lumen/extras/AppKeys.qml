import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import ".."

// The window where an app gets its letters for the launcher
LazyLoader {
    active: Extras.windows.includes("appkeys")
    ExtraWindow {
        id: win
        extra: "appkeys"; title: "Letters for apps"; implicitWidth: 560; implicitHeight: 560
        property string find: ""
        // the ones with letters first, as it was when the window opened: rows don't jump while you type
        property var had: []
        Component.onCompleted: had = Object.values(LaunchMore.keys)
        readonly property var shown: DesktopEntries.applications.values.filter(e => !e.noDisplay && e.name.toLowerCase().includes(find)).sort((a, b) => had.includes(b.id) - had.includes(a.id) || a.name.localeCompare(b.name))
        ColumnLayout {
            anchors.fill: parent; spacing: 12
            ToolHead { title: "Letters for apps"; about: "Type them in the launcher and that app comes first"
                Field { Layout.preferredWidth: 180; about: "Search"; onEdited: t => win.find = t.trim().toLowerCase() } }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: win.shown }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: ListView.view.width; height: 50; radius: Theme.r(16); color: Theme.surface; border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14; rightMargin: 10 } spacing: 12
                        IconImage { implicitSize: 28; source: AppLooks.image(row.modelData.icon); asynchronous: true }
                        Label { text: row.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Label { id: note; visible: text !== ""; color: Theme.yellow; font.pixelSize: Theme.px(11) }
                        Field {
                            Layout.preferredWidth: 84; about: "ab"; input.maximumLength: 4; input.horizontalAlignment: TextInput.AlignHCenter
                            Component.onCompleted: text = LaunchMore.keyOf(row.modelData.id)
                            onEdited: t => {
                                const k = t.toLowerCase().trim(), other = LaunchMore.keys[k];
                                if (k && !/^[a-z0-9]{1,4}$/.test(k)) { wrong = true; note.text = "Letters and numbers"; return }
                                if (k && other && other !== row.modelData.id) { wrong = true; note.text = "Used by " + (DesktopEntries.applications.values.find(e => e.id === other)?.name ?? other); return }
                                wrong = false; note.text = ""; LaunchMore.setKey(row.modelData.id, k);
                            }
                        }
                    }
                }
            }
        }
    }
}
