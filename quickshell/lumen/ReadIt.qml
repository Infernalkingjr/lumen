import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// A text, what can be asked about it, and the answer. It goes to the assistant Ask uses, and only when a button is pressed.
ColumnLayout {
    id: root
    property alias text: box.text
    property var kinds: []           // [{ id, name, icon }] of lumen-ask text
    property string empty: ""
    property string to: "English"
    property string style: ""        // how they write, for "reply"
    property bool bare: false        // the text isn't shown: the window around it says what it is
    property bool asks: false        // there's a line for a question
    readonly property bool busy: proc.running
    property string kind: ""
    property bool told: false        // the answers of a quiz
    property var answer: null        // { text, notes }
    property string problem: ""
    spacing: 10
    Component.onCompleted: if (!Ask.aiName && Ask.ai.use !== "off") Ask.look()
    function go(k) {
        if (busy || !text.trim()) return;
        kind = k; answer = null; told = false; problem = ""; proc.stdinEnabled = true; proc.command = [Ask.tool, "text", k]; proc.running = true;
        proc.write(JSON.stringify({ text: text.slice(0, 20000), q: question.text, to: to, style: style }) + "\n"); proc.stdinEnabled = false;
    }
    Process {
        id: proc
        stdout: StdioCollector { id: said }
        onExited: { let j = null; try { j = JSON.parse(said.text) } catch (e) {} if (j?.text) root.answer = j; else root.problem = j?.error ?? "That didn't work. Try again" }
    }
    Rectangle {
        visible: !root.bare; Layout.fillWidth: true; Layout.preferredHeight: root.answer || root.busy ? 110 : 200; Layout.fillHeight: !root.answer && !root.busy; radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.06)
        Flickable {
            id: fl
            anchors { fill: parent; margins: 14 } clip: true; contentHeight: box.implicitHeight; contentWidth: width; boundsBehavior: Flickable.StopAtBounds
            function show(r) { if (contentY >= r.y) contentY = r.y; else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height }
            TextEdit {
                id: box
                width: fl.width; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                onCursorRectangleChanged: fl.show(cursorRectangle)
                Label { visible: !box.text; width: parent.width; text: root.empty; color: Theme.muted; wrapMode: Text.Wrap }
            }
        }
    }
    Rectangle {
        visible: root.asks; Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(20); color: Theme.alpha(Theme.text, 0.06)
        TextInput { id: question; anchors { fill: parent; leftMargin: 16; rightMargin: 16 } verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 1000; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); onAccepted: if (text.trim()) root.go("about")
                    Label { visible: !question.text; anchors.fill: parent; text: "A question about it, then Enter"; color: Theme.muted } }
    }
    RowLayout {
        visible: Ask.aiName !== ""; Layout.fillWidth: true; spacing: 6
        Repeater { model: root.kinds; PillButton { required property var modelData; icon: modelData.icon; text: modelData.name; primary: root.kind === modelData.id; busy: root.busy && root.kind === modelData.id; enabled: box.text.trim() !== ""; onClicked: root.go(modelData.id) } }
        Label { text: "Sends this text to " + Ask.aiName; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
    }
    // nothing chosen yet, like in Ask
    RowLayout {
        visible: Ask.aiName === ""; Layout.fillWidth: true; spacing: 6
        Label { text: Ask.ai.use === "off" ? "AI is off. Turn it on for this?" : Ask.ai.list.length ? "Which one should read it?" : "This needs Claude Code or OpenCode, and neither is here"; color: Theme.subtext; Layout.fillWidth: true; wrapMode: Text.Wrap }
        Repeater { model: Ask.ai.list; PillButton { required property var modelData; text: "Use " + modelData.name; primary: true; onClicked: Ask.choose(modelData.id) } }
    }
    Label { visible: root.problem !== ""; text: root.problem; color: Theme.yellow; wrapMode: Text.Wrap; Layout.fillWidth: true }
    Rectangle {
        visible: root.answer !== null || root.busy
        Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(16); color: Theme.alpha(Theme.accent, 0.1)
        Icon { visible: root.busy; anchors.centerIn: parent; name: "progress_activity"; size: 28; color: Theme.accent; RotationAnimation on rotation { running: root.busy; from: 0; to: 360; loops: Animation.Infinite; duration: 900 } }
        Flickable {
            visible: root.answer !== null; anchors { fill: parent; margins: 14 } clip: true; contentHeight: ans.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: ans
                width: parent.width; spacing: 10
                TextEdit { width: parent.width; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; text: root.answer?.text ?? ""; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg }
                PillButton { visible: root.kind === "quiz" && !root.told && root.answer !== null && (root.answer.notes?.length ?? 0) > 0; text: "Show the answers"; onClicked: root.told = true }
                Repeater { model: root.kind === "quiz" && !root.told ? [] : root.answer?.notes ?? []; Label { required property string modelData; width: ans.width; wrapMode: Text.Wrap; text: modelData; color: Theme.subtext; font.pixelSize: Theme.px(12) } }
                Label { visible: root.kind === "english" && root.answer !== null && !(root.answer?.notes?.length); text: "Nothing to fix"; color: Theme.green }
            }
        }
        PillButton { visible: root.answer !== null; anchors { right: parent.right; bottom: parent.bottom; margins: 10 } implicitHeight: 28; icon: "content_copy"; text: "Copy"; onClicked: { copier.stdinEnabled = true; copier.running = true; copier.write(root.answer.text); copier.stdinEnabled = false; text = "Copied" } }
    }
    Process { id: copier; command: ["wl-copy"] }
}
