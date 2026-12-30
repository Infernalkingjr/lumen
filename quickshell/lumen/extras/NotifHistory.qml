import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "IslandRules.js" as Codes
import "ToolRules.js" as Rules

// Every notification for some days, to search in. In ~/.config/lumen/notif-history.json, which only you can read. Login codes are left out
Scope {
    id: root
    property var list: []            // { at, app, title, text }, the newest first
    readonly property int days: Extras.opt("notifhistory", "days")
    Secret { id: file; name: "notif-history"; onRead: j => { const v = JSON.parse(j); root.list = [...root.list, ...(Array.isArray(v) ? v.filter(n => typeof n?.at === "number" && typeof n.title === "string") : [])]; root.trim() } }
    onDaysChanged: trim()
    function trim() { const from = Date.now() - days * 86400000, l = list.filter(n => n.at > from).slice(0, 1500); if (l.length !== list.length) { list = l; file.keep(l) } }
    Connections {
        target: Notifs
        function onNoted(n) { root.list = [{ at: Date.now(), app: n.appName, title: n.summary, text: n.body }, ...root.list]; root.trim(); file.keep(root.list) }
        function onArrived(n) {
            const text = String(n.body ?? "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").slice(0, 1000);
            if (n.hints?.transient === true || n.hints?.["x-kde-passwordManagerHint"] || typeof n.hints?.value === "number" || Codes.code(n.summary, n.body)) return;
            root.list = [{ at: Date.now(), app: String(n.appName ?? "").slice(0, 80), title: String(n.summary ?? "").slice(0, 300), text: text }, ...root.list]; root.trim(); file.keep(root.list);
        }
    }
    LazyLoader {
        active: Extras.windows.includes("notifhistory")
        ExtraWindow {
            id: win
            extra: "notifhistory"; title: "Notifications"; implicitWidth: 620; implicitHeight: 620
            property string find: ""
            property bool sure: false
            readonly property var words: find.split(/\s+/).filter(w => w)
            readonly property var shown: root.list.filter(n => words.every(w => (n.app + " " + n.title + " " + n.text).toLowerCase().includes(w))).slice(0, 400)
            function day(at) { const d = Rules.ago(at, Date.now()); return d === "today" ? "Today" : d === "yesterday" ? "Yesterday" : Qt.formatDate(new Date(at), "dddd d MMMM") }
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead {
                    title: "Notifications"; about: root.list.length ? root.list.length + " from the last " + (root.days === 1 ? "day" : root.days + " days") + ". Login codes aren't kept" : "Nothing yet. New ones are kept from now on"
                    PillButton { visible: root.list.length > 0; icon: "delete"; danger: win.sure; text: win.sure ? "Forget all of them?" : "Forget all"; onClicked: { if (!win.sure) { win.sure = true; return } win.sure = false; root.list = []; file.keep([]) } }
                }
                Field { Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(20); about: "Search in all of them"; onEdited: t => win.find = t.trim().toLowerCase(); Component.onCompleted: input.forceActiveFocus() }
                ListView {
                    id: l
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                    model: win.shown
                    delegate: Column {
                        id: line
                        required property var modelData
                        required property int index
                        property bool open: false
                        readonly property bool first: index === 0 || win.day(modelData.at) !== win.day(win.shown[index - 1]?.at ?? 0)
                        width: ListView.view.width; spacing: 6
                        Label { visible: line.first; topPadding: line.index ? 10 : 0; text: win.day(line.modelData.at); color: Theme.subtext; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold }
                        Rectangle {
                            width: parent.width; height: words.implicitHeight + 22; radius: Theme.r(16); color: Theme.alpha(Theme.text, hv.hovered ? 0.08 : 0.05)
                            HoverHandler { id: hv }
                            TapHandler { onTapped: line.open = !line.open }
                            ColumnLayout {
                                id: words
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 11; leftMargin: 14; rightMargin: 14 } spacing: 2
                                RowLayout {
                                    Label { text: line.modelData.title || line.modelData.app; font.weight: Font.DemiBold; Layout.fillWidth: true; textFormat: Text.PlainText }
                                    Label { text: line.modelData.app; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.maximumWidth: 160 }
                                    Label { text: Theme.time(new Date(line.modelData.at)); color: Theme.muted; font.pixelSize: Theme.px(11); font.features: { "tnum": 1 } }
                                }
                                Label { visible: text !== ""; text: line.open ? line.modelData.text ?? "" : (line.modelData.text ?? "").replace(/\s+/g, " "); textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: line.open ? 30 : 2; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                            }
                        }
                    }
                }
                Label { visible: win.shown.length === 0 && root.list.length > 0; Layout.fillWidth: true; Layout.bottomMargin: 240; horizontalAlignment: Text.AlignHCenter; text: "Nothing with those words"; color: Theme.muted }
            }
        }
    }
}
