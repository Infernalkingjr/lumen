import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "StudyRules.js" as Rules

// A citation from a link. The page is only opened when you press the button, and what it said can be put right
ColumnLayout {
    id: p
    property var got: null           // { title, authors, site, day, url }
    property string problem: ""
    property string style: "mla"
    readonly property string out: got && got.title.trim() ? Rules.cite(got, style, School.today) : ""
    function go() { const u = link.text.trim(); if (!u || proc.running) return; problem = ""; proc.command = ["python3", "-I", Quickshell.shellDir + "/extras/school.py", "page", /^[a-z]+:/i.test(u) ? u : "https://" + u]; proc.running = true }
    function put(change) { got = Object.assign({}, got, change) }
    spacing: 12
    ToolHead { title: "Citation from a link"; about: "It reads the page for the title, the writer and the date. Check them, pages often leave some out" }
    RowLayout {
        spacing: 8
        Entry { id: link; Layout.fillWidth: true; implicitHeight: 42; most: 2000; focus: true; hint: "https://"; onEnter: p.go(); Component.onCompleted: input.forceActiveFocus() }
        PillButton { implicitHeight: 42; text: proc.running ? "Reading" : "Read the page"; busy: proc.running; primary: true; onClicked: p.go() }
    }
    Process { id: proc; stdout: StdioCollector { id: said } onExited: { let j = null; try { j = JSON.parse(said.text) } catch (e) {} if (j?.url) { p.got = j; form.fill() } else p.problem = j?.error ?? "Couldn't read that page" } }
    Label { visible: p.problem !== ""; text: p.problem; color: Theme.yellow; Layout.fillWidth: true; wrapMode: Text.Wrap }
    PillButton { visible: p.problem !== "" && !p.got; text: "Type it in myself"; onClicked: { p.got = { title: "", authors: [], site: "", day: "", url: link.text.trim() }; p.problem = ""; form.fill() } }
    GridLayout {
        id: form
        function fill() { t.text = p.got.title; a.text = p.got.authors.join("; "); s.text = p.got.site; d.text = p.got.day }
        visible: p.got !== null; Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 8
        component Name: Label { color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.preferredWidth: 70 }
        Name { text: "Title" } Entry { id: t; Layout.fillWidth: true; most: 400; onTyped: v => p.put({ title: v }) }
        Name { text: "Writers" } Entry { id: a; Layout.fillWidth: true; most: 600; hint: "First Last; First Last"; onTyped: v => p.put({ authors: v.split(";").map(x => x.trim()).filter(x => x) }) }
        Name { text: "Website" } Entry { id: s; Layout.fillWidth: true; most: 100; onTyped: v => p.put({ site: v }) }
        Name { text: "Date" } Entry { id: d; Layout.fillWidth: true; most: 10; hint: "2026-03-04, or only 2026"; wrong: text !== "" && !/^\d{4}(-\d\d(-\d\d)?)?$/.test(text); onTyped: v => p.put({ day: /^\d{4}(-\d\d(-\d\d)?)?$/.test(v) ? v : "" }) }
    }
    RowLayout { visible: p.got !== null; spacing: 6; Repeater { model: [["mla", "MLA"], ["apa", "APA"], ["chicago", "Chicago"]]; PillButton { required property var modelData; implicitHeight: 30; text: modelData[1]; primary: p.style === modelData[0]; onClicked: p.style = modelData[0] } } }
    Rectangle {
        visible: p.out !== ""; Layout.fillWidth: true; implicitHeight: words.implicitHeight + 74; radius: Theme.r(18); color: Theme.alpha(Theme.accent, 0.12)
        // *…* is what has to be slanted. Everything else goes in as plain words
        function rich(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\*([^*]*)\*/g, "<i>$1</i>") }
        id: card
        TextEdit { id: words; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 } readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.RichText; text: card.rich(p.out); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(15); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg }
        RowLayout {
            anchors { right: parent.right; bottom: parent.bottom; margins: 12 } spacing: 6
            PillButton { implicitHeight: 30; icon: "content_copy"; text: copied.what === 1 ? "Copied" : "Copy"; onClicked: { Quickshell.clipboardText = p.out.replace(/\*/g, ""); copied.what = 1; copied.restart() } }
            PillButton { implicitHeight: 30; icon: "format_italic"; text: copied.what === 2 ? "Copied" : "Copy for a document"; onClicked: { html.stdinEnabled = true; html.running = true; html.write(card.rich(p.out)); html.stdinEnabled = false; copied.what = 2; copied.restart() } }
        }
        Timer { id: copied; property int what: 0; interval: 1500; onTriggered: what = 0 }
        Process { id: html; command: ["wl-copy", "-t", "text/html"] }
    }
    Item { Layout.fillHeight: true }
}
