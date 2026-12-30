import QtQuick
import ".."
import "Round3Rules.js" as Rules

// What a few coins cost, from CoinGecko. It only shows the price, it can't buy anything
BarBit {
    id: b
    readonly property var ids: Extras.opt("coinpiece", "coins").split(",").map(s => s.trim().toLowerCase()).filter(s => s).slice(0, 6)
    readonly property string cur: Extras.opt("coinpiece", "cur")
    property var list: []
    property int at: 0
    property string problem: ""
    readonly property var c: list.length ? list[at % list.length] : null
    icon: !c ? "monitoring" : c.change < 0 ? "trending_down" : "trending_up"; tint: !c || c.change >= 0 ? Theme.green : Theme.red; taps: true; most: 220
    text: c ? c.id.replace(/-/g, " ").replace(/^./, x => x.toUpperCase()) + " " + Rules.money(c.price, cur) + "  " + (c.change >= 0 ? "+" : "") + c.change.toFixed(1) + "%" : problem
    onTapped: if (list.length > 1) at++; else soon.restart()
    Asks { id: ask; onSaid: j => { b.problem = j.error ?? (j.list?.length ? "" : "No such coin"); if (j.list?.length) b.list = j.list } }
    onIdsChanged: soon.restart()
    onCurChanged: { list = []; soon.restart() }
    Timer { id: soon; interval: 600; running: true; onTriggered: if (b.ids.length && b.piece?.live !== false) { if (!ask.ask(["coins", b.cur, ...b.ids])) restart() } }
    Timer { interval: 5 * 60000; repeat: true; running: b.ids.length > 0 && !Sys.locked && b.piece?.live !== false; onTriggered: soon.restart() }
}
