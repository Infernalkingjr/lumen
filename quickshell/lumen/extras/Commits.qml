import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// A square for every day of the last 18 weeks: how many commits there were in the git folders on this computer
ColumnLayout {
    id: c
    readonly property int weeks: 18
    property var count: ({})         // "2026-01-31" → commits
    property bool ready: false
    property bool lost: false        // git doesn't know who you are
    property string over: ""
    readonly property date today: clock.date
    readonly property int back: (weeks - 1) * 7 + (today.getDay() + 6) % 7          // the first square is a Monday
    readonly property int all: Object.keys(count).reduce((a, k) => a + count[k], 0)
    readonly property int most: Math.max(4, ...Object.values(count))
    function day(i) { return new Date(today.getFullYear(), today.getMonth(), today.getDate() - back + i) }
    spacing: 10
    readonly property string typed: Extras.opt("commits", "folders")
    readonly property bool everybody: Extras.opt("commits", "all")
    onTypedChanged: again.restart()
    onEverybodyChanged: again.restart()
    readonly property string mine: Extras.opt("commits", "me")
    onMineChanged: again.restart()
    Timer { id: again; interval: 1200; onTriggered: poll.check(true) }
    // Folders and the address go in as arguments. A repository can be somebody else's, and its own config can name programs to run (to check a
    // signature, watch the files, fetch what's missing), so all of that is off, and whose commits to count never comes from it either.
    // The same commit in two copies of a repository counts once.
    readonly property string look: `days=$1; me=$2; all=$3; shift 3
        export GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 GIT_PAGER=cat
        [ -n "$me" ] || me=$(cd / && git config --global user.email)
        [ "$all" = 1 ] && me=
        [ "$all" = 1 ] || [ -n "$me" ] || exit 3
        for d; do case $d in "~") d=$HOME;; "~/"*) d=$HOME/\${d#"~/"};; esac; case $d in /*) [ -d "$d" ] && find "$d" -maxdepth 4 \\( -name node_modules -o -name .cache \\) -prune -o -name .git -print0 2>/dev/null;; esac; done | sort -zu | head -zn 300 |
        while IFS= read -r -d "" g; do
            timeout 8 git --no-pager -C "\${g%/.git}" -c log.showSignature=false -c gpg.program=false -c gpg.openpgp.program=false -c gpg.ssh.program=false -c gpg.x509.program=false -c core.fsmonitor=false -c core.hooksPath=/dev/null \
                log --all --no-show-signature --no-ext-diff --no-textconv --fixed-strings --author="$me" --since="$days days ago" --format="%H %as" 2>/dev/null
        done | sort -u | cut -d" " -f2 | sort | uniq -c`
    Poll {
        id: poll
        wid: "commits"; every: 30
        command: ["timeout", "90", "bash", "-c", c.look, "commits", String(c.back + 1), Extras.opt("commits", "me").trim(), c.everybody ? "1" : "0"].concat(c.typed.split(",").map(s => s.trim()).filter(s => s).slice(0, 8))
        onGot: text => { const o = {}; for (const l of text.split("\n")) { const m = /^\s*(\d+) (\d{4}-\d\d-\d\d)$/.exec(l); if (m) o[m[2]] = Number(m[1]) } c.count = o; c.ready = true; c.lost = false }
        onFailed: { c.ready = true; c.lost = true }
    }
    RowLayout {
        Layout.fillWidth: true
        WidgetTitle { icon: "grid_view"; text: "Commits"; Layout.fillWidth: true }
        Label { text: c.over || (c.lost ? "Type your address in the settings" : c.ready ? c.all + " in " + c.weeks + " weeks" : ""); font.pixelSize: 11; color: Theme.subtext }
    }
    Grid {
        id: grid
        rows: 7; flow: Grid.TopToBottom; spacing: 3
        readonly property real side: (288 - (c.weeks - 1) * spacing) / c.weeks
        Repeater {
            model: c.back + 1
            Rectangle {
                id: sq
                required property int index
                readonly property date d: c.day(index)
                readonly property int n: c.count[Qt.formatDate(d, "yyyy-MM-dd")] ?? 0
                width: grid.side; height: grid.side; radius: Theme.r(3)
                color: n ? Theme.alpha(Theme.accent, [0.35, 0.55, 0.78, 1][Math.min(3, Math.floor(Math.sqrt(n / c.most) * 4))]) : Theme.alpha(Theme.text, 0.07)
                border.width: mo.containsMouse || index === c.back ? 1 : 0; border.color: Theme.alpha(Theme.text, mo.containsMouse ? 0.8 : 0.35)
                MouseArea { id: mo; anchors.fill: parent; anchors.margins: -1.5; hoverEnabled: true; acceptedButtons: Qt.NoButton; onContainsMouseChanged: c.over = containsMouse ? (sq.n || "None") + " on " + Qt.formatDate(sq.d, "d MMM") : "" }
            }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
