import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// The window for your snippets. They're in ~/.config/lumen/snippets.json, which only you can read
LazyLoader {
    active: Extras.windows.includes("snippets")
    ExtraWindow {
        id: win
        extra: "snippets"; title: "Snippets"; implicitWidth: 720; implicitHeight: 500
        property int at: LaunchMore.snips.length ? 0 : -1
        property int sure: -1
        readonly property var list: LaunchMore.snips
        function change(o) { if (at < 0) return; const l = list.slice(); l[at] = Object.assign({}, l[at], o); LaunchMore.setSnips(l) }
        function add() { LaunchMore.setSnips([...list, { name: "", text: "" }]); at = list.length - 1; name.input.forceActiveFocus() }
        function show() { sure = -1; name.text = list[at]?.name ?? ""; words.text = list[at]?.text ?? "" }
        onAtChanged: show()
        Component.onCompleted: show()
        Component.onDestruction: { const l = LaunchMore.snips.filter(s => s.name.trim() && s.text); if (l.length !== LaunchMore.snips.length) LaunchMore.setSnips(l) }
        ColumnLayout {
            anchors.fill: parent; spacing: 14
            ToolHead { title: "Snippets"; about: "Type a name in the launcher and Enter puts it where you were writing. \"snip\" shows all"; PillButton { icon: "add"; text: "New"; primary: win.list.length === 0; onClicked: win.add() } }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
                ListView {
                    Layout.preferredWidth: 210; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
                    model: win.list.length
                    delegate: Rectangle {
                        id: row
                        required property int index
                        readonly property var s: win.list[index] ?? { name: "", text: "" }
                        width: ListView.view.width; height: 48; radius: Theme.r(14); color: win.at === index ? Theme.alpha(Theme.accent, 0.18) : Theme.alpha(Theme.text, hv.hovered ? 0.07 : 0.03)
                        HoverHandler { id: hv; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: win.at = row.index }
                        Column {
                            anchors { left: parent.left; right: parent.right; margins: 12; verticalCenter: parent.verticalCenter }
                            Label { width: parent.width; text: row.s.name || "No name yet"; font.weight: Font.DemiBold; color: row.s.name ? Theme.text : Theme.subtext }
                            Label { width: parent.width; text: row.s.text.replace(/\s+/g, " ") || "Empty"; font.pixelSize: Theme.px(11); color: Theme.subtext }
                        }
                    }
                }
                ColumnLayout {
                    visible: win.at >= 0; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                    Field { id: name; Layout.fillWidth: true; about: "Name, like: address"; input.maximumLength: 60; onEdited: t => win.change({ name: t }) }
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.06)
                        Flickable {
                            id: fl
                            anchors { fill: parent; margins: 14 } clip: true; contentHeight: words.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                            TextEdit {
                                id: words
                                width: fl.width; height: Math.max(implicitHeight, fl.height); wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                                onTextChanged: if (activeFocus) win.change({ text: text.slice(0, 20000) })
                                onCursorRectangleChanged: { const r = cursorRectangle; if (fl.contentY > r.y) fl.contentY = r.y; else if (fl.contentY + fl.height < r.y + r.height) fl.contentY = r.y + r.height - fl.height }
                                Label { visible: !words.text; width: parent.width; text: "What it types"; color: Theme.muted }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "{date}, {time} and {copied} are filled in"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                        PillButton { icon: "delete"; danger: win.sure === win.at; text: win.sure === win.at ? "Delete it?" : ""; onClicked: { if (win.sure !== win.at) { win.sure = win.at; return } const i = win.at; win.at = -1; LaunchMore.setSnips(win.list.filter((s, n) => n !== i)); win.at = Math.min(i, win.list.length - 1) } }
                    }
                }
                Label { visible: win.at < 0; Layout.fillWidth: true; Layout.fillHeight: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "Nothing here yet"; color: Theme.muted }
            }
        }
    }
}
