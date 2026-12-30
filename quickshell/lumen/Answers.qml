pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "AnswerRules.js" as Rules

// What the launcher answers by itself. Each part only works while its extra is on, and only goes online for what was typed:
// money (once a day) and "define …".
Singleton {
    id: root
    property string query: ""
    readonly property string cache: Lumen.home + "/.cache/lumen/"
    function copy(text) { Quickshell.clipboardText = text; Lumen.close() }
    function row(name, comment, icon, run, more) { return { kind: "cmd", data: Object.assign({ name: name, comment: comment, icon: icon, run: run }, more) } }
    readonly property var rows: [...money, ...clock, ...words, ...sumsRow]

    // ---------- money and units ----------
    readonly property var sum: Extras.on("convert") ? Rules.convert(query) : null
    property var rates: null         // { date, got, rates }
    property bool failed: false
    readonly property var money: {
        if (!sum) return [];
        if (!sum.money) return [row(sum.text, "Enter copies it", "straighten", () => copy(sum.copy))];
        const a = Rules.money(sum, rates);
        if (!a) return [row(failed ? "Can't get the rates now" : "Getting the rates…", failed ? "Is there internet?" : "", "currency_exchange", () => {}, { id: "money" })];
        return [row(a.text, "Rate of " + Qt.formatDate(new Date(rates.date + "T12:00"), "d MMMM yyyy") + " from the European Central Bank. Enter copies it", "currency_exchange", () => copy(a.copy), { id: "money" })];
    }
    onSumChanged: if (sum?.money && !fetch.running && !(rates && Date.now() - rates.got < 86400000) && !(failed && Date.now() - tried < 20000)) { failed = false; tried = Date.now(); fetch.running = true }
    property double tried: 0
    Process {
        id: fetch
        command: ["curl", "-sf", "-m", "8", "https://api.frankfurter.dev/v1/latest?base=USD"]
        stdout: StdioCollector { id: got }
        onExited: code => {
            try { const j = JSON.parse(got.text); if (code !== 0 || !/^\d{4}-\d\d-\d\d$/.test(j.date) || !(j.rates?.EUR > 0)) throw 0; root.rates = { date: j.date, got: Date.now(), rates: j.rates }; keepRates.setText(JSON.stringify(root.rates)) }
            catch (e) { root.failed = true }     // the old ones stay, with their date
        }
    }
    FileView { id: keepRates; path: root.cache + "rates.json"; printErrors: false; blockLoading: true; onLoaded: { try { const j = JSON.parse(text()); if (j.date && j.rates?.EUR > 0) root.rates = j } catch (e) {} } }

    // ---------- time ----------
    readonly property bool clocks: Extras.on("citytime")
    readonly property var places: clocks && lands.text() ? Rules.places(zones.text(), lands.text()) : []
    FileView { id: zones; path: root.clocks ? "/usr/share/zoneinfo/zone.tab" : ""; printErrors: false; blockLoading: true }
    FileView { id: lands; path: root.clocks ? "/usr/share/zoneinfo/iso3166.tab" : ""; printErrors: false; blockLoading: true }
    readonly property var place: clocks ? Rules.where(query, places) : null
    property var offsets: ({})       // zone → minutes
    onPlaceChanged: if (place && !(place.zone in offsets) && !ask.running) { ask.zone = place.zone; ask.running = true }
    Process {
        id: ask
        property string zone
        command: ["env", "TZ=" + zone, "date", "+%z"]
        stdout: StdioCollector { id: off }
        onExited: { const m = Rules.minutes(off.text.trim()); root.offsets = Object.assign({}, root.offsets, { [zone]: isFinite(m) ? m : 0 }); if (root.place && !(root.place.zone in root.offsets)) Qt.callLater(root.placeChanged) }
    }
    SystemClock { id: now; precision: SystemClock.Minutes; enabled: root.place !== null }
    readonly property var clock: {
        const o = place && offsets[place.zone]; if (o === undefined || !place) return [];
        const here = -now.date.getTimezoneOffset(), t = new Date(now.date.getTime() + (o - here) * 60000), days = Math.round((new Date(t.getFullYear(), t.getMonth(), t.getDate()) - new Date(now.date.getFullYear(), now.date.getMonth(), now.date.getDate())) / 86400000);
        return [row(Theme.time(t) + " in " + place.name, (days > 0 ? "Tomorrow, " : days < 0 ? "Yesterday, " : "") + Rules.ahead(o, here).replace(/^T/, days ? "t" : "T") + (place.land ? ". " + place.land : ""), "public", () => copy(Theme.time(t)))];
    }

    // ---------- school ----------
    readonly property var sumsRow: { const m = /^(graph|plot|draw|solve)\s+(\S.*)$/i.exec(query.trim()), id = !m ? "" : /^solve$/i.test(m[1]) ? "solver" : "graph"; return !id || !Extras.on(id) ? [] : [row((id === "graph" ? "Graph of " : "Solve ") + m[2], id === "graph" ? "Enter draws it" : "Enter shows every step", Extras.get(id).icon, () => School.show(id, m[2]), { id: id })] }

    // ---------- a word ----------
    readonly property string word: { const m = Extras.on("define") && /^(?:define|meaning of)\s+([a-z][a-z' -]{0,40})$/i.exec(query.trim()); return m ? m[1].trim().toLowerCase() : "" }
    property var known: ({})         // word → its meanings, or why there are none
    onWordChanged: if (word && !(word in known)) wait.restart(); else wait.stop()
    Timer { id: wait; interval: 650; onTriggered: if (look.running) restart(); else if (root.word) { look.word = root.word; look.running = true } }    // not for every letter
    Process {
        id: look
        property string word
        command: ["curl", "-s", "-m", "8", "https://api.dictionaryapi.dev/api/v2/entries/en/" + encodeURIComponent(word)]
        stdout: StdioCollector { id: said }
        onExited: code => { let l = null; try { const j = JSON.parse(said.text); l = Array.isArray(j) ? Rules.meanings(j) : /no definitions/i.test(j.title ?? "") ? [] : null } catch (e) {} root.known = Object.assign({}, root.known, { [word]: l }); if (l === null) { const w = word; forget.w = w; forget.restart() } }
    }
    Timer { id: forget; property string w; interval: 10000; onTriggered: { const k = Object.assign({}, root.known); delete k[w]; root.known = k } }     // no internet: may be there the next time
    readonly property var words: {
        if (!word) return [];
        if (!(word in known)) return [row("Looking up " + word + "…", "In the free dictionary", "menu_book", () => {}, { id: "word0" })];
        const l = known[word];
        return !l ? [row("Can't look it up now", "Is there internet?", "menu_book", () => {}, { id: "word0" })] : !l.length ? [row("No meaning found", "For " + word, "menu_book", () => {}, { id: "word0" })]
             : l.map((d, i) => row(d.text, d.kind + ". Enter copies it", "menu_book", () => copy(d.text), { wrap: true, id: "word" + i }));
    }

    // ---------- the last sums ----------
    property var sums: []            // [{ q, a }], the newest first
    FileView { id: keepSums; path: root.cache + "sums.json"; printErrors: false; blockLoading: true; onLoaded: { try { root.sums = JSON.parse(text()).filter(s => typeof s.q === "string" && typeof s.a === "string").slice(0, 20) } catch (e) {} } }
    function addSum(q, a) { sums = [{ q: q.trim(), a: a }, ...sums.filter(s => s.q !== q.trim())].slice(0, 20); keepSums.setText(JSON.stringify(sums)) }
    function sumRows(q) { return sums.filter(s => q === "" || s.q !== q).slice(0, 6).map(s => row(s.a, s.q, "history", () => copy(s.a), { id: s.q })) }

    // ---------- settings ----------
    readonly property bool sets: Extras.on("findset")
    readonly property var settings: !sets || !third.text() ? [] : Rules.settings([first.text(), second.text()], third.text()).concat(Extras.list.map(e => ({ page: e.weird ? "weird" : "extras", icon: e.icon, name: e.name, about: "Settings, " + (e.weird ? "Weird things" : "Extras"), where: "", find: e.name.toLowerCase() })))
    component Page: FileView { property string of; path: root.sets ? Quickshell.shellPath(of) : ""; blockLoading: true; printErrors: false }
    Page { id: first; of: "SettingsPage.qml" }
    Page { id: second; of: "ComputerPage.qml" }
    Page { id: third; of: "SettingsWindow.qml" }
    function settingRows(q) { return !sets || q.length < 2 ? [] : Rules.find(settings, q).slice(0, 6).map(s => row(s.name, s.about, s.icon, () => Lumen.openSettings(s.page, s.find ?? ""), { id: s.page + " " + s.name })) }

    // ---------- files ----------
    // A list of names, made again when it's older than ten minutes. Hidden folders and what programs download for themselves aren't in it
    readonly property bool files: Extras.on("findfiles")
    readonly property string names: cache + "files.txt"
    property var found: ({ q: "", list: [] })
    function start() { if (files && !list.running) list.running = true }
    Process {
        id: list
        command: ["sh", "-c", 'f=$1; [ -n "$(find "$f" -mmin -10 2>/dev/null)" ] && exit; mkdir -p "${f%/*}"; nice find "$HOME" -mindepth 1 -maxdepth 9 \\( -name ".*" -o -name node_modules -o -name __pycache__ -o -name venv -o -name target -o -name site-packages \\) -prune -o \\( -type f -printf "f%P\\n" -o -type d -printf "d%P\\n" \\) 2>/dev/null > "$f.new.$$"; chmod 600 "$f.new.$$"; mv "$f.new.$$" "$f"', "sh", root.names]
        onExited: root.search()
    }
    readonly property string wanted: files && query.trim().length > 2 && !/^[=;:\/]/.test(query) ? query.trim().toLowerCase() : ""
    onWantedChanged: if (wanted) soon.restart(); else found = { q: "", list: [] }
    Timer { id: soon; interval: 120; onTriggered: root.search() }
    function search() { if (!wanted) return; if (hunt.running) { soon.restart(); return } hunt.q = wanted; hunt.running = true }
    Process {
        id: hunt
        property string q
        // every word in the name itself. The best are the ones that start with it, then the short ones
        environment: ({ Q: q })
        command: ["awk", 'BEGIN { n = split(tolower(ENVIRON["Q"]), w, /[ \\t]+/) } { s = tolower($0); sub(/^.*\\//, "", s); if (s == tolower($0)) s = substr(s, 2); for (i = 1; i <= n; i++) if (!index(s, w[i])) next; d = gsub(/\\//, "/"); r = (index(s, w[1]) == 1 ? 0 : 200) + length(s) + d * 8; print r "\\t" $0 }', root.names]
        stdout: StdioCollector { id: hits }
        onExited: { const l = hits.text.split("\n").filter(x => x).map(x => { const i = x.indexOf("\t"); return { r: +x.slice(0, i), dir: x[i + 1] === "d", path: x.slice(i + 2) } }).sort((a, b) => a.r - b.r).slice(0, 8); root.found = { q: q, list: l } }
    }
    readonly property var fileRows: !wanted || !wanted.startsWith(found.q) || !found.q ? [] : found.list.map(f => {
        const path = Lumen.home + "/" + f.path, name = f.path.split("/").pop(), at = f.path.split("/").slice(0, -1).join("/");
        return row(name, (at || "Home") + (f.dir ? "" : ".  Shift+Enter opens its folder"), f.dir ? "folder" : Rules.fileIcon(name), other => { Lumen.close(); Quickshell.execDetached(["xdg-open", other && !f.dir ? path.slice(0, path.lastIndexOf("/")) : path]) }, { path: path });
    }).filter(r => !found.q || found.q === wanted || wanted.split(/\s+/).every(w => r.data.name.toLowerCase().includes(w)))

    // ---------- ending an app ----------
    property string ending: ""       // the window that's asked about
}
