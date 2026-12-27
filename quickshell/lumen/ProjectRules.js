.pragma library
// How the launcher lists project folders.
function clean(s) { return String(s ?? "").replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]+/g, " ").trim().slice(0, 200) }

// "today", "3 days ago": counted in days on the calendar, `then` in unix seconds
function ago(then, now) {
    const t = new Date(then * 1000), n = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000);
    if (isNaN(n)) return "";
    const some = (n, one) => (n === 1 ? "a " + one : n + " " + one + "s") + " ago";
    return n < 1 ? "today" : n === 1 ? "yesterday" : n < 14 ? n + " days ago" : n < 60 ? some(Math.floor(n / 7), "week") : n < 365 ? some(Math.floor(n / 30.5), "month") : some(Math.floor(n / 365), "year");
}

// The ones with every word of the query in their name, in the order they came: [{ name, comment, icon, path }].
// The name is only for showing. The path is the real one, and starts with / so it can't be taken for an option.
function rows(list, query, most, now) {
    const words = query.toLowerCase().split(/\s+/).filter(w => w);
    return list.filter(p => p && typeof p.path === "string" && p.path.startsWith("/"))
        .map(p => ({ name: clean(p.name), comment: [clean(p.in), ago(p.changed, now)].filter(x => x).join(", "), icon: "folder_code", path: p.path }))
        .filter(p => words.every(w => p.name.toLowerCase().includes(w))).slice(0, most);
}
