import QtQuick
import Quickshell
import ".."
import "Round3Rules.js" as Rules

// Stars and open issues of a repository. New ones since you last clicked are marked
BarBit {
    id: b
    readonly property var repos: Extras.opt("gitpiece", "repos").split(",").map(s => s.trim().replace(/^https:\/\/github\.com\//, "").replace(/\/$/, "")).filter(s => s).slice(0, 4)
    property var list: []
    property var seen: ({})          // name → [stars, issues] when it was last clicked
    property string problem: ""
    readonly property int stars: list.reduce((n, r) => n + r.stars, 0)
    readonly property int issues: list.reduce((n, r) => n + r.issues, 0)
    readonly property int fresh: list.reduce((n, r) => n + (seen[r.name] ? Math.max(0, r.stars - seen[r.name][0]) + Math.max(0, r.issues - seen[r.name][1]) : 0), 0)
    icon: "star"; tint: Theme.yellow; taps: true
    text: !repos.length ? "Which repository?" : problem && !list.length ? problem : !list.length ? "" : Rules.short(stars) + (Extras.opt("gitpiece", "issues") ? "  " + issues + (issues === 1 ? " issue" : " issues") : "") + (fresh ? "  +" + fresh : "")
    onTapped: { if (!repos.length) { Lumen.openSettings("extras", "GitHub"); return } const o = {}; for (const r of list) o[r.name] = [r.stars, r.issues]; seen = o; kept.keep(o); Quickshell.execDetached(["xdg-open", "https://github.com/" + (repos.length > 1 ? "" : repos[0])]) }
    Kept { id: kept; name: "git-seen"; onRead: t => { const j = JSON.parse(t), o = {}; for (const k of Object.keys(j ?? {}).slice(0, 20)) if (Array.isArray(j[k]) && j[k].length === 2 && j[k].every(n => typeof n === "number")) o[k] = j[k]; b.seen = o } }
    Asks { id: ask; onSaid: j => { b.problem = j.error ?? ""; if (!j.list) return; b.list = j.list; const o = Object.assign({}, b.seen); let add = false; for (const r of j.list) if (!o[r.name]) { o[r.name] = [r.stars, r.issues]; add = true } if (add) { b.seen = o; kept.keep(o) } } }
    onReposChanged: { list = []; soon.restart() }
    Timer { id: soon; interval: 600; onTriggered: if (b.repos.length && b.piece?.live !== false) { if (!ask.ask(["gh", ...b.repos])) restart() } }
    Timer { interval: 20 * 60000; repeat: true; running: b.repos.length > 0 && !Sys.locked && b.piece?.live !== false; onTriggered: soon.restart() }      // GitHub answers sixty times an hour without an account
}
