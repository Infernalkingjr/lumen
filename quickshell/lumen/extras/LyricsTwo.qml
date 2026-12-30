import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// The words of the song with what they mean under each line. They come from lrclib.net, and go to the assistant when you press Translate
ExtraWindow {
    id: win
    extra: "lyrtwo"; title: "Lyrics in two languages"; implicitWidth: 560; implicitHeight: 660
    readonly property string to: Extras.opt("lyrtwo", "to").trim() || "English"
    readonly property var lines: Lyrics.lines
    property var kept: ({})          // song and language → its lines
    readonly property string key: Lyrics.song + "\n" + to
    readonly property var other: kept[key] ?? []
    property string problem: ""
    readonly property int at: { let i = -1; if (Lyrics.timed && lines.length) for (let k = 0; k < lines.length && lines[k].at <= pos + 0.2; k++) i = k; return i }
    property real pos: 0
    readonly property string song: Play.has ? Play.title + Play.artist : ""
    onSongChanged: soon.restart()
    Component.onCompleted: { soon.restart(); if (!Ask.aiName && Ask.ai.use !== "off") Ask.look() }
    Timer { id: soon; interval: 400; onTriggered: if (Play.has) Lyrics.ask(Play.title, Play.artist, Play.timed ? Play.player.length : 0) }
    Timer { interval: 250; repeat: true; triggeredOnStart: true; running: Play.playing && Lyrics.timed; onTriggered: win.pos = Play.player?.position ?? 0 }
    onAtChanged: if (at >= 0 && !list.moving) list.positionViewAtIndex(at, ListView.Center)
    function go() {
        if (ask.running) return; const l = lines.map(l => l.text); problem = ""; ask.key = key; ask.many = l.length; ask.stdinEnabled = true; ask.running = true;
        ask.write(JSON.stringify({ text: l.map((t, i) => (i + 1) + ": " + t).join("\n").slice(0, 20000), to: to }) + "\n"); ask.stdinEnabled = false;
    }
    Process {
        id: ask
        property string key
        property int many
        command: [Ask.tool, "text", "lines"]
        stdout: StdioCollector { id: said }
        onExited: {
            let j = null; try { j = JSON.parse(said.text) } catch (e) {} if (!j?.text) { win.problem = j?.error ?? "That didn't work. Try again"; return }
            const l = Array(many).fill(""); let n = 0; for (const x of j.text.split("\n")) { const m = /^\s*(\d+)\s*[:.]\s*(.*)$/.exec(x); if (m && +m[1] > 0 && +m[1] <= many) { l[+m[1] - 1] = m[2]; n++ } }
            if (n) win.kept = Object.assign({}, win.kept, { [key]: l }); else win.problem = "The answer didn't fit the lines. Try again";
        }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: Play.has ? Play.title : "Nothing is playing"; warn: win.problem !== ""; about: win.problem || (win.other.length ? "In " + win.to + ". " + Ask.aiName + " can be wrong" : Ask.aiName ? "Translate sends the words to " + Ask.aiName : "Choose an assistant in Settings, Ask, to translate")
            PillButton { visible: win.lines.length > 0 && !win.other.length; enabled: Ask.aiName !== ""; icon: "translate"; text: "Translate"; primary: true; busy: ask.running; onClicked: win.go() }
        }
        Label { visible: !win.lines.length; text: Play.has ? Lyrics.note : "Play a song and its words come up here"; color: Theme.subtext; Layout.fillWidth: true }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 10; model: win.lines; boundsBehavior: Flickable.StopAtBounds
            delegate: Column {
                id: ln
                required property var modelData
                required property int index
                width: ListView.view.width; opacity: win.at < 0 || win.at === index ? 1 : 0.55; visible: modelData.text !== ""; height: visible ? implicitHeight : 0
                Label { width: parent.width; wrapMode: Text.Wrap; text: ln.modelData.text; font.pixelSize: Theme.px(17); font.weight: Font.DemiBold; color: win.at === ln.index ? Theme.accent : Theme.text }
                Label { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; text: win.other[ln.index] ?? ""; font.pixelSize: Theme.px(13); color: Theme.subtext }
            }
        }
    }
}
