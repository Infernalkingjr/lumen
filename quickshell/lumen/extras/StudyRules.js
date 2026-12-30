.pragma library
// What the school extras work out: days, grades, flash cards, buses, focus, citations and words. Everything in here has a check in tests/x-school.
const DAY = /^\d{4}-\d\d-\d\d$/, MONTHS = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"], WEEK = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
function pad(n) { return String(n).padStart(2, "0") }
function key(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function date(k) { const p = k.split("-"); return new Date(+p[0], p[1] - 1, +p[2], 12) }
function real(k) { return DAY.test(k) && key(date(k)) === k }
function plus(k, n) { const d = date(k); d.setDate(d.getDate() + n); return key(d) }
function until(k, today) { return Math.round((date(k) - date(today)) / 86400000) }
function away(n) { return n === 0 ? "today" : n === 1 ? "tomorrow" : n === -1 ? "yesterday" : n > 0 ? n + " days" : -n + " days ago" }
function line(s, max) { return String(s ?? "").replace(/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]+/g, " ").trim().slice(0, max) }
function month(w) { w = w.toLowerCase(); return w.length < 3 ? -1 : MONTHS.findIndex(m => m.startsWith(w.slice(0, 4)) || m.slice(0, 3) === w) }
// "Essay friday", "Read p. 20 tomorrow", "Test 14 jan", "Lab in 3 days" → { text, day }. Without a day, day is "". A weekday is the next one, never today
function due(s, today) {
    s = line(s, 300); const y = +today.slice(0, 4), out = (n, day) => ({ text: s.slice(0, s.length - n.length).replace(/[\s,:-]+(on|by|for|due|until)?[\s,:-]*$/i, "").trim(), day: day });
    const get = () => {
        let m;
        if (m = /(^|\s)(today|tonight)$/i.exec(s)) return out(m[0], today);
        if (m = /(^|\s)(tomorrow|tmrw)$/i.exec(s)) return out(m[0], plus(today, 1));
        if (m = /(^|\s)in (\d{1,3}) (day|week)s?$/i.exec(s)) return out(m[0], plus(today, m[2] * (m[3].toLowerCase() === "week" ? 7 : 1)));
        if (m = /(^|\s)(\d{4}-\d\d-\d\d)$/.exec(s)) return real(m[2]) ? out(m[0], m[2]) : null;
        if (m = /(^|\s)(next )?(sun|mon|tue|tues|wed|thu|thur|thurs|fri|sat|sunday|monday|tuesday|wednesday|thursday|friday|saturday)$/i.exec(s)) { const w = WEEK.findIndex(d => d.startsWith(m[3].toLowerCase().slice(0, 3))); return out(m[0], plus(today, (w - date(today).getDay() + 6) % 7 + 1)) }
        const named = (m, d, w, year) => { const mo = month(w); if (mo < 0) return null; let k = (year || y) + "-" + pad(mo + 1) + "-" + pad(+d); if (!real(k)) return null; if (!year && k < today) k = (y + 1) + k.slice(4); return real(k) ? out(m[0], k) : null };
        if (m = /(^|\s)(\d{1,2})(?:st|nd|rd|th)?\.? ([a-z]{3,9})\.?(?: (\d{4}))?$/i.exec(s)) return named(m, m[2], m[3], m[4]);
        if (m = /(^|\s)([a-z]{3,9})\.? (\d{1,2})(?:st|nd|rd|th)?(?:,? (\d{4}))?$/i.exec(s)) return named(m, m[3], m[2], m[4]);
        return null;
    };
    const r = get(); return r && r.text ? r : { text: s, day: "" };
}
// "Maths: page 20" or "maths page 20", when Maths is one of the subjects
function subject(s, known) {
    const m = /^([^:]{1,30}):\s*(\S.*)$/.exec(s); if (m) return { subject: known.find(k => k.toLowerCase() === m[1].trim().toLowerCase()) || m[1].trim(), text: m[2] };
    const k = known.slice().sort((a, b) => b.length - a.length).find(k => s.toLowerCase().startsWith(k.toLowerCase() + " ")); return k ? { subject: k, text: s.slice(k.length).trim() } : { subject: "", text: s };
}
function cleanWork(j) {
    return (Array.isArray(j) ? j : []).filter(w => w && typeof w.text === "string" && w.text.trim()).slice(-400).map((w, i) => {
        const o = { id: typeof w.id === "string" && /^[a-z0-9]{1,20}$/.test(w.id) ? w.id : "w" + i, subject: line(w.subject, 30), text: line(w.text, 300), day: real(w.day) ? w.day : "", test: w.test === true };
        if (real(w.done)) o.done = w.done; return o;
    });
}
// open things by subject, the most urgent first
function bySubject(l) {
    const g = {}; for (const w of l) (g["s" + w.subject] = g["s" + w.subject] || []).push(w);
    const at = w => w.day || "9999"; for (const k in g) g[k].sort((a, b) => at(a) < at(b) ? -1 : at(a) > at(b) ? 1 : 0);
    return Object.keys(g).sort((a, b) => at(g[a][0]) < at(g[b][0]) ? -1 : at(g[a][0]) > at(g[b][0]) ? 1 : a < b ? -1 : 1).map(k => ({ subject: k.slice(1), list: g[k] }));
}

// ---------- grades ----------
// "88", "88%", "17/20" → percent, or null
function percent(s) { s = String(s).trim().replace(",", "."); let m; if (m = /^(\d+(?:\.\d+)?)\s*%?$/.exec(s)) return +m[1] <= 1000 ? +m[1] : null; if (m = /^(\d+(?:\.\d+)?)\s*\/\s*(\d+(?:\.\d+)?)$/.exec(s)) return +m[2] > 0 ? m[1] / m[2] * 100 : null; return null }
// parts: [{ got: percent, weight }]. final: how much the final counts. → what there is now, and what it takes
function grade(parts, final, want) {
    const l = parts.filter(p => p.got !== null && p.weight > 0), w = l.reduce((a, p) => a + p.weight, 0), s = l.reduce((a, p) => a + p.got * p.weight, 0), all = w + final;
    const o = { now: w ? s / w : null, weight: w, all: all, need: null, best: null, least: null }; if (!(final > 0) || !all) return o;
    o.need = (want * all - s) / final; o.best = (s + 100 * final) / all; o.least = s / all; return o;
}
function one(n) { return String(+(Math.round((n + 1e-9) * 10) / 10).toFixed(1)) }
function up(n) { return String(+(Math.ceil((n - 1e-9) * 10) / 10).toFixed(1)) }      // what's needed is never rounded down
function cleanGrades(j) {
    return (Array.isArray(j) ? j : []).filter(c => c && typeof c.name === "string").slice(0, 20).map(c => ({ name: line(c.name, 30) || "Class", final: c.final >= 0 && c.final <= 1000 ? +c.final : 20, want: c.want >= 0 && c.want <= 1000 ? +c.want : 90,
        parts: (Array.isArray(c.parts) ? c.parts : []).slice(0, 40).map(p => ({ name: line(p?.name, 40), got: line(p?.got, 12), weight: line(p?.weight, 8) })) }));
}

// ---------- flash cards ----------
// A line each: "front - back", "front = back", "front: back" or with a tab. What isn't one is counted
function readCards(s) {
    const out = [], bad = []; for (const l of String(s).split("\n")) { const t = l.trim().replace(/^[-*•]\s+/, ""); if (!t) continue; const m = /^(.+?)\t+(.+)$/.exec(t) || /^(.+?)\s+[-–—=]\s+(.+)$/.exec(t) || /^(.+?)\s*[:：]\s+(.+)$/.exec(t); if (m) out.push({ front: line(m[1], 300), back: line(m[2], 300) }); else bad.push(t) }
    return { cards: out, bad: bad.length };
}
const WAIT = [0, 1, 2, 4, 8, 16, 32];       // days until a card comes back: each time you know it, longer
function cleanDecks(j) {
    return (Array.isArray(j) ? j : []).filter(d => d && typeof d.name === "string").slice(0, 60).map(d => ({ name: line(d.name, 40) || "Cards", cards: (Array.isArray(d.cards) ? d.cards : []).filter(c => c && typeof c.front === "string" && typeof c.back === "string" && c.front.trim()).slice(0, 1000)
        .map(c => ({ front: line(c.front, 300), back: line(c.back, 300), box: Number.isInteger(c.box) && c.box >= 0 && c.box < WAIT.length ? c.box : 0, day: real(c.day) ? c.day : "" })) }));
}
function answered(c, knew, today) { const box = knew ? Math.min(WAIT.length - 1, c.box + 1) : 0; return { front: c.front, back: c.back, box: box, day: plus(today, WAIT[box]) } }
function ready(c, today) { return !c.day || c.day <= today }
// the next card: the one that's known worst, but not the one that was just there. [deck, card] or null
function pick(decks, deck, today, last) {
    let l = []; decks.forEach((d, i) => { if (deck < 0 || i === deck) d.cards.forEach((c, k) => { if (ready(c, today)) l.push([i, k, c.box, c.day]) }) });
    if (l.length > 1 && last) l = l.filter(x => x[0] !== last[0] || x[1] !== last[1]);
    if (!l.length) return null; const low = Math.min(...l.map(x => x[2])), best = l.filter(x => x[2] === low), b = best[Math.floor(Math.random() * best.length)]; return [b[0], b[1]];
}

// ---------- buses ----------
// "15:20, 16:05", "Mon-Thu 15:20 16:05, Fri 13:10" → [[minutes of Sunday], …]. A time belongs to the days before it, without any it's Monday to Friday. Null when it can't be read
function buses(s) {
    const out = [[], [], [], [], [], [], []], no = w => WEEK.findIndex(d => d.slice(0, 3) === w.slice(0, 3)); let days = [1, 2, 3, 4, 5], named = false, any = false;
    for (const t of String(s).toLowerCase().replace(/\s*[-–]\s*/g, "-").replace(/(\d)\s+(am|pm)\b/g, "$1$2").split(/[\s,;]+/).filter(x => x)) {
        let m = /^([a-z]{3,9})(?:-([a-z]{3,9}))?$/.exec(t);
        if (m) {
            const a = m[1] === "every" || m[1] === "daily" ? 0 : no(m[1]), b = m[2] ? no(m[2]) : a === 0 && m[1] !== "sun" && m[1] !== "sunday" ? 6 : a; if (a < 0 || b < 0) return null;
            if (!named) days = []; for (let i = a; ; i = (i + 1) % 7) { if (!days.includes(i)) days.push(i); if (i === b) break } named = true; continue;
        }
        if (!(m = /^(\d{1,2})[:.](\d\d)(am|pm)?$/.exec(t)) || +m[1] > 23 || +m[2] > 59) return null;
        let h = +m[1]; if (m[3]) { if (h < 1 || h > 12) return null; h = h % 12 + (m[3] === "pm" ? 12 : 0) }
        named = false; any = true; for (const d of days) if (!out[d].includes(h * 60 + +m[2])) out[d].push(h * 60 + +m[2]);
    }
    if (!any) return null; out.forEach(l => l.sort((a, b) => a - b)); return out;
}
function nextBus(list, now, within) { if (!list) return null; const m = now.getHours() * 60 + now.getMinutes(), n = list[now.getDay()].find(t => t >= m); return n === undefined || n - m > within ? null : { at: n, left: n - m } }

// ---------- focus ----------
// days: { day: { min, done, stopped } }
function cleanFocus(j) {
    const o = {}; for (const d of Object.keys(j ?? {}).filter(real).sort().slice(-400)) { const x = j[d], n = (v, most) => v > 0 && v <= most ? Math.round(v * 100) / 100 : 0; o[d] = { min: n(x?.min, 1500), done: Math.round(n(x?.done, 200)), stopped: Math.round(n(x?.stopped, 200)) } } return o;
}
// days in a row with enough minutes. Today only counts once it's there; with `weekends` off, Saturday and Sunday can be missed
function streak(days, enough, today, weekends) {
    let n = 0, k = today; const has = d => (days[d]?.min ?? 0) >= enough;
    if (!has(k)) k = plus(k, -1);
    for (let i = 0; i < 400; i++, k = plus(k, -1)) { if (has(k)) n++; else if (weekends || ![0, 6].includes(date(k).getDay())) break }
    return n;
}
function weekOf(k) { return plus(k, -((date(k).getDay() + 6) % 7)) }      // its Monday
// out of 100: 70 for the time against what you aimed for, 30 for timers you finished. Null without any
function score(days, monday, goal) {
    let min = 0, done = 0, stopped = 0; const each = []; for (let i = 0; i < 7; i++) { const d = days[plus(monday, i)] ?? { min: 0, done: 0, stopped: 0 }; each.push(d.min); min += d.min; done += d.done; stopped += d.stopped }
    const all = done + stopped; return { min: min, done: done, stopped: stopped, each: each, score: min < 1 ? null : Math.round(70 * Math.min(1, min / goal) + (all ? 30 * done / all : 0)) };
}
function long(m) { m = Math.round(m); return m < 60 ? m + " min" : Math.floor(m / 60) + " h" + (m % 60 ? " " + m % 60 + " min" : "") }

// ---------- goals ----------
// "Read 12 books" → 12 of them. "Learn to swim" → once
function goal(s) { s = line(s, 60); const m = /(^|\s)(\d{1,6})(?=\s|$)/.exec(s); return s ? { name: s, to: m && +m[2] > 0 ? +m[2] : 1, at: 0 } : null }
function cleanGoals(j) { return (Array.isArray(j) ? j : []).filter(g => g && typeof g.name === "string" && g.to >= 1).slice(0, 8).map(g => ({ name: line(g.name, 60), to: Math.min(1e6, Math.round(g.to)), at: Math.max(0, Math.min(1e6, Math.round(g.at) || 0)), year: Number.isInteger(g.year) ? g.year : 0 })) }
function yearPart(d) { const a = new Date(d.getFullYear(), 0, 1), b = new Date(d.getFullYear() + 1, 0, 1); return (d - a) / (b - a) }

// ---------- words ----------
const LETTER = "A-Za-z0-9\\u00c0-\\u024f\\u0370-\\u1fff\\u3040-\\u30ff\\u3400-\\u9fff\\uac00-\\ud7af";
function count(s) {
    const t = String(s), cjk = /[\u3040-\u30ff\u3400-\u9fff]/g, has = new RegExp("[" + LETTER + "]");
    const words = t.replace(cjk, " ").split(/\s+/).filter(w => has.test(w)).length + (t.match(cjk) || []).length;
    // a line that goes on with a small letter is the same sentence, only wrapped. 3.5 and Dr. aren't ends
    let n = 0; const flat = t.replace(/\r/g, "").replace(/\n(?=[a-z])/g, " ").replace(/\b(Mr|Mrs|Ms|Dr|St|vs|etc|No|Fig|p|pp|e\.g|i\.e)\./g, "$1");
    for (const l of flat.split("\n")) for (const x of l.split(/[.!?]+["'”’)\]]*(?=\s|$)|[。！？]+/)) if (has.test(x)) n++;
    return { words: words, letters: Array.from(t.replace(/\s/g, "")).length, all: Array.from(t.replace(/\r?\n/g, "")).length, sentences: n, paragraphs: t.split("\n").filter(p => p.trim()).length, read: words / 230, speak: words / 140 };
}
function minutes(m) { return m <= 0 ? "0 min" : m < 1 ? "under 1 min" : Math.round(m) + " min" }

// ---------- citations ----------
// p: { title, authors: [..], site, day: "2026-03-04" or "2026-03" or "2026", url }, today
const SHORT = ["Jan.", "Feb.", "Mar.", "Apr.", "May", "June", "July", "Aug.", "Sept.", "Oct.", "Nov.", "Dec."];
function split(n) { n = line(n, 100).replace(/^by\s+/i, ""); if (n.includes(",")) { const p = n.split(","); return { last: p[0].trim(), first: p.slice(1).join(" ").trim() } } const p = n.split(/\s+/); if (p.length < 2) return { last: n, first: "" }; let i = p.length - 1; while (i > 1 && /^(van|von|de|der|den|di|da|la|le|du|del|bin|ibn)$/i.test(p[i - 1])) i--; return { last: p.slice(i).join(" "), first: p.slice(0, i).join(" ") } }
function initials(f) { return f.split(/\s+/).filter(x => x).map(x => x.split("-").map(y => y[0].toUpperCase() + ".").join("-")).join(" ") }
function cap(s) { return s ? s[0].toUpperCase() + s.slice(1) : "" }
function stop(s) { return /[.?!]$/.test(s) ? s : s + "." }
function cite(p, style, today) {
    const a = (p.authors || []).map(x => line(x, 100)).filter(x => x).map(split), t = line(p.title, 400), site = line(p.site, 100), url = line(p.url, 2000), d = /^(\d{4})(?:-(\d\d))?(?:-(\d\d))?/.exec(p.day || ""), y = d ? d[1] : "", m = d && d[2] ? +d[2] : 0, dd = d && d[3] ? +d[3] : 0;
    const back = n => n.first ? n.last + ", " + n.first : n.last, front = n => (n.first + " " + n.last).trim(), now = date(today), same = site && a.length === 1 && !a[0].first && a[0].last.toLowerCase() === site.toLowerCase();
    if (style === "apa") {
        const who = a.map(n => n.first ? n.last + ", " + initials(n.first) : n.last), names = who.length < 2 ? who[0] || "" : who.length <= 20 ? who.slice(0, -1).join(", ") + ", & " + who[who.length - 1] : who.slice(0, 19).join(", ") + ", . . . " + who[who.length - 1];
        const when = "(" + (y ? y + (m ? ", " + cap(MONTHS[m - 1]) + (dd ? " " + dd : "") : "") : "n.d.") + ").";
        const work = "*" + t.replace(/\.$/, "") + "*" + (/[?!]$/.test(t) ? "" : ".");
        return (names ? stop(names) + " " + when + " " + work : work + " " + when) + (site && !same ? " " + stop(site) : "") + " " + url;
    }
    if (style === "mla") {
        const names = !a.length ? "" : a.length === 1 ? back(a[0]) : a.length === 2 ? back(a[0]) + ", and " + front(a[1]) : back(a[0]) + ", et al";
        const when = y ? (dd ? dd + " " : "") + (m ? SHORT[m - 1] + " " : "") + y : "";
        return (names && !same ? stop(names) + " " : "") + "“" + stop(t) + "”" + (site ? " *" + site + "*," : "") + (when ? " " + when + "," : "") + " " + url.replace(/^https?:\/\//, "") + "." + " Accessed " + now.getDate() + " " + SHORT[now.getMonth()] + " " + now.getFullYear() + ".";
    }
    const names = !a.length ? "" : a.length === 1 ? back(a[0]) : back(a[0]) + ", " + a.slice(1, -1).map(n => front(n) + ", ").join("") + "and " + front(a[a.length - 1]);
    const when = y ? (m ? cap(MONTHS[m - 1]) + " " + (dd ? dd + ", " : "") : "") + y : "Accessed " + cap(MONTHS[now.getMonth()]) + " " + now.getDate() + ", " + now.getFullYear();
    return (names ? stop(names) + " " : site ? stop(site) + " " : "") + "“" + stop(t) + "”" + (names && site && !same ? " " + stop(site) : "") + " " + when + ". " + url + ".";
}

// ---------- the pack list, tips, jar and capsule ----------
// what goes in for one day: { subject: "calculator, book" }, the subjects of that day, and what's always needed
function pack(needs, subjects, always) { const out = [], put = (what, why) => { for (const x of String(what || "").split(",")) { const t = line(x, 60); if (!t) continue; const h = out.find(o => o.name.toLowerCase() === t.toLowerCase()); if (h) { if (why && !h.why.includes(why)) h.why.push(why) } else out.push({ name: t, why: why ? [why] : [] }) } }; put(always, ""); for (const s of subjects) put(Object.prototype.hasOwnProperty.call(needs, s) ? needs[s] : "", s); return out }
function clean(j, ok) { const o = {}; if (j && typeof j === "object") for (const k of Object.keys(j).slice(0, 200)) if (k !== "__proto__" && ok(j[k])) o[k] = j[k]; return o }
// which of the words is in a tab's title, as a word of its own: "x" isn't in "Exam"
function site(title, words) { const t = " " + String(title).toLowerCase().replace(/[^a-z0-9\u00c0-\uffff.]+/g, " ") + " "; return words.find(w => w && t.includes(" " + w.replace(/[^a-z0-9\u00c0-\uffff.]+/g, " ").trim() + " ")) || "" }
// the next time an alarm rings, in ms. days: weekdays, none is any day
function nextAlarm(at, days, from) { for (let i = 0; i < 8; i++) { const t = new Date(from.getFullYear(), from.getMonth(), from.getDate() + i, Math.floor(at / 60), at % 60); if (t > from && (!days.length || days.includes(t.getDay()))) return t.getTime() } return 0 }
