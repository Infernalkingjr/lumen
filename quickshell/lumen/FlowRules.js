.pragma library
// Which of Relay's workflows the launcher shows.
const MOST = 5, LIVE = ["starting", "running", "waiting"];

// Relay names its files in small letters of any alphabet, digits, _ and - (slug() in its base.py), never starting
// with a dash, so a name can't be taken for an option. (No \p{L} here: Qt's engine doesn't know it, Node does.)
function file(f) { return typeof f === "string" && f === f.toLowerCase() && !/\s/.test(f) && clean(f) === f && /^[a-z0-9_\u00aa-\uffff](?:[a-z0-9_\u00aa-\uffff-]{0,58}[a-z0-9_\u00aa-\uffff])?$/.test(f) }
function clean(s) { return String(s ?? "").replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]+/g, " ").trim().slice(0, 200) }

// The approved ones with every word of the query in their name: [{ name, file, runId, asks }].
// `asks` means Relay has a question to ask before it can start, the same rule as its own widget.
function rows(list, runs, query) {
    const words = query.toLowerCase().split(/\s+/).filter(w => w);
    return list.filter(f => f && f.ok === true && f.approved === true && file(f.file))
        .map(f => ({ name: clean(f.name) || f.file, file: f.file,
                     runId: runs.find(r => r && r.file === f.file && r.kind === "run" && LIVE.includes(r.status) && /^\w[\w-]{0,59}$/.test(r.id))?.id ?? "",
                     asks: (Array.isArray(f.inputs) ? f.inputs : []).some(i => i && i.needed !== false && !i.default) }))
        .filter(f => words.every(w => f.name.toLowerCase().includes(w))).slice(0, MOST);
}
