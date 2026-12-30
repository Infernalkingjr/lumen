import QtQuick
import QtQuick.Layouts
import ".."

// The games of a league today, from ESPN. Your team comes first
ColumnLayout {
    id: w
    readonly property string league: Extras.opt("scores", "league")
    readonly property string team: Extras.opt("scores", "team").trim().toLowerCase()
    property var all: null
    property string problem: ""
    readonly property var list: { const mine = g => team && (g.home + " " + g.away).toLowerCase().includes(team) ? 0 : 1, o = { in: 0, pre: 1, post: 2 }; return (all ?? []).slice().sort((a, b) => mine(a) - mine(b) || (o[a.state] ?? 3) - (o[b.state] ?? 3)).slice(0, 5) }
    readonly property bool live: !Desktop.covered && !Sys.locked
    readonly property bool playing: (all ?? []).some(g => g.state === "in")
    spacing: 8
    onLeagueChanged: { all = null; soon.restart() }
    Timer { id: soon; interval: 300; onTriggered: if (w.live && !ask.ask(["scores", w.league])) restart() }
    Timer { interval: w.playing ? 60000 : 15 * 60000; repeat: true; triggeredOnStart: true; running: w.live; onTriggered: ask.ask(["scores", w.league]) }
    Asks { id: ask; onSaid: j => { w.problem = j.error ?? ""; if (j.list) w.all = j.list } }
    WidgetTitle { icon: "scoreboard"; text: { const o = Extras.get("scores").opts[0].options.find(o => o.v === w.league); return o?.name ?? "Scores" } Layout.fillWidth: true }
    Label { visible: text !== ""; text: w.all === null ? w.problem || "Asking" : w.all.length ? "" : "No games today"; color: Theme.subtext; font.pixelSize: 12 }
    Repeater {
        model: w.list
        RowLayout {
            id: g
            required property var modelData
            Layout.fillWidth: true; spacing: 10
            ColumnLayout {
                spacing: 0; Layout.fillWidth: true
                Label { text: g.modelData.home; Layout.fillWidth: true; font.weight: Number(g.modelData.h) > Number(g.modelData.a) ? Font.Bold : Font.Normal }
                Label { text: g.modelData.away; Layout.fillWidth: true; font.weight: Number(g.modelData.a) > Number(g.modelData.h) ? Font.Bold : Font.Normal }
            }
            ColumnLayout { visible: g.modelData.state !== "pre"; spacing: 0; Label { text: g.modelData.h; Layout.alignment: Qt.AlignRight } Label { text: g.modelData.a; Layout.alignment: Qt.AlignRight } }
            Label { Layout.preferredWidth: 58; horizontalAlignment: Text.AlignRight; font.pixelSize: 11; color: g.modelData.state === "in" ? Theme.green : Theme.subtext
                    text: g.modelData.state === "pre" ? Theme.time(new Date(g.modelData.at)) : g.modelData.note }
        }
    }
}
