import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Ask your AI about the map. It can only look (see maptools), and what it finds lights up.
Rectangle {
    id: a
    required property var map
    property bool open: false
    property bool picking: false             // choosing which AI
    property bool adding: false
    property var ais: []
    property string use: ""
    readonly property var ai: ais.find(x => x.id === use) ?? null
    property string session: ""              // so a second question knows the first
    property string asker: ""
    property bool busy: false
    property string said: ""
    property string wrong: ""
    property string step: ""
    property string asked: ""
    readonly property string tool: Quickshell.env("MAP_AI") || Quickshell.env("MAP_READER").replace(/(mapd|filed)$/, "mapai")

    function show() { open = true; picking = adding = false; lister.running = true; field.forceActiveFocus() }
    function shut() { stop(); open = false; picking = adding = false; said = wrong = asked = step = ""; session = ""; field.text = ""; map.mark([]); map.forceActiveFocus() }
    function stop() { if (busy) { busy = false; run.running = false } map.spark = "" }
    function send(q) {
        q = q.trim(); if (!q || busy) return;
        if (!ai) { wrong = "No AI found. Install Claude Code or OpenCode, or add your own"; return }
        if (!ai.ask) { wrong = ai.name + " can only be opened in a terminal, with Ctrl+Enter"; return }
        if (asker !== use) { session = ""; asker = use }
        asked = q; said = wrong = ""; step = "Thinking"; busy = true; field.text = ""; map.mark([]);
        run.command = [tool, "ask", use, map.root.path]; run.running = true;
        run.write(JSON.stringify({ q: q, here: map.here()?.path, sel: map.sel?.path ?? "", session: session }) + "\n");
    }
    function terminalIn(p) { if (!ai) return false; Quickshell.execDetached([tool, "open", use, p]); return true }
    function terminal() {
        const n = map.sel ?? map.here(), f = n.kind === "d" ? n : n.parent;
        if (!ai) { show(); return }
        Quickshell.execDetached([tool, "open", use, f.path]);
        map.say("Opening " + ai.name + " in " + f.name);
    }
    function choose(id) { use = id; picking = false; set.command = [tool, "use", id]; set.running = true; wrong = ""; field.forceActiveFocus() }
    function heard(line) {
        let j; try { j = JSON.parse(line) } catch (e) { return }
        if (j.r === "ais") { ais = j.list; use = j.use; return }
        if (!busy) return;
        if (j.r === "fresh") said = "";
        else if (j.r === "text") { said += j.add; step = "" }
        else if (j.r === "step") {
            const p = j.paths[0] ?? "", n = p.split("/").pop();
            step = ({ find: "Looking for " + j.words, look: "Looking in " + n, sizes: "Measuring " + n, day: "Going back to " + j.words, search: "Searching " + n + " for " + j.words, read: "Reading " + n, picture: "Looking at " + n })[j.tool] ?? "Thinking";
            if (p) map.spark = p;
        }
        else if (j.r === "show") map.mark(j.paths);
        else if (j.r === "done") { if (j.text) said = j.text; session = j.session; busy = false; step = ""; map.spark = "" }
        else if (j.r === "error") { wrong = j.text; busy = false; step = ""; map.spark = "" }
    }
    Component.onCompleted: lister.running = true
    Component.onDestruction: run.running = false
    Process { id: lister; command: [a.tool, "list"]; stdout: SplitParser { onRead: l => a.heard(l) } }
    Process { id: set; stdout: SplitParser { onRead: l => a.heard(l) } }
    Process { id: run; stdinEnabled: true; stdout: SplitParser { onRead: l => a.heard(l) }
              onExited: if (a.busy) { a.busy = false; a.step = ""; a.map.spark = ""; if (!a.said) a.wrong = "It stopped without an answer" } }

    visible: opacity > 0; opacity: open ? 1 : 0; scale: open ? 1 : 0.97
    Behavior on opacity { NumberAnimation { duration: 140 } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    height: body.implicitHeight + 16; radius: 28
    color: Look.alpha(Look.bg, 0.95); border.width: 1; border.color: Look.alpha(Look.text, 0.14)
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: e => e.accepted = true }

    ColumnLayout {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
        spacing: 6

        // choosing
        Repeater {
            model: a.picking ? a.ais : []
            Rectangle {
                id: row
                required property var modelData
                Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 20
                color: rowHover.hovered ? Look.alpha(Look.text, 0.08) : modelData.id === a.use ? Look.alpha(Look.accent, 0.16) : "transparent"
                HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: a.choose(row.modelData.id) }
                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.name; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 14; weight: Font.DemiBold } }
                Text { anchors { right: parent.right; rightMargin: row.modelData.own ? 46 : 16; verticalCenter: parent.verticalCenter } text: row.modelData.ask ? "Ask or terminal" : "Terminal"; color: Look.subtext; font { family: Look.font; pixelSize: 12 } }
                Item { visible: row.modelData.own; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } width: 30; height: 30
                       Icon { anchors.centerIn: parent; name: "close"; size: 17; color: Look.subtext }
                       TapHandler { gesturePolicy: TapHandler.WithinBounds; onTapped: { set.command = [a.tool, "remove", row.modelData.id]; set.running = true } } }
            }
        }
        Rectangle {
            visible: a.picking; Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 20; color: addHover.hovered && !a.adding ? Look.alpha(Look.text, 0.08) : "transparent"
            HoverHandler { id: addHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: !a.adding; onTapped: { a.adding = true; own.forceActiveFocus() } }
            Text { visible: !a.adding; x: 16; anchors.verticalCenter: parent.verticalCenter; text: "Add your own"; color: Look.accent; font { family: Look.font; pixelSize: 14; weight: Font.DemiBold } }
            TextInput {
                id: own
                visible: a.adding; anchors { fill: parent; leftMargin: 16; rightMargin: 16 } verticalAlignment: TextInput.AlignVCenter; clip: true
                color: Look.text; font { family: Look.mono; pixelSize: 14 }
                Text { visible: !own.text; anchors.verticalCenter: parent.verticalCenter; text: "The command that starts it, like codex or gemini"; color: Look.muted; font { family: Look.font; pixelSize: 14 } }
                Keys.onReturnPressed: { if (!text.trim()) return; set.command = [a.tool, "add", text.trim()]; set.running = true; text = ""; a.adding = a.picking = false; field.forceActiveFocus() }
                Keys.onEscapePressed: { a.adding = false; text = ""; field.forceActiveFocus() }
            }
        }

        // the answer
        Text {
            visible: a.asked !== "" && !a.picking; Layout.fillWidth: true; Layout.margins: 12; Layout.bottomMargin: 0
            text: a.asked; textFormat: Text.PlainText; elide: Text.ElideRight; color: Look.subtext; font { family: Look.font; pixelSize: 13 }
        }
        Text {
            visible: text !== "" && !a.picking; Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; Layout.bottomMargin: 6
            text: a.wrong || a.said.replace(/`|\*\*/g, ""); textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 9; elide: Text.ElideRight; lineHeight: 1.25
            color: Look.text; font { family: Look.font; pixelSize: 15 }
        }
        Row {
            visible: a.busy && a.said === "" && !a.picking; Layout.leftMargin: 12; Layout.bottomMargin: 6; spacing: 10
            Rectangle { width: 8; height: 8; radius: 4; color: Look.accent; anchors.verticalCenter: parent.verticalCenter
                        SequentialAnimation on opacity { running: a.busy; loops: Animation.Infinite; NumberAnimation { to: 0.25; duration: 500 } NumberAnimation { to: 1; duration: 500 } } }
            Text { text: a.step || "Thinking"; textFormat: Text.PlainText; width: Math.min(implicitWidth, a.width - 70); elide: Text.ElideMiddle; color: Look.text; font { family: Look.font; pixelSize: 14 } }
        }

        // the question
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 46; radius: 22; color: Look.alpha(Look.text, 0.06)
            TextInput {
                id: field
                anchors { left: parent.left; right: who.left; leftMargin: 18; rightMargin: 12; top: parent.top; bottom: parent.bottom }
                verticalAlignment: TextInput.AlignVCenter; clip: true; color: Look.text; font { family: Look.font; pixelSize: 16 }
                selectionColor: Look.accent; selectedTextColor: Look.accentFg
                Text { visible: !field.text; anchors.verticalCenter: parent.verticalCenter; text: a.said ? "Ask something else" : "Ask about your files"; color: Look.muted; font: field.font }
                Keys.onPressed: e => {
                    e.accepted = true;
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (e.modifiers & Qt.ControlModifier) a.terminal(); else a.send(text) }
                    else if (e.key === Qt.Key_Escape) { if (a.picking) a.picking = false; else if (a.busy) { a.stop(); a.step = ""; a.wrong = "Stopped" } else a.shut() }
                    else if (e.key === Qt.Key_Tab) { const i = a.ais.findIndex(x => x.id === a.use); if (a.ais.length > 1 && !a.busy) a.choose(a.ais[(i + 1) % a.ais.length].id) }
                    else e.accepted = false;
                }
            }
            Rectangle {
                id: who
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: whoRow.implicitWidth + 22; height: 34; radius: 17; color: Look.alpha(Look.accent, whoHover.hovered ? 0.32 : 0.18)
                Row { id: whoRow; anchors.centerIn: parent; spacing: 4
                      Text { anchors.verticalCenter: parent.verticalCenter; text: a.ai?.name ?? "Add an AI"; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } }
                      Icon { anchors.verticalCenter: parent.verticalCenter; name: a.picking ? "expand_more" : "expand_less"; size: 18; color: Look.subtext } }
                HoverHandler { id: whoHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !a.busy; onTapped: { a.picking = !a.picking; a.adding = false; field.forceActiveFocus() } }
            }
        }
    }
}
