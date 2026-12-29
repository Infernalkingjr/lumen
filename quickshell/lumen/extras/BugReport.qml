import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// What's in the text field is what's sent, all of it. Nothing is added after that.
ExtraWindow {
    id: win
    extra: "bugreport"; title: "Report a problem"; implicitWidth: 620; implicitHeight: 640
    property string wrong: ""
    property bool busy: false
    property int sent: 0                 // the thread
    property bool waiting: false
    property var known: []
    readonly property bool can: Forum.knows("write")
    Process {
        running: true
        // only versions. No names, folders, logs or what's open
        command: ["sh", "-c", 'echo "System: $(. /etc/os-release; echo "$NAME")"; echo "Kernel: $(uname -r)"; echo "Hyprland: $(hyprctl version -j 2>/dev/null | jq -r .version)"; echo "Quickshell: $(qs --version 2>/dev/null | head -1 | grep -oE "[0-9]+([.][0-9]+)+" | head -1)"']
        stdout: StdioCollector {
            onStreamFinished: {
                const on = Extras.list.filter(e => Extras.on(e.id)).map(e => e.id);
                body.text = "What happened:\n\n\nWhat I did before that:\n\n\n```\nLumen: " + (Updates.mine || "unknown") + "\n" + text.trim() + (on.length ? "\nExtras on: " + on.join(", ") : "") + "\n```\n";
            }
        }
    }
    Timer { id: typed; interval: 500; onTriggered: { const t = name.text.trim(); if (t.length < 4 || !Forum.knows("search")) { win.known = []; return } Forum.send({ do: "search", q: t }, a => { if (win && !a.error && t === name.text.trim()) win.known = a.threads.slice(0, 3) }) } }
    function send() {
        busy = true; wrong = "";
        Forum.send({ do: "write", in: "help", title: name.text, body: body.text }, a => { if (!win) return; win.busy = false; if (a.error) win.wrong = a.error; else { win.sent = a.id; win.waiting = a.waiting === true } });
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 9
        Label { text: win.sent ? "Sent" : "Report a problem"; font.pixelSize: Theme.px(19); font.weight: Font.Bold }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: win.sent ? (win.waiting ? "A moderator looks at it first, then it's in Lumen help" : "It's in Lumen help. An answer shows up in the forum panel") : "This becomes a thread that everyone on the forum can read. Change or take out what you like: only what you see here is sent" }
        RowLayout { visible: win.sent > 0; PillButton { text: "Open it"; primary: true; onClicked: { const i = win.sent; Extras.shut("bugreport"); Forum.show("thread", i); Lumen.panel = "forum" } } PillButton { text: "Close"; onClicked: Extras.shut("bugreport") } }
        Item { visible: win.sent > 0; Layout.fillHeight: true }
        Rectangle {
            visible: !win.sent; Layout.fillWidth: true; implicitHeight: 38; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
            TextInput {
                id: name
                anchors { fill: parent; leftMargin: 13; rightMargin: 13 }
                focus: true; verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 120; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                onTextEdited: typed.restart()
                Label { anchors.fill: parent; visible: !name.text; text: "In a few words"; color: Theme.muted }
            }
        }
        ColumnLayout {
            visible: !win.sent && win.known.length > 0; Layout.fillWidth: true; spacing: 3
            Label { text: "Is it one of these?"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
            Repeater {
                model: win.known
                RowLayout {
                    id: k
                    required property var modelData
                    Layout.fillWidth: true
                    Icon { name: k.modelData.solved ? "check_circle" : "article"; size: 17; color: k.modelData.solved ? Theme.green : Theme.accent }
                    Label { text: k.modelData.title + (k.modelData.solved ? " · Solved" : ""); Layout.fillWidth: true }
                    TapHandler { onTapped: { const i = k.modelData.id; Extras.shut("bugreport"); Forum.show("thread", i); Lumen.panel = "forum" } }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
            }
        }
        Rectangle {
            visible: !win.sent; Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07); clip: true
            Flickable {
                anchors { fill: parent; margins: 13 }
                contentHeight: body.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                TextEdit { id: body; width: parent.width; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; selectByMouse: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg }
            }
        }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: win.wrong ? Theme.red : Theme.subtext; text: win.wrong || (win.can || win.sent ? "" : "Lumen can't send it from here" + (Forum.on ? " until the forum has its next version" : " without the forum connected") + ". Copy it, and paste it in a new thread") }
        RowLayout {
            visible: !win.sent; spacing: 8
            PillButton { visible: win.can; text: "Send to the forum"; primary: true; busy: win.busy; enabled: !win.busy && name.text.trim() !== "" && body.text.trim() !== ""; onClicked: win.send() }
            PillButton { id: copy; text: "Copy"; primary: !win.can; onClicked: { Quickshell.clipboardText = name.text + "\n\n" + body.text; copy.text = "Copied" } }
            PillButton { visible: !win.can; text: "Open the forum"; onClicked: Forum.browse("/write?in=help") }
        }
    }
}
