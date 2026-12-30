import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Good games that are cheap on Steam now, from CheapShark. A click opens the game's page
ColumnLayout {
    id: w
    property var list: null
    property string problem: ""
    readonly property string most: String(Extras.opt("sales", "most"))
    readonly property bool live: !Desktop.covered && !Sys.locked
    property real at: 0
    spacing: 7
    onMostChanged: soon.restart()
    Timer { id: soon; interval: 800; onTriggered: { w.at = Date.now(); if (!ask.ask(["sales", w.most])) restart() } }
    Timer { interval: 600000; repeat: true; triggeredOnStart: true; running: w.live; onTriggered: if (Date.now() - w.at > (w.problem ? 10 : 180) * 60000) soon.restart() }
    Asks { id: ask; onSaid: j => { w.problem = j.error ?? ""; if (j.list) w.list = j.list } }
    WidgetTitle { icon: "sell"; text: "On sale"; Layout.fillWidth: true }
    Label { visible: text !== ""; text: w.list === null ? w.problem || "Looking" : w.list.length ? "" : "Nothing under $" + w.most; color: Theme.subtext; font.pixelSize: 12 }
    Repeater {
        model: (w.list ?? []).slice(0, 5)
        RowLayout {
            id: g
            required property var modelData
            Layout.fillWidth: true; spacing: 8
            Label { text: g.modelData.name; Layout.fillWidth: true; TapHandler { enabled: g.modelData.steam !== ""; onTapped: Quickshell.execDetached(["xdg-open", "https://store.steampowered.com/app/" + g.modelData.steam]) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
            Label { text: "-" + g.modelData.off + "%"; color: Theme.green; font.pixelSize: 11 }
            Label { text: "$" + g.modelData.price.toFixed(2); font.weight: Font.DemiBold }
        }
    }
}
